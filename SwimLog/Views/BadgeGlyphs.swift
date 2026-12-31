import SwiftUI

/// 泳姿专项徽章的手绘动物剪影：SF Symbols 没有海豚 / 海獭 / 青蛙 / 蝴蝶，用 Path 画单色剪影
/// 配合 even-odd 填充：外轮廓 + 套在里面的圆交替挖空（眼睛、翅斑、爪缝）
struct GlyphShape: Shape {
    let glyph: BadgeGlyph

    func path(in rect: CGRect) -> Path {
        var pen = GlyphPen(rect: rect)
        switch glyph {
        case .dolphin: pen.dolphin()
        case .butterfly: pen.butterfly()
        case .frog: pen.frog()
        case .otter: pen.otter()
        }
        return pen.path
    }
}

extension BadgeGlyph {
    /// 动物图标占奖牌边长的比例（构图宽窄不同，单独标定）
    var emblemSize: CGFloat {
        switch self {
        case .dolphin: 0.50
        case .butterfly: 0.40
        case .frog: 0.42
        case .otter: 0.50
        }
    }
}

/// 归一化坐标（0…1 方框）画笔
private struct GlyphPen {
    let rect: CGRect
    var path = Path()

    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
    }

    mutating func move(_ x: CGFloat, _ y: CGFloat) { path.move(to: p(x, y)) }
    mutating func quad(_ x: CGFloat, _ y: CGFloat, _ cx: CGFloat, _ cy: CGFloat) {
        path.addQuadCurve(to: p(x, y), control: p(cx, cy))
    }
    mutating func curve(_ x: CGFloat, _ y: CGFloat, _ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat) {
        path.addCurve(to: p(x, y), control1: p(c1x, c1y), control2: p(c2x, c2y))
    }
    mutating func close() { path.closeSubpath() }

    mutating func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) {
        path.addEllipse(in: CGRect(
            x: rect.minX + (cx - rx) * rect.width,
            y: rect.minY + (cy - ry) * rect.height,
            width: 2 * rx * rect.width,
            height: 2 * ry * rect.height
        ))
    }

    /// 方框内归一化圆（方框是正方形，所以是真圆）
    mutating func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
        ellipse(cx, cy, r, r)
    }

    // MARK: - 海豚（自由泳）：跃起的侧影，朝右

    mutating func dolphin() {
        move(0.96, 0.50)                            // 吻尖
        quad(0.78, 0.30, 0.90, 0.40)                // 吻 → 额
        curve(0.54, 0.16, 0.72, 0.17, 0.63, 0.13)   // 额 → 背弓顶
        quad(0.46, 0.18, 0.50, 0.15)                // 背 → 背鳍前缘基部
        quad(0.40, 0.03, 0.43, 0.05)                // 背鳍尖
        quad(0.35, 0.20, 0.38, 0.08)                // 背鳍后缘 → 基后
        curve(0.21, 0.42, 0.27, 0.29, 0.22, 0.35)   // 背 → 尾柄
        quad(0.06, 0.32, 0.12, 0.31)                // 尾鳍上叶尖
        quad(0.14, 0.44, 0.10, 0.41)                // 叶间凹
        quad(0.03, 0.58, 0.06, 0.50)                // 尾鳍下叶尖
        quad(0.22, 0.52, 0.14, 0.57)                // 回到尾柄下侧
        curve(0.42, 0.62, 0.30, 0.57, 0.35, 0.61)   // 腹前段
        quad(0.62, 0.64, 0.52, 0.65)                // 腹中
        quad(0.46, 0.86, 0.50, 0.77)                // 胸鳍尖
        quad(0.66, 0.68, 0.57, 0.81)                // 胸鳍后缘
        quad(0.86, 0.60, 0.78, 0.66)                // 腹 → 下颌
        quad(0.96, 0.50, 0.92, 0.57)                // 下颌 → 吻尖
        close()
        circle(0.83, 0.39, 0.026)                   // 眼睛（挖空）
    }

    // MARK: - 蝴蝶（蝶泳）：四片翅 + 细长身体 + 触角

    mutating func butterfly() {
        // 躯干（头身一体）
        ellipse(0.5, 0.52, 0.05, 0.27)

        for mirrored in [false, true] {
            func mx(_ x: CGFloat) -> CGFloat { mirrored ? 1 - x : x }
            // 上翅
            move(mx(0.44), 0.30)
            curve(mx(0.08), 0.10, mx(0.30), 0.01, mx(0.10), 0.02)
            curve(mx(0.05), 0.42, mx(0.02), 0.22, mx(0.01), 0.34)
            curve(mx(0.44), 0.50, mx(0.12), 0.52, mx(0.32), 0.54)
            close()
            circle(mx(0.23), 0.27, 0.062)           // 翅斑（挖空）
            // 下翅
            move(mx(0.44), 0.54)
            curve(mx(0.18), 0.62, mx(0.36), 0.56, mx(0.24), 0.58)
            curve(mx(0.15), 0.85, mx(0.09), 0.72, mx(0.11), 0.82)
            curve(mx(0.44), 0.70, mx(0.28), 0.95, mx(0.40), 0.85)
            close()
            circle(mx(0.28), 0.72, 0.042)           // 翅斑（挖空）
            // 触角：描边变填充，与身体留缝避免 even-odd 反相
            var antenna = Path()
            antenna.move(to: p(mx(0.49), 0.20))
            antenna.addQuadCurve(to: p(mx(0.30), 0.05), control: p(mx(0.42), 0.07))
            path.addPath(antenna.strokedPath(StrokeStyle(lineWidth: rect.width * 0.026, lineCap: .round)))
        }
    }

    // MARK: - 青蛙（蛙泳）：蹲坐宽身 + 头顶两个大眼包

    mutating func frog() {
        move(0.50, 0.94)                            // 底中
        quad(0.86, 0.78, 0.80, 0.93)                // 底 → 右下
        quad(0.85, 0.48, 0.88, 0.68)                // 右侧
        quad(0.86, 0.30, 0.88, 0.40)                // 右侧 → 右眼包右缘
        quad(0.69, 0.13, 0.83, 0.13)                // 右眼包顶
        quad(0.52, 0.30, 0.56, 0.14)                // 右眼包 → 中间凹
        quad(0.50, 0.37, 0.51, 0.33)                // 凹底
        quad(0.48, 0.30, 0.49, 0.33)                // 凹 → 左眼包
        quad(0.31, 0.13, 0.44, 0.14)                // 左眼包顶
        quad(0.14, 0.30, 0.17, 0.13)                // 左眼包 → 左缘
        quad(0.15, 0.48, 0.12, 0.40)                // 左侧
        quad(0.14, 0.78, 0.12, 0.68)                // 左下
        quad(0.50, 0.94, 0.20, 0.93)                // 底
        close()
        circle(0.31, 0.30, 0.080)                   // 左眼挖空
        circle(0.69, 0.30, 0.080)                   // 右眼挖空
        circle(0.31, 0.315, 0.034)                  // 瞳孔（挖空里再填）
        circle(0.69, 0.315, 0.034)
        path.addRoundedRect(
            in: CGRect(
                x: rect.minX + 0.34 * rect.width,
                y: rect.minY + 0.68 * rect.height,
                width: 0.32 * rect.width,
                height: 0.05 * rect.height
            ),
            cornerSize: CGSize(width: 0.025 * rect.width, height: 0.025 * rect.height)
        )                                           // 嘴缝（挖空）
    }

    // MARK: - 海獭（仰泳）：仰浮正面，圆头 + 小耳 + 圆身 + 胸前两爪

    mutating func otter() {
        move(0.50, 0.09)                            // 头顶
        quad(0.655, 0.13, 0.60, 0.07)               // 头顶右
        quad(0.745, 0.175, 0.72, 0.10)              // 右耳顶 → 耳右
        quad(0.69, 0.28, 0.745, 0.25)               // 耳 → 头右侧
        quad(0.64, 0.41, 0.68, 0.36)                // 头右下 → 颈
        quad(0.78, 0.68, 0.77, 0.52)                // 肩 → 身右
        quad(0.62, 0.93, 0.78, 0.85)                // 右下
        quad(0.38, 0.93, 0.50, 0.985)               // 底
        quad(0.22, 0.68, 0.22, 0.85)                // 左下
        quad(0.36, 0.41, 0.23, 0.52)                // 身左 → 肩
        quad(0.31, 0.28, 0.32, 0.36)                // 颈 → 头左侧
        quad(0.255, 0.175, 0.255, 0.25)             // 头左 → 左耳
        quad(0.345, 0.13, 0.28, 0.10)               // 左耳顶
        quad(0.50, 0.09, 0.40, 0.07)                // 头顶左 → 起点
        close()
        circle(0.425, 0.27, 0.035)                  // 左眼挖空
        circle(0.575, 0.27, 0.035)                  // 右眼挖空
        circle(0.425, 0.278, 0.014)                 // 瞳孔
        circle(0.575, 0.278, 0.014)
        ellipse(0.50, 0.345, 0.025, 0.018)          // 鼻
        circle(0.40, 0.60, 0.085)                   // 左爪：外圈挖缝
        circle(0.40, 0.60, 0.055)                   // 左爪：内圆保留
        circle(0.60, 0.60, 0.085)                   // 右爪：外圈挖缝
        circle(0.60, 0.60, 0.055)                   // 右爪：内圆保留
    }
}
