import SwiftUI

/// 图表入场：淡入并从下方轻抬到位；ImageRenderer 离屏渲染（分享长图）传 animated: false 直接画终态
struct ChartReveal<Content: View>: View {
    var animated: Bool
    private let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool

    init(animated: Bool = true, @ViewBuilder content: () -> Content) {
        self.animated = animated
        self.content = content()
        _shown = State(initialValue: !animated)
    }

    var body: some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 10)
            .onAppear {
                guard animated else { return }
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(.easeOut(duration: 0.45)) { shown = true }
                }
            }
    }
}
