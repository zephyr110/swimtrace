import SwiftUI

struct RootTabView: View {
    @State private var selection: AppTab = DebugLaunch.initialTab
    @State private var showAddWorkout: Bool = DebugLaunch.showsAddWorkout

    var body: some View {
        TabView(selection: $selection) {
            SummaryView(showAddWorkout: $showAddWorkout)
                .tabItem { Label("摘要", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.summary)

            HistoryView(showAddWorkout: $showAddWorkout)
                .tabItem { Label("历史", systemImage: "calendar") }
                .tag(AppTab.history)

            PaceView()
                .tabItem { Label("数据", systemImage: "chart.xyaxis.line") }
                .tag(AppTab.data)

            RecordsView()
                .tabItem { Label("纪录", systemImage: "trophy.fill") }
                .tag(AppTab.records)
        }
        .tint(Theme.accent)
        .sheet(isPresented: $showAddWorkout) {
            WorkoutFormView()
        }
    }
}
