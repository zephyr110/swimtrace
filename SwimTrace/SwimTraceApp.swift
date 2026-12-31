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
            RootTabView()
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
        .modelContainer(container)
    }
}
