import SwiftUI

/// 按压缩放反馈：按下略缩 + 微透，松开弹回；替代 .plain（plain 会把系统按压反馈一并去掉）。
/// 减弱动效时只降透明度不缩放。
struct PressScaleButtonStyle: ButtonStyle {
    var scale: CGFloat
    var pressedOpacity: Double

    func makeBody(configuration: Configuration) -> some View {
        PressScaleBody(configuration: configuration, scale: scale, pressedOpacity: pressedOpacity)
    }
}

private struct PressScaleBody: View {
    let configuration: ButtonStyle.Configuration
    let scale: CGFloat
    let pressedOpacity: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? pressedOpacity : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressScaleButtonStyle {
    /// 卡片、整行等大块可点区域
    static var pressableCard: PressScaleButtonStyle { PressScaleButtonStyle(scale: 0.97, pressedOpacity: 0.9) }
    /// 胶囊、图标等小控件，缩得紧一点才看得出按下
    static var pressablePill: PressScaleButtonStyle { PressScaleButtonStyle(scale: 0.94, pressedOpacity: 0.8) }
}
