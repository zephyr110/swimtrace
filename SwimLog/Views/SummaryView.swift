import SwiftUI
import SwiftData

struct SummaryView: View {
    @Binding var showAddWorkout: Bool
    @State private var showSettings: Bool = DebugLaunch.opensSettings

    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @Query private var goalsList: [SwimGoals]

    private var goals: SwimGoals? { goalsList.first }

    private var weekProgress: GoalProgress {
        GoalCalculator.progress(for: .week, goalMeters: goals?.weeklyMeters ?? 0, workouts: workouts.map(\.snapshot))
    }

    private var monthProgress: GoalProgress {
        GoalCalculator.progress(for: .month, goalMeters: goals?.monthlyMeters ?? 0, workouts: workouts.map(\.snapshot))
    }

    private var yearProgress: GoalProgress {
        GoalCalculator.progress(for: .year, goalMeters: goals?.yearlyMeters ?? 0, workouts: workouts.map(\.snapshot))
    }

    private var hasAnyGoal: Bool {
        weekProgress.isSet || monthProgress.isSet || yearProgress.isSet
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    goalCard
                    recentSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("摘要")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                    .accessibilityLabel("设置")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddWorkout = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                    }
                    .accessibilityLabel("添加训练")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let workout = workouts.first(where: { $0.id == id }) {
                    WorkoutDetailView(workout: workout)
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private var goalCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                GoalRingsView(week: weekProgress, month: monthProgress, year: yearProgress, size: 132)
                VStack(alignment: .leading, spacing: 12) {
                    GoalLegendRow(progress: weekProgress, color: Theme.weekColor)
                    GoalLegendRow(progress: monthProgress, color: Theme.monthColor)
                    GoalLegendRow(progress: yearProgress, color: Theme.yearColor)
                }
            }
            if !hasAnyGoal {
                Button {
                    showSettings = true
                } label: {
                    Text("设定里程目标")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Theme.accent.opacity(0.16), in: Capsule())
                }
                .foregroundStyle(Theme.accent)
            }
        }
        .cardStyle()
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("最近训练")
                .font(.system(size: 20, weight: .bold))
                .padding(.horizontal, 4)
            if workouts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "figure.pool.swim")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text("还没有训练记录")
                        .font(.headline)
                    Text("手动添加或从 Apple 健康导入游泳训练。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button {
                        showAddWorkout = true
                    } label: {
                        Text("添加训练")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(Theme.accent, in: Capsule())
                            .foregroundStyle(.black)
                    }
                }
                .frame(maxWidth: .infinity)
                .cardStyle()
            } else {
                VStack(spacing: 8) {
                    ForEach(workouts.prefix(4)) { workout in
                        NavigationLink(value: workout.id) {
                            WorkoutRow(workout: workout)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
