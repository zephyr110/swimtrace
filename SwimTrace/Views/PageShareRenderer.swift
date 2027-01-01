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
        return LongImageRenderer.render(content, width: size.width, scale: scale, background: Theme.background)
    }

    @MainActor
    private static var screen: (size: CGSize, scale: CGFloat) {
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            return (scene.screen.bounds.size, scene.screen.scale)
        }
        return (CGSize(width: 393, height: 852), 3)
    }
}

/// 屏宽长图（整页分享 / 训练详情海报）共用：固定深色主题、宽度钉成屏宽、高度按内容自然撑开。
/// ImageRenderer 输出的位图高度超过 8192 像素会整张空白（离屏上下文上限），所以先量高度再压低倍率
@MainActor
enum LongImageRenderer {
    /// 上限留一点余量：不同倍率下文字取整会让内容高度略有出入
    private static let maxPixelHeight: CGFloat = 8000

    static func render<Content: View>(_ content: Content, width: CGFloat, scale: CGFloat, background: Color) -> UIImage? {
        let page = content
            .frame(width: width)
            .background(background)
            // 离屏渲染没有窗口环境，不显式给深色的话 .primary/.secondary 等语义色会按浅色解析
            .environment(\.colorScheme, .dark)
        // 先在 1x 下量出内容高度（空图也会回报尺寸），再选不超过像素上限的最大倍率
        let probe = ImageRenderer(content: page)
        probe.scale = 1
        probe.proposedSize = ProposedViewSize(width: width, height: nil)
        guard let height = probe.uiImage?.size.height, height > 0 else { return nil }
        let renderer = ImageRenderer(content: page)
        renderer.scale = min(scale, (maxPixelHeight / height * 100).rounded(.down) / 100)
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer.uiImage
    }
}
