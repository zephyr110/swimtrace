#include <metal_stdlib>
using namespace metal;

// 一枚 3D 徽章：正面 / 侧壁 / 背面同一套管线，靠 part 区分取哪张贴图与法线扰动
struct BadgeVertex {
    float3 position;
    float3 normal;
    float2 uv;
    float part; // 0 正面 / 1 侧壁 / 2 背面
};

struct BadgeUniforms {
    float4x4 model;          // 绕 Y 轴旋转
    float4x4 viewProjection; // P * T(0, 0, -camDist)
    float4 eye;              // 相机位置（世界坐标）
    float4 sideTint;         // 侧壁金属亮色
    float4 sideDeep;         // 侧壁暗色
    float4 params;           // x 闪粒密度 / y 闪粒强度 / z 盘面金属度 / w 曝光
};

struct BadgeVaryings {
    float4 position [[position]];
    float3 worldPos;
    float3 normal;
    float2 uv;
    float part;
};

vertex BadgeVaryings badgeVertex(uint vid [[vertex_id]],
                                 const device BadgeVertex *verts [[buffer(0)]],
                                 constant BadgeUniforms &u [[buffer(1)]]) {
    BadgeVertex v = verts[vid];
    float4 world = u.model * float4(v.position, 1.0);
    BadgeVaryings out;
    out.position = u.viewProjection * world;
    out.worldPos = world.xyz;
    out.normal = (u.model * float4(v.normal, 0.0)).xyz;
    out.uv = v.uv;
    out.part = v.part;
    return out;
}

fragment float4 badgeFragment(BadgeVaryings in [[stage_in]],
                              constant BadgeUniforms &u [[buffer(1)]],
                              texture2d<float> faceTex [[texture(0)]],
                              texture2d<float> backTex [[texture(1)]],
                              texture2d<float> fleckTex [[texture(2)]],
                              texturecube<float> envTex [[texture(3)]]) {
    constexpr sampler texSampler(filter::linear, address::clamp_to_edge);
    constexpr sampler fleckSampler(filter::linear, address::repeat);

    float3 N = normalize(in.normal);
    float3 V = normalize(u.eye.xyz - in.worldPos);

    bool isFace = in.part < 0.5;
    bool isSide = in.part > 0.5 && in.part < 1.5;
    float4 base;
    float metalness = u.params.z;
    if (isSide) {
        float t = clamp(in.worldPos.y * 0.9 + 0.5, 0.0, 1.0);
        base = float4(mix(u.sideDeep.rgb, u.sideTint.rgb, smoothstep(0.0, 1.0, t)), 1.0);
        metalness = 1.0;
    } else {
        base = isFace ? faceTex.sample(texSampler, in.uv) : backTex.sample(texSampler, in.uv);
    }

    float alpha = base.a;
    float3 albedo = base.rgb / max(alpha, 1e-4);
    // 亮色（金属环、徽标、侧壁）强反射，暗色搪瓷盘面只留弱反射
    float lum = dot(albedo, float3(0.2126, 0.7152, 0.0722));
    float metalMask = isSide ? 1.0 : metalness * smoothstep(0.10, 0.55, lum);

    if (!isSide) {
        // 闪粒：噪点法线图扰动反射法线；强度乘金属度，暗色盘面保持平滑
        float3 f = fleckTex.sample(fleckSampler, in.uv * u.params.x).xyz * 2.0 - 1.0;
        N = normalize(N + float3(f.xy * (u.params.y * (0.12 + 0.88 * metalMask)), 0.0));
    }

    float ndv = max(dot(N, V), 0.0);
    float3 R = reflect(-V, N);
    float3 envSpec = envTex.sample(texSampler, R).rgb;
    float3 envAmb = envTex.sample(texSampler, N).rgb;
    float fresnel = pow(1.0 - ndv, 4.0);

    float3 col = albedo * (0.62 + 0.38 * ndv);
    col += albedo * envAmb * 0.22;
    // 金属反射随本色着色（金反金光、铜反铜光）；暗色盘面只留最底下一层白光
    col += envSpec * albedo * metalMask * (0.34 + 0.66 * fresnel) * 1.25;
    col += envSpec * (0.04 + 0.08 * fresnel);
    col *= u.params.w;
    return float4(col * alpha, alpha);
}
