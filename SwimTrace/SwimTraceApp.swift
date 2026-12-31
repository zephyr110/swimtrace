import SwiftUI
import SwiftData
import UIKit

@main
struct SwimTraceApp: App {
    private let container: ModelContainer

    init() {
        Self.configureMonospacedChrome()
        let container = Persistence.makeContainer()
        #if DEBUG
        DebugSeeder.runIfNeeded(container: container)
        #endif
        self.container = container
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .fontDesign(.monospaced)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .modelContainer(container)
    }

    /// 导航栏标题与分段控件由 UIKit 渲染，吃不到 .fontDesign(.monospaced)，在这里补等宽字体
    private static func configureMonospacedChrome() {
        let navigation = UINavigationBarAppearance()
        navigation.configureWithDefaultBackground()
        navigation.largeTitleTextAttributes = [.font: UIFont.monospacedSystemFont(ofSize: 34, weight: .bold)]
        navigation.titleTextAttributes = [.font: UIFont.monospacedSystemFont(ofSize: 17, weight: .semibold)]
        UINavigationBar.appearance().standardAppearance = navigation
        UINavigationBar.appearance().scrollEdgeAppearance = navigation
        UINavigationBar.appearance().compactAppearance = navigation

        let segmentFont = UIFont.monospacedSystemFont(ofSize: 13, weight: .medium)
        for state in [UIControl.State.normal, .selected] {
            UISegmentedControl.appearance().setTitleTextAttributes([.font: segmentFont], for: state)
        }
    }
}
