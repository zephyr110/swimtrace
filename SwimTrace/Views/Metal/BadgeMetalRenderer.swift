import Metal
import MetalKit
import SwiftUI
import UIKit
import simd

/// 与 BadgeShaders.metal 里的 BadgeVertex 逐字段对应（float3 在两侧都是 16 字节对齐）
struct BadgeMetalVertex {
    var position: SIMD3<Float>
    var normal: SIMD3<Float>
    var uv: SIMD2<Float>
    /// 0 正面 / 1 侧壁 / 2 背面
    var part: Float
}

struct BadgeMetalUniforms {
    var model: simd_float4x4
    var viewProjection: simd_float4x4
    var eye: SIMD4<Float>
    var sideTint: SIMD4<Float>
    var sideDeep: SIMD4<Float>
    var params: SIMD4<Float>
}

// MARK: - 网格

/// 把 SwiftUI 的徽章轮廓（AnyShape）展平成多段线，挤出成一枚圆角倒边的薄币：
/// 正面穹顶 → 椭圆倒角绕到外缘中线 → 背面内凹，法线与 UV 全部现场算
enum BadgeMeshBuilder {
    /// 盘面收到轮廓的这个比例，让出的外圈做圆角倒边
    static let faceScale: Float = 0.93
    /// 盘沿高度（占边长）：正/背面盘面的 z，倒角从它弧到外缘中线（z = 0）
    static let edgeZ: Float = 0.030
    /// 正面穹顶相对盘沿的凸起高度（占边长）
    static let bulge: Float = 0.055
    /// 背面凹面向正面凹进的深度（占边长）
    static let recess: Float = 0.038

    static func mesh(for form: BadgeForm) -> (vertices: [BadgeMetalVertex], indices: [UInt16]) {
        let rim = outlinePoints(of: form)
        let n = rim.count
        // 顶点均值当形心：十种轮廓都关于它星形，可做扇形三角化
        let center = rim.reduce(SIMD2<Float>.zero, +) / Float(n)
        var vertices: [BadgeMetalVertex] = []
        var indices: [UInt16] = []

        /// 轮廓点 p 朝中心缩到 f 后的落点、径向单位向量与原始半径
        func ray(_ p: SIMD2<Float>, _ f: Float) -> (q: SIMD2<Float>, dir: SIMD2<Float>, r: Float) {
            let r = max(length(p - center), 1e-4)
            let dir = (p - center) / r
            return (center + (p - center) * f, dir, r)
        }

        // 正/背盘面剖面 z = ±edgeZ + bulge·cos²(k f)：盘沿与中心的斜率都是 0，与倒角相切
        let k = Float.pi / (2 * faceScale)
        let frontCenter = UInt16(vertices.count)
        vertices.append(BadgeMetalVertex(
            position: SIMD3(center.x, center.y, edgeZ + bulge),
            normal: SIMD3(0, 0, 1),
            uv: frontUV(center),
            part: 0
        ))
        var rings: [[UInt16]] = []
        for f in [Float(0.40), 0.69, faceScale] {
            var ring: [UInt16] = []
            for p in rim {
                let (q, dir, r) = ray(p, f)
                let c = cosf(k * f)
                // 法线径向斜率 = −dz/dr = bulge·k·sin(2kf) / r
                let slope = bulge * k * sinf(2 * k * f) / r
                ring.append(UInt16(vertices.count))
                vertices.append(BadgeMetalVertex(
                    position: SIMD3(q.x, q.y, edgeZ + bulge * c * c),
                    normal: normalize(SIMD3(dir.x * slope, dir.y * slope, 1)),
                    uv: frontUV(q),
                    part: 0
                ))
            }
            rings.append(ring)
        }

        // 正/背面倒角：椭圆弧从盘沿（法线朝 ±z）转到外缘中线（法线朝径向外）；
        // 90° 的赤道圈两段共用，绕过来的反光连续、没有硬棱；
        // 盘面与倒角不共享顶点环（位置重合、零面积过渡带），否则 part 在带内插值、UV 被拉歪
        let bevel = 1 - faceScale
        for sign in [Float(1), -1] {
            let degrees: [Float] = sign > 0 ? [0, 15, 30, 45, 60, 75, 90] : [75, 60, 45, 30, 15, 0]
            for deg in degrees {
                let theta = deg * .pi / 180
                let st = sinf(theta), ct = cosf(theta)
                var ring: [UInt16] = []
                for p in rim {
                    let (q, dir, r) = ray(p, faceScale + bevel * st)
                    ring.append(UInt16(vertices.count))
                    vertices.append(BadgeMetalVertex(
                        position: SIMD3(q.x, q.y, sign * edgeZ * ct),
                        normal: normalize(SIMD3(dir.x * edgeZ * st, dir.y * edgeZ * st, sign * bevel * r * ct)),
                        uv: SIMD2(0, 0),
                        part: 1
                    ))
                }
                rings.append(ring)
            }
        }

        // 背面凹面 z = −edgeZ + recess·cos²(k f)：中心朝正面凹、盘沿斜率为 0；
        // 凹面朝 −z，法线径向分量 = dz/dr（负 → 朝中心轴）；首环贴住倒角的 θ=0 环（独立顶点，UV 才对得上）
        for f in [faceScale, 0.69, 0.40] {
            var ring: [UInt16] = []
            for p in rim {
                let (q, dir, r) = ray(p, f)
                let c = cosf(k * f)
                let slope = -recess * k * sinf(2 * k * f) / r
                ring.append(UInt16(vertices.count))
                vertices.append(BadgeMetalVertex(
                    position: SIMD3(q.x, q.y, -edgeZ + recess * c * c),
                    normal: normalize(SIMD3(dir.x * slope, dir.y * slope, -1)),
                    uv: backUV(q),
                    part: 2
                ))
            }
            rings.append(ring)
        }
        let backCenter = UInt16(vertices.count)
        vertices.append(BadgeMetalVertex(
            position: SIMD3(center.x, center.y, -edgeZ + recess),
            normal: SIMD3(0, 0, -1),
            uv: backUV(center),
            part: 2
        ))

        // 三角化：正面中心扇形 + 相邻环之间的条带 + 背面中心扇形
        for i in 0..<n {
            let j = (i + 1) % n
            indices += [frontCenter, rings[0][i], rings[0][j]]
        }
        for ringIndex in 0..<(rings.count - 1) {
            let a = rings[ringIndex], b = rings[ringIndex + 1]
            for i in 0..<n {
                let j = (i + 1) % n
                indices += [a[i], b[i], b[j], a[i], b[j], a[j]]
            }
        }
        let backRim = rings[rings.count - 1]
        for i in 0..<n {
            let j = (i + 1) % n
            indices += [backCenter, backRim[j], backRim[i]]
        }
        return (vertices, indices)
    }

    /// SwiftUI 坐标（左上原点、y 向下）→ 模型坐标（中心原点、y 向上）
    private static func frontUV(_ p: SIMD2<Float>) -> SIMD2<Float> {
        SIMD2(p.x + 0.5, 0.5 - p.y)
    }

    private static func backUV(_ p: SIMD2<Float>) -> SIMD2<Float> {
        SIMD2(0.5 - p.x, 0.5 - p.y)
    }

    /// 轮廓展平到模型坐标、统一为逆时针
    private static func outlinePoints(of form: BadgeForm) -> [SIMD2<Float>] {
        let path = form.outline(size: 1).path(in: CGRect(x: 0, y: 0, width: 1, height: 1)).cgPath
        var pts: [CGPoint] = []
        var current = CGPoint.zero
        let steps = 10
        path.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint:
                current = e.points[0]
                pts.append(current)
            case .addLineToPoint:
                current = e.points[0]
                pts.append(current)
            case .addQuadCurveToPoint:
                let p0 = current, c = e.points[0], p1 = e.points[1]
                for i in 1...steps {
                    let t = CGFloat(i) / CGFloat(steps), u = 1 - t
                    pts.append(CGPoint(x: u * u * p0.x + 2 * u * t * c.x + t * t * p1.x,
                                       y: u * u * p0.y + 2 * u * t * c.y + t * t * p1.y))
                }
                current = p1
            case .addCurveToPoint:
                let p0 = current, c1 = e.points[0], c2 = e.points[1], p1 = e.points[2]
                for i in 1...steps {
                    let t = CGFloat(i) / CGFloat(steps), u = 1 - t
                    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    pts.append(CGPoint(x: a * p0.x + b * c1.x + c * c2.x + d * p1.x,
                                       y: a * p0.y + b * c1.y + c * c2.y + d * p1.y))
                }
                current = p1
            case .closeSubpath:
                break
            @unknown default:
                break
            }
        }
        // 去掉贴太近的相邻点与闭合重复点
        var cleaned: [CGPoint] = []
        for p in pts {
            if let last = cleaned.last, hypot(p.x - last.x, p.y - last.y) < 0.002 { continue }
            cleaned.append(p)
        }
        if let first = cleaned.first, let last = cleaned.last, cleaned.count > 1,
           hypot(first.x - last.x, first.y - last.y) < 0.002 {
            cleaned.removeLast()
        }
        var model = cleaned.map { SIMD2<Float>(Float($0.x) - 0.5, 0.5 - Float($0.y)) }
        // 有向面积 < 0 说明是顺时针，反过来才能用右法线求外法线
        var area: Float = 0
        for i in 0..<model.count {
            let p = model[i], q = model[(i + 1) % model.count]
            area += p.x * q.y - q.x * p.y
        }
        if area < 0 { model.reverse() }
        return model
    }
}

// MARK: - 环境与闪粒

/// 自造环境光照：深色底 + 左上主柔光箱 + 顶部冷灯带 + 右侧补光（HDR 值可 > 1，形成金属高光）
enum BadgeEnvironment {
    static let cubeSize = 128

    static func makeCube(device: MTLDevice) -> MTLTexture? {
        let desc = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: cubeSize, mipmapped: false)
        desc.usage = [.shaderRead]
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        var data = [Float16](repeating: 0, count: cubeSize * cubeSize * 4 * 6)
        for face in 0..<6 {
            for y in 0..<cubeSize {
                for x in 0..<cubeSize {
                    let u = (Float(x) + 0.5) / Float(cubeSize) * 2 - 1
                    let v = (Float(y) + 0.5) / Float(cubeSize) * 2 - 1
                    let c = color(cubeDirection(face: face, u: u, v: v))
                    let i = ((face * cubeSize + y) * cubeSize + x) * 4
                    data[i] = Float16(c.x)
                    data[i + 1] = Float16(c.y)
                    data[i + 2] = Float16(c.z)
                    data[i + 3] = 1
                }
            }
        }
        data.withUnsafeBytes { raw in
            for face in 0..<6 {
                let base = raw.baseAddress!.advanced(by: face * cubeSize * cubeSize * 8)
                tex.replace(
                    region: MTLRegionMake2D(0, 0, cubeSize, cubeSize),
                    mipmapLevel: 0,
                    slice: face,
                    withBytes: base,
                    bytesPerRow: cubeSize * 8,
                    bytesPerImage: cubeSize * cubeSize * 8
                )
            }
        }
        return tex
    }

    /// 立方体 6 面的方向（GL 约定）：face 顺序 +X −X +Y −Y +Z −Z
    private static func cubeDirection(face: Int, u: Float, v: Float) -> SIMD3<Float> {
        switch face {
        case 0: normalize(SIMD3(1, -v, -u))
        case 1: normalize(SIMD3(-1, -v, u))
        case 2: normalize(SIMD3(u, 1, v))
        case 3: normalize(SIMD3(u, -1, -v))
        case 4: normalize(SIMD3(u, -v, 1))
        default: normalize(SIMD3(-u, -v, -1))
        }
    }

    private static func color(_ d: SIMD3<Float>) -> SIMD3<Float> {
        // 底色：下暗上亮
        var c = SIMD3<Float>(repeating: 0.03) + SIMD3<Float>(0.05, 0.06, 0.08) * smoothstep(-0.7, 0.9, d.y)
        // 主光：左上的大柔光箱。缎面要的是宽而平的受光面（smoothstep 出平顶），不是 pow 28 那种镜面热点
        let key = normalize(SIMD3<Float>(-0.50, 0.55, 0.67))
        let kd = max(dot(d, key), 0)
        c += SIMD3<Float>(1.0, 0.97, 0.93) * (smoothstep(0.42, 0.90, kd) * 1.05 + powf(kd, 4) * 0.25)
        // 顶部冷色灯带
        c += SIMD3<Float>(0.55, 0.72, 1.0) * powf(max(d.y, 0), 7) * 0.55
        // 右侧补光
        let fill = normalize(SIMD3<Float>(0.85, 0.10, 0.50))
        let fd = max(dot(d, fill), 0)
        c += SIMD3<Float>(0.45, 0.60, 0.95) * powf(fd, 6) * 0.45
        // 正前方弱柔光：正面静止时反射到的底色
        c += SIMD3<Float>(0.70, 0.75, 0.85) * powf(max(d.z, 0), 5) * 0.22
        // 下方暖色反弹
        c += SIMD3<Float>(0.35, 0.28, 0.22) * max(-d.y, 0) * 0.25
        return c
    }
}

/// 闪粒法线图：白噪声向量，采样时线性过滤 → 细碎的高光扰动
enum BadgeFlecks {
    static func makeTexture(device: MTLDevice, size: Int = 256) -> MTLTexture? {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: size, height: size, mipmapped: false)
        desc.usage = [.shaderRead]
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        // 固定种子的 LCG，保证每次启动的闪粒图案一致
        var state: UInt64 = 0x9E3779B97F4A7C15
        func next() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Float(state >> 40) / Float(1 << 24)
        }
        for i in 0..<(size * size) {
            let nx = next() * 2 - 1
            let ny = next() * 2 - 1
            bytes[i * 4] = UInt8(max(0, min(1, nx * 0.5 + 0.5)) * 255)
            bytes[i * 4 + 1] = UInt8(max(0, min(1, ny * 0.5 + 0.5)) * 255)
            bytes[i * 4 + 2] = 128
            bytes[i * 4 + 3] = 255
        }
        tex.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0, withBytes: bytes, bytesPerRow: size * 4)
        return tex
    }
}

// MARK: - 渲染器

/// 徽章 3D 渲染器：正/背面贴图由 SwiftUI 现成奖章烘焙，Metal 只负责币坯 + 反光
@MainActor
final class BadgeMetalRenderer: NSObject, MTKViewDelegate {
    /// 相机距离：让外缘中线（z = 0）恰好落在 280pt 画幅的 ~98.5%
    private static let cameraDistance: Float = 1.90
    private static let fovY: Float = .pi / 6

    private let commandQueue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let depthState: MTLDepthStencilState
    private let vertexBuffer: MTLBuffer
    private let indexBuffer: MTLBuffer
    private let indexCount: Int
    private let faceTexture: MTLTexture
    private let backTexture: MTLTexture
    private let fleckTexture: MTLTexture
    private let envTexture: MTLTexture

    private var uniforms: BadgeMetalUniforms
    private var angleRadians: Float = 0
    private var projection: simd_float4x4

    init?(device: MTLDevice, badge: AchievementBadge, earnedDate: Date?, pixelFormat: MTLPixelFormat, sampleCount: Int) {
        guard let queue = device.makeCommandQueue() else { return nil }
        guard let library = device.makeDefaultLibrary(),
              let vertexFn = library.makeFunction(name: "badgeVertex"),
              let fragmentFn = library.makeFunction(name: "badgeFragment") else { return nil }

        let pipelineDesc = MTLRenderPipelineDescriptor()
        pipelineDesc.vertexFunction = vertexFn
        pipelineDesc.fragmentFunction = fragmentFn
        pipelineDesc.rasterSampleCount = sampleCount
        pipelineDesc.depthAttachmentPixelFormat = .depth32Float
        let attachment = pipelineDesc.colorAttachments[0]!
        attachment.pixelFormat = pixelFormat
        // 预乘 alpha 直通合成，背景透明留给 SwiftUI 底板
        attachment.isBlendingEnabled = true
        attachment.sourceRGBBlendFactor = .one
        attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
        attachment.sourceAlphaBlendFactor = .one
        attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: pipelineDesc) else { return nil }

        let depthDesc = MTLDepthStencilDescriptor()
        depthDesc.depthCompareFunction = .less
        depthDesc.isDepthWriteEnabled = true
        guard let depthState = device.makeDepthStencilState(descriptor: depthDesc) else { return nil }

        let mesh = BadgeMeshBuilder.mesh(for: badge.form)
        guard let vertexBuffer = device.makeBuffer(
                  bytes: mesh.vertices,
                  length: mesh.vertices.count * MemoryLayout<BadgeMetalVertex>.stride,
                  options: .storageModeShared
              ),
              let indexBuffer = device.makeBuffer(
                  bytes: mesh.indices,
                  length: mesh.indices.count * MemoryLayout<UInt16>.stride,
                  options: .storageModeShared
              ) else { return nil }

        // 未解锁：正面灰章、背面是「尚未解锁」刻字灰板
        let faceContent = AnyView(BadgeMedalView(badge: badge, size: 256, isEarned: earnedDate != nil))
        let backContent: AnyView
        if let earnedDate {
            backContent = AnyView(BadgeBackView(badge: badge, earnedDate: earnedDate, size: 256))
        } else {
            backContent = AnyView(LockedBadgeBackView(badge: badge, size: 256))
        }
        guard let faceTexture = Self.bakedTexture(device: device, content: faceContent),
              let backTexture = Self.bakedTexture(device: device, content: backContent),
              let fleckTexture = BadgeFlecks.makeTexture(device: device),
              let envTexture = BadgeEnvironment.makeCube(device: device) else { return nil }

        // 侧壁色跟正面外环一致；月度挑战是银色，未解锁是灰金属
        let sideTint: SIMD4<Float>
        let sideDeep: SIMD4<Float>
        if earnedDate == nil {
            sideTint = SIMD4<Float>(0.42, 0.42, 0.45, 1)
            sideDeep = SIMD4<Float>(0.15, 0.15, 0.17, 1)
        } else {
            let shading = badge.category == .monthly ? BadgeMetal.silver.shading : badge.shading
            sideTint = Self.rgba(shading.base)
            sideDeep = Self.rgba(shading.deep)
        }

        self.commandQueue = queue
        self.pipeline = pipeline
        self.depthState = depthState
        self.vertexBuffer = vertexBuffer
        self.indexBuffer = indexBuffer
        self.indexCount = mesh.indices.count
        self.faceTexture = faceTexture
        self.backTexture = backTexture
        self.fleckTexture = fleckTexture
        self.envTexture = envTexture
        self.projection = simd_float4x4.perspective(fovY: Self.fovY, aspect: 1, near: 0.1, far: 10)
        self.uniforms = BadgeMetalUniforms(
            model: matrix_identity_float4x4,
            viewProjection: matrix_identity_float4x4,
            eye: SIMD4<Float>(0, 0, Self.cameraDistance, 1),
            sideTint: SIMD4<Float>(sideTint.x, sideTint.y, sideTint.z, 1),
            sideDeep: SIMD4<Float>(sideDeep.x, sideDeep.y, sideDeep.z, 1),
            // 闪粒：密度 3 让噪点约 1 纹素 = 1 屏幕像素（细砂感），强度减半不再像金葱粉
            params: SIMD4<Float>(3.0, 0.16, 0.85, 1.0)
        )
        super.init()
        rebuildMatrices()
    }

    func setAngle(_ degrees: Double) {
        angleRadians = Float(degrees * .pi / 180)
        rebuildMatrices()
    }

    private func rebuildMatrices() {
        uniforms.model = simd_float4x4.rotationY(angleRadians)
        uniforms.viewProjection = projection * simd_float4x4.translation(SIMD3<Float>(0, 0, -Self.cameraDistance))
    }

    // MARK: MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        guard size.height > 0 else { return }
        projection = simd_float4x4.perspective(fovY: Self.fovY, aspect: Float(size.width / size.height), near: 0.1, far: 10)
        rebuildMatrices()
        view.draw()
    }

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let pass = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depthState)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<BadgeMetalUniforms>.stride, index: 1)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<BadgeMetalUniforms>.stride, index: 1)
        encoder.setFragmentTexture(faceTexture, index: 0)
        encoder.setFragmentTexture(backTexture, index: 1)
        encoder.setFragmentTexture(fleckTexture, index: 2)
        encoder.setFragmentTexture(envTexture, index: 3)
        encoder.drawIndexedPrimitives(
            type: .triangle,
            indexCount: indexCount,
            indexType: .uint16,
            indexBuffer: indexBuffer,
            indexBufferOffset: 0
        )
        encoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    // MARK: 贴图烘焙

    /// 把 SwiftUI 视图渲染成位图贴图（3x：256pt → 768px，铺满 280pt @3x 的 840px 画布不糊）
    private static func bakedTexture<Content: View>(device: MTLDevice, content: Content) -> MTLTexture? {
        let renderer = ImageRenderer(content: content.frame(width: 256, height: 256).environment(\.colorScheme, .dark))
        renderer.scale = 3
        renderer.isOpaque = false
        guard let cg = renderer.cgImage else { return nil }
        let width = cg.width, height = cg.height
        let bytes = UnsafeMutablePointer<UInt8>.allocate(capacity: width * height * 4)
        defer { bytes.deallocate() }
        bytes.initialize(repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        // CGBitmapContext 首行即图顶行，直接画就是正向
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = [.shaderRead]
        guard let texture = device.makeTexture(descriptor: desc) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: width * 4)
        return texture
    }

    private static func rgba(_ color: Color) -> SIMD4<Float> {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return SIMD4<Float>(Float(r), Float(g), Float(b), Float(a))
    }
}

// MARK: - 矩阵

private extension simd_float4x4 {
    /// 右手系透视投影，深度映射到 Metal 的 [0, 1]
    static func perspective(fovY: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
        let ys = 1 / tanf(fovY * 0.5)
        let xs = ys / max(aspect, 0.001)
        let zs = far / (near - far)
        return simd_float4x4(columns: (
            SIMD4<Float>(xs, 0, 0, 0),
            SIMD4<Float>(0, ys, 0, 0),
            SIMD4<Float>(0, 0, zs, -1),
            SIMD4<Float>(0, 0, zs * near, 0)
        ))
    }

    static func translation(_ t: SIMD3<Float>) -> simd_float4x4 {
        simd_float4x4(columns: (
            SIMD4<Float>(1, 0, 0, 0),
            SIMD4<Float>(0, 1, 0, 0),
            SIMD4<Float>(0, 0, 1, 0),
            SIMD4<Float>(t.x, t.y, t.z, 1)
        ))
    }

    static func rotationY(_ radians: Float) -> simd_float4x4 {
        let c = cosf(radians), s = sinf(radians)
        return simd_float4x4(columns: (
            SIMD4<Float>(c, 0, -s, 0),
            SIMD4<Float>(0, 1, 0, 0),
            SIMD4<Float>(s, 0, c, 0),
            SIMD4<Float>(0, 0, 0, 1)
        ))
    }
}

private func smoothstep(_ edge0: Float, _ edge1: Float, _ x: Float) -> Float {
    let t = max(0, min(1, (x - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)
}
