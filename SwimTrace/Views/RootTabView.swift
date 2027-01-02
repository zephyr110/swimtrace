import SwiftUI
import SwiftData

struct RootTabView: View {
    @State private var selection: AppTab = DebugLaunch.initialTab
    @State private var newWorkout: NewWorkoutRequest? = DebugLaunch.showsAddWorkout ? NewWorkoutRequest(date: Date()) : nil
    @Query private var workouts: [SwimWorkout]
    @Query private var goalsList: [SwimGoals]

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
        .task(id: widgetDataSignature) {
            WidgetSync.refresh(workouts: workouts, goals: goalsList.first)
        }
    }

    /// 小组件快照相关的数据指纹：训练或目标一变就重刷（同一次启动里改泳迹、改目标、删记录都能带到小组件）
    private var widgetDataSignature: WidgetDataSignature {
        WidgetDataSignature(
            count: workouts.count,
            meters: workouts.reduce(0) { $0 + $1.distanceMeters },
            duration: workouts.reduce(0) { $0 + $1.durationSeconds },
            dateSum: workouts.reduce(0) { $0 + $1.date.timeIntervalSinceReferenceDate },
            strokeSum: workouts.reduce(0) { $0 + ($1.strokeCount ?? 0) },
            heartRateSum: workouts.reduce(0) { $0 + ($1.averageHeartRate ?? 0) },
            weeklyGoal: goalsList.first?.weeklyMeters ?? 0,
            monthlyGoal: goalsList.first?.monthlyMeters ?? 0,
            yearlyGoal: goalsList.first?.yearlyMeters ?? 0
        )
    }
}

private struct WidgetDataSignature: Equatable {
    var count: Int
    var meters: Int
    var duration: Double
    var dateSum: Double
    var strokeSum: Int
    var heartRateSum: Int
    var weeklyGoal: Int
    var monthlyGoal: Int
    var yearlyGoal: Int
}
