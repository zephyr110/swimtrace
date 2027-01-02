import SwiftUI

/// 徽章详情全屏页：大徽章居中，左右拖动绕 Y 轴翻转看背面（刻着赢得日期）
/// 松手按甩动速度预测落点，带弹簧惯性停到最近的一面（正面或背面）
struct BadgeDetailView: View {
    let status: BadgeStatus

    @Environment(\.dismiss) private var dismiss
    /// 当前绕 Y 轴的角度（度）：0 = 正面，180 = 背面
    @State private var yaw: Double
    /// 本次拖动开始时的 yaw，拖动中在它基础上累加位移
    @State private var dragBase: Double?

    private let badgeSize: CGFloat = 280
    /// 水平拖动 1pt 转过的角度
    private static let degreesPerPoint: Double = 0.8
    private static let settle = Animation.spring(response: 0.9, dampingFraction: 0.85)

    init(status: BadgeStatus) {
        self.status = status
        _yaw = State(initialValue: DebugLaunch.badgeYaw ?? 0)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                stage
                hint
                Spacer(minLength: 0)
                info
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 44)
        }
    }

    private var topBar: some View {
        HStack {
            Spacer()
            SheetGlassButton(label: "关闭") { dismiss() } content: {
                Image(systemName: "xmark")
            }
        }
        .padding(.top, 12)
    }

    /// 翻转中的徽章：两态都走 Metal 3D 币坯（拖拽由 MTKView 内置手势接管），
    /// 无 Metal 环境退回旧 SwiftUI：已解锁是切片立体 + 背面刻字，未解锁是平面灰章
    private var stage: some View {
        let angle = BadgeSpin.normalized(yaw)
        let usesMetal = MetalBadgeView.isSupported
        return ZStack {
            if usesMetal {
                if status.isEarned {
                    // 原来的外发光：模糊的轮廓色垫在 3D 币后面
                    status.badge.form.outline(size: badgeSize)
                        .fill(stageShading.glow.opacity(0.30))
                        .blur(radius: badgeSize * 0.085)
                }
                MetalBadgeView(badge: status.badge, earnedDate: status.earnedDate, yaw: $yaw, size: badgeSize)
            } else if let date = status.earnedDate {
                let backAngle = angle > 0 ? angle - 180 : angle + 180
                if BadgeSpin.showsBack(angle) {
                    BadgeSolid(badge: status.badge, size: badgeSize, angle: backAngle, showsBack: true) {
                        BadgeBackView(badge: status.badge, earnedDate: date, size: badgeSize, lightShift: backAngle)
                    }
                } else {
                    BadgeSolid(badge: status.badge, size: badgeSize, angle: angle, showsBack: false) {
                        BadgeMedalView(badge: status.badge, size: badgeSize, isEarned: true, lightShift: angle)
                    }
                }
            } else {
                BadgeMedalView(badge: status.badge, size: badgeSize, isEarned: false, lightShift: angle)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            }
        }
        .frame(width: badgeSize, height: badgeSize)
        .contentShape(Rectangle())
        .gesture(spinGesture, isEnabled: !usesMetal)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("左右拖动可翻转徽章查看背面")
        .accessibilityAction(named: Text("翻转")) { flip() }
    }

    /// 外发光与 Metal 侧壁同色：月度挑战用银
    private var stageShading: MedalShading {
        status.badge.category == .monthly ? BadgeMetal.silver.shading : status.badge.shading
    }

    /// 未解锁也能翻转看背面，两态都显示拖动提示
    private var hint: some View {
        HStack(spacing: 5) {
            Image(systemName: "arrow.left.and.right")
            Text("左右拖动翻转")
        }
        .font(.footnote)
        .foregroundStyle(.tertiary)
        .padding(.top, 22)
        .accessibilityHidden(true)
    }

    private var info: some View {
        VStack(spacing: 8) {
            Text(status.badge.category.title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(status.badge.name)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)
            if let date = status.earnedDate {
                Text("你因\(status.badge.detail)而赢得此奖章。")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text("\(SwimFormat.fullDate(date)) 获得")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .monospacedDigit()
                    .padding(.top, 2)
            } else {
                Text(status.badge.detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                lockedProgress
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var lockedProgress: some View {
        if let progress = status.progress {
            VStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Theme.tertiaryFill)
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: progress > 0 ? max(6, geo.size.width * min(max(progress, 0), 1)) : 0)
                    }
                }
                .frame(width: 220, height: 6)
                if let text = status.progressText {
                    Text(text)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        } else {
            Text("尚未解锁")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    /// 横向拖动改 yaw；松手按 predictedEndTranslation 甩动落点，停到最近的整面
    private var spinGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                if dragBase == nil { dragBase = yaw }
                yaw = (dragBase ?? yaw) + Double(value.translation.width) * Self.degreesPerPoint
            }
            .onEnded { value in
                let base = dragBase ?? yaw
                dragBase = nil
                let projected = base + Double(value.predictedEndTranslation.width) * Self.degreesPerPoint
                withAnimation(Self.settle) {
                    yaw = BadgeSpin.settlement(projected: projected)
                }
            }
    }

    private func flip() {
        let settled = (yaw / 180).rounded() * 180
        withAnimation(Self.settle) {
            yaw = BadgeSpin.showsBack(settled) ? settled - 180 : settled + 180
        }
    }

    private var accessibilityText: String {
        if let date = status.earnedDate {
            return "\(status.badge.name)徽章，\(SwimFormat.fullDate(date)) 获得"
        }
        return "\(status.badge.name)徽章，未解锁，\(status.progressText ?? status.badge.detail)"
    }
}

/// 徽章翻面的角度数学：归一化到 (-180, 180]，甩动后停到最近的整面（180° 的整数倍）
enum BadgeSpin {
    /// 规约到 (-180, 180]：0 / ±360 为正面，±180 为背面
    static func normalized(_ degrees: Double) -> Double {
        var angle = degrees.truncatingRemainder(dividingBy: 360)
        if angle > 180 { angle -= 360 }
        if angle <= -180 { angle += 360 }
        return angle
    }

    /// 越过侧面（±90°）后显示背面
    static func showsBack(_ yaw: Double) -> Bool {
        abs(normalized(yaw)) > 90
    }

    /// 按预测落点停到最近的整面
    static func settlement(projected: Double) -> Double {
        (projected / 180).rounded() * 180
    }
}

// MARK: - 立体

/// 立体徽章：正面 / 背面 + 中间一层金属侧壁切片
/// 切片按深度从远到近叠，每片先绕竖轴转再按深度横移（相当于一块有厚度的实心板），转过侧面时露出厚度；
/// 背面比正面缩一圈，背面看去多出的沿就是圆底锅的锅沿
private struct BadgeSolid<Face: View>: View {
    let badge: AchievementBadge
    let size: CGFloat
    /// 当前分支的转角：正面分支 = yaw；背面分支 = yaw ∓ 180
    let angle: Double
    /// 朝前的是背面：切片由前往后叠，最后一层画背面
    let showsBack: Bool
    @ViewBuilder var face: () -> Face

    /// 总厚度（占边长）
    private static var thickness: CGFloat { 0.08 }
    /// 背面相对正面的缩小比例
    private static var inset: CGFloat { 0.05 }
    private static var sliceCount: Int { 24 }

    private var half: CGFloat { size * Self.thickness / 2 }
    private var lateral: CGFloat { CGFloat(sin(angle * .pi / 180)) }
    /// 背面分支是绕到背后看，深度方向在屏幕上反号
    private var depthSign: CGFloat { showsBack ? -1 : 1 }
    /// 切片几乎侧立时 cos 趋零，纯 2D 薄片会缩成一条线整枚消失；把角度钉在 cos ≈ 0.02，留住侧壁
    private var sliceAngle: Double {
        guard abs(angle) > 88 else { return angle }
        let flattened = acos(0.02) * 180 / .pi
        return angle < 0 ? -flattened : flattened
    }

    /// 侧壁的金属色：月度挑战用银，其余与正面外环同色；上亮下暗
    private var edgeFill: LinearGradient {
        let shading = badge.category == .monthly ? BadgeMetal.silver.shading : badge.shading
        return LinearGradient(
            colors: [
                shading.base.mixed(with: shading.highlight, ratio: 0.45),
                shading.base.mixed(with: shading.deep, ratio: 0.3),
                shading.deep
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        let outline = badge.form.outline(size: size)
        let edge = edgeFill
        return ZStack {
            ForEach(0..<Self.sliceCount, id: \.self) { index in
                slice(index, outline: outline, edge: edge)
            }
            face()
                .scaleEffect(showsBack ? 1 - Self.inset : 1)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
                .offset(x: half * lateral)
        }
    }

    /// 第 index 片：世界坐标里正面在 +z、背面在 −z；由远到近排，越靠前越大
    private func slice(_ index: Int, outline: AnyShape, edge: LinearGradient) -> some View {
        let u = CGFloat(index) / CGFloat(Self.sliceCount - 1)
        let z = depthSign * (-half + 2 * half * u)
        return outline
            .fill(edge)
            .scaleEffect(1 - Self.inset * (half - z) / (2 * half))
            .rotation3DEffect(.degrees(sliceAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .offset(x: depthSign * z * lateral)
    }
}

// MARK: - 背面

/// 徽章背面：整面金属渐变 + 浮雕刻字（赢得日期 / 日期 / 泳迹字标）；月度挑战是银色六边形
struct BadgeBackView: View {
    let badge: AchievementBadge
    let earnedDate: Date
    var size: CGFloat = 280
    /// 背面自身坐标系里的受光角（度）
    var lightShift: Double = 0

    var body: some View {
        let shading = badge.backShading
        BadgeBackPlate(badge: badge, shading: shading, size: size, lightShift: lightShift) {
            VStack(spacing: size * 0.014) {
                Text("赢得日期")
                    .font(.system(size: size * 0.048, weight: .semibold))
                Text(SwimFormat.fullDate(earnedDate))
                    .font(.system(size: size * 0.078, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("泳迹")
                    .font(.system(size: size * 0.062, weight: .heavy))
                    .foregroundStyle(shading.mark)
                    .padding(.top, size * 0.03)
            }
            .engraved(size: size, shading: shading)
        }
    }
}

/// 未解锁徽章的背面：整面灰金属，只刻「尚未解锁」与「泳迹」
struct LockedBadgeBackView: View {
    let badge: AchievementBadge
    var size: CGFloat = 280

    var body: some View {
        let shading = BackShading.locked
        BadgeBackPlate(badge: badge, shading: shading, size: size) {
            VStack(spacing: size * 0.014) {
                Text("尚未解锁")
                    .font(.system(size: size * 0.066, weight: .bold))
                Text("泳迹")
                    .font(.system(size: size * 0.062, weight: .heavy))
                    .foregroundStyle(shading.mark)
                    .padding(.top, size * 0.03)
            }
            .engraved(size: size, shading: shading)
        }
    }
}

/// 背面底板：金属渐变 + 角向反光 + 凹面光影 + 描边，刻字由调用方给出并按形状缩放下移
private struct BadgeBackPlate<Content: View>: View {
    let badge: AchievementBadge
    let shading: BackShading
    let size: CGFloat
    var lightShift: Double = 0
    @ViewBuilder var engraving: () -> Content

    var body: some View {
        let outline = badge.form.outline(size: size)
        let layout = badge.form.backContent
        ZStack {
            outline.fill(
                RadialGradient(
                    colors: [shading.center, shading.center.mixed(with: shading.edge, ratio: 0.6), shading.edge],
                    center: UnitPoint(x: 0.5, y: 0.42),
                    startRadius: 0,
                    endRadius: size * 0.66
                )
            )
            // 角向明暗让整面金属有反光流动感，随翻转转动
            outline.fill(
                AngularGradient(
                    stops: [
                        // 首尾同色，角向渐变在 0/1 接缝处才不会出现硬边
                        .init(color: .white.opacity(0.16), location: 0.00),
                        .init(color: .clear, location: 0.14),
                        .init(color: .black.opacity(0.18), location: 0.33),
                        .init(color: .clear, location: 0.47),
                        .init(color: .white.opacity(0.14), location: 0.55),
                        .init(color: .clear, location: 0.68),
                        .init(color: .black.opacity(0.16), location: 0.84),
                        .init(color: .white.opacity(0.16), location: 1.00)
                    ],
                    center: .center,
                    angle: .degrees(210 + lightShift)
                )
            )
            // 凹面（圆底锅的锅内）：光从左上来，左上内壁落影、右下内壁受光
            outline.fill(
                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.36), location: 0.0),
                        .init(color: Color.black.opacity(0.12), location: 0.26),
                        .init(color: .clear, location: 0.5),
                        .init(color: Color.white.opacity(0.06), location: 0.77),
                        .init(color: Color.white.opacity(0.20), location: 1.0)
                    ],
                    startPoint: UnitPoint(angle: 225 + lightShift),
                    endPoint: UnitPoint(angle: 45 + lightShift)
                )
            )
            outline.stroke(Color.black.opacity(0.32), lineWidth: max(1, size * 0.008))
            engraving()
                .scaleEffect(layout.scale)
                .offset(y: size * layout.offsetY)
        }
        .frame(width: size, height: size)
    }
}

private extension View {
    /// 浮雕刻字：向下本影 + 顶部高光
    func engraved(size: CGFloat, shading: BackShading) -> some View {
        foregroundStyle(shading.text)
            .shadow(color: .black.opacity(0.35), radius: 0.5, y: size * 0.006)
            .shadow(color: shading.mark.opacity(0.28), radius: 0.5, y: -size * 0.004)
    }
}

/// 背面的配色：中心到边缘的金属渐变 + 刻字色 + 字标色
private struct BackShading {
    let center: Color
    let edge: Color
    let text: Color
    let mark: Color

    /// 未解锁背板：暗灰金属，刻字亮灰
    static let locked = BackShading(
        center: Color(white: 0.34),
        edge: Color(white: 0.15),
        text: Color(white: 0.74),
        mark: Color(white: 0.60)
    )
}

private extension AchievementBadge {
    /// 背面整面金属：月度挑战用银，金属档用本档金属，其余用 tint
    var backShading: BackShading {
        if category == .monthly { return BadgeMetal.silver.backShading }
        if let metal { return metal.backShading }
        let c = tint.gradientColors
        return BackShading(
            center: c[0].mixed(with: .black, ratio: 0.08),
            edge: c[0].mixed(with: .black, ratio: 0.42),
            text: c[0].mixed(with: .white, ratio: 0.62),
            mark: c[0].mixed(with: .white, ratio: 0.92)
        )
    }
}

private extension BadgeMetal {
    /// 背面的整面金属色（金：中心 #b39e4c → 边缘 #736631，刻字 #edde6b）
    var backShading: BackShading {
        switch self {
        case .gold:
            BackShading(
                center: Color(red: 0.70, green: 0.62, blue: 0.30),
                edge: Color(red: 0.45, green: 0.40, blue: 0.19),
                text: Color(red: 0.93, green: 0.87, blue: 0.42),
                mark: Color(red: 1.0, green: 1.0, blue: 0.56)
            )
        case .silver:
            BackShading(
                center: Color(red: 0.62, green: 0.66, blue: 0.71),
                edge: Color(red: 0.34, green: 0.38, blue: 0.43),
                text: Color(red: 0.93, green: 0.96, blue: 0.99),
                mark: Color(red: 1.0, green: 1.0, blue: 1.0)
            )
        case .bronze:
            BackShading(
                center: Color(red: 0.66, green: 0.45, blue: 0.28),
                edge: Color(red: 0.37, green: 0.24, blue: 0.14),
                text: Color(red: 0.96, green: 0.80, blue: 0.60),
                mark: Color(red: 1.0, green: 0.90, blue: 0.76)
            )
        }
    }
}

private extension BadgeForm {
    /// 背面刻字的缩放与下移：尖角多的形状往中心收
    var backContent: (scale: CGFloat, offsetY: CGFloat) {
        switch self {
        case .circle: (1.0, 0)
        case .roundedRect: (0.98, 0)
        case .triangle: (0.68, 0.10)
        case .shield: (0.90, 0.02)
        case .hexagon: (0.92, 0)
        case .diamond: (0.80, 0)
        case .roundShield: (0.86, 0.02)
        case .tile: (0.92, 0)
        case .pentagon: (0.86, 0.05)
        case .deltaShield: (0.80, -0.04)
        }
    }
}
