import SwiftUI
import UIKit

/// 整页长图分享：把 tab 页内容按屏宽离屏渲染成一整张图（相当于整页截图，屏外内容也一并收进），四个 tab 页共用
enum PageShareRenderer {
    @MainActor
    static var screenWidth: CGFloat { screen.size.width }

    /// 渲染整页长图；失败返回 nil
    @MainActor
    static func render<Content: View>(_ content: Content) -> UIImage? {
        let (size, scale) = screen
        let page = content
            .frame(width: size.width)
            .background(Theme.background)
            // 离屏渲染没有窗口环境，不显式给深色的话 .primary/.secondary 等语义色会按浅色解析
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: page)
        renderer.scale = scale
        // 宽度钉成屏宽、高度不定，按内容自然撑开
        renderer.proposedSize = ProposedViewSize(width: size.width, height: nil)
        return renderer.uiImage
    }

    @MainActor
    private static var screen: (size: CGSize, scale: CGFloat) {
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            return (scene.screen.bounds.size, scene.screen.scale)
        }
        return (CGSize(width: 393, height: 852), 3)
    }
}
