import SwiftUI
import SwiftData

struct SummaryView: View {
    var onAddWorkout: () -> Void
    @State private var showSettings: Bool = DebugLaunch.opensSettings
    @State private var showOpenWaterRecord: Bool = DebugLaunch.opensOpenWaterRecorder

    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]
    @Query private var goalsList: [SwimGoals]

    private var goals: SwimGoals? { goalsList.first }

    private var snapshots: [WorkoutSnapshot] { workouts.map(\.snapshot) }

    private var weekProgress: GoalProgress {
        GoalCalculator.progress(for: .week, goalMeters: goals?.weeklyMeters ?? 0, workouts: snapshots)
    }

    private var monthProgress: GoalProgress {
        GoalCalculator.progress(for: .month, goalMeters: goals?.monthlyMeters ?? 0, workouts: snapshots)
    }

    private var yearProgress: GoalProgress {
        GoalCalculator.progress(for: .year, goalMeters: goals?.yearlyMeters ?? 0, workouts: snapshots)
    }

    private var weekInterval: DateInterval {
        GoalCalculator.interval(for: .week, containing: Date(), calendar: GoalCalculator.makeCalendar())
    }

    private var weekSummary: WorkoutStats.Summary {
        WorkoutStats.summary(of: snapshots, in: weekInterval)
    }

    private var weekActiveDays: Int {
        WorkoutStats.activeDays(of: snapshots, in: weekInterval)
    }

    private var streakWeeks: Int {
        WorkoutStats.consecutiveWeekStreak(of: snapshots)
    }

    private var hasAnyGoal: Bool {
        weekProgress.isSet || monthProgress.isSet || yearProgress.isSet
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    goalCard
                    crossingSection
                    weekSection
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
                    Menu {
                        Button {
                            onAddWorkout()
                        } label: {
                            Label("添加训练", systemImage: "plus")
                        }
                        Button {
                            showOpenWaterRecord = true
                        } label: {
                            Label("记录公开水域", systemImage: "figure.open.water.swim")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                    }
                    .accessibilityLabel("添加")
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
            .fullScreenCover(isPresented: $showOpenWaterRecord) {
                OpenWaterRecordView()
            }
        }
    }

    private var goalCard: some View {
        VStack(spacing: 14) {
            GoalRingsView(week: weekProgress, month: monthProgress, year: yearProgress, size: 168)
            HStack(alignment: .top, spacing: 8) {
                GoalLegendColumn(progress: weekProgress, color: Theme.weekColor)
                GoalLegendColumn(progress: monthProgress, color: Theme.monthColor)
                GoalLegendColumn(progress: yearProgress, color: Theme.yearColor)
            }
            if !hasAnyGoal {
                Button {
                    showSettings = true
                } label: {
                    Text("设定里程目标")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.accent.opacity(0.16), in: Capsule())
                }
                .foregroundStyle(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle()
    }

    /// 横渡海峡卡：周 / 月 / 年换算在同一张卡上切换（无可用周期不显示）
    @ViewBuilder
    private var crossingSection: some View {
        let cards = periodCrossings
        if !cards.isEmpty {
            StraitCardView(crossings: cards)
        }
    }

    private var periodCrossings: [PeriodCrossing] {
        let pairs: [(GoalPeriod, Int)] = [
            (.week, weekProgress.currentMeters),
            (.month, monthProgress.currentMeters),
            (.year, yearProgress.currentMeters)
        ]
        return pairs.compactMap { period, meters in
            guard let crossing = StraitCatalog.crossing(for: meters) else { return nil }
            return PeriodCrossing(period: period, meters: meters, crossing: crossing)
        }
    }

    private var weekSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("本周概览")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                StatTile(title: "里程", value: SwimFormat.meters(weekSummary.distanceMeters), unit: "米")
                StatTile(title: "训练次数", value: "\(weekSummary.count)", unit: "次")
                StatTile(
                    title: "训练时长",
                    value: weekSummary.durationSeconds > 0 ? SwimFormat.durationLong(weekSummary.durationSeconds) : "—"
                )
                StatTile(
                    title: "平均配速",
                    value: weekSummary.avgPacePer100.map { SwimFormat.pace($0) } ?? "—",
                    unit: weekSummary.avgPacePer100 == nil ? nil : "/100米"
                )
                StatTile(title: "训练天数", value: "\(weekActiveDays)", unit: "天")
                StatTile(title: "连续训练", value: "\(streakWeeks)", unit: "周")
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("最近训练")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 4)
            if workouts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "figure.pool.swim")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text("还没有训练记录")
                        .font(.headline)
                    Button {
                        onAddWorkout()
                    } label: {
                        Text("添加训练")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(Theme.accent, in: Capsule())
                            .foregroundStyle(Theme.onAccent)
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
