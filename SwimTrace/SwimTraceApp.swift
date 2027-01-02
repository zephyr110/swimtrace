import SwiftUI
import SwiftData

@main
struct SwimTraceApp: App {
    private let container: ModelContainer

    init() {
        let container = Persistence.makeContainer()
        #if DEBUG
        DebugSeeder.runIfNeeded(container: container)
        #endif
        self.container = container
    }

    var body: some Scene {
        WindowGroup {
            rootView
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .modelContainer(container)
    }

    @ViewBuilder
    private var rootView: some View {
        #if DEBUG
        if DebugLaunch.showsWidgetGallery {
            WidgetGalleryView()
        } else if DebugLaunch.showsMonthlyGallery {
            MonthlyBadgeGalleryView()
        } else if DebugLaunch.showsBadgeGallery {
            BadgeGalleryView()
        } else {
            RootTabView()
        }
        #else
        RootTabView()
        #endif
    }
}
