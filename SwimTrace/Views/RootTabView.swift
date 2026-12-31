import SwiftUI

struct RootTabView: View {
    @State private var selection: AppTab = DebugLaunch.initialTab
    @State private var newWorkout: NewWorkoutRequest? = DebugLaunch.showsAddWorkout ? NewWorkoutRequest(date: Date()) : nil

    var body: some View {
        TabView(selection: $selection) {
            SummaryView(onAddWorkout: { newWorkout = NewWorkoutRequest(date: Date()) })
                .tabItem { Label("摘要", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.summary)

            HistoryView(onAddWorkout: { newWorkout = NewWorkoutRequest(date: $0) })
                .tabItem { Label("历史", systemImage: "calendar") }
                .tag(AppTab.history)

            PaceView(onAddWorkout: { newWorkout = NewWorkoutRequest(date: Date()) })
                .tabItem { Label("数据", systemImage: "chart.xyaxis.line") }
                .tag(AppTab.data)

            RecordsView()
                .tabItem { Label("纪录", systemImage: "trophy.fill") }
                .tag(AppTab.records)
        }
        .tint(Theme.accent)
        .sheet(item: $newWorkout) { request in
            WorkoutFormView(defaultDate: request.date)
        }
    }
}
