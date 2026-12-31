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

    private var lastWeekInterval: DateInterval {
        let calendar = GoalCalculator.makeCalendar()
        let start = calendar.date(byAdding: .weekOfYear, value: -1, to: weekInterval.start) ?? weekInterval.start
        return DateInterval(start: start, end: weekInterval.start)
    }

    private var lastWeekSummary: WorkoutStats.Summary {
        WorkoutStats.summary(of: snapshots, in: lastWeekInterval)
    }

    /// "较上周 里程 +1,902 米 · 次数 +2 · 时长 +50:41"；两周都没练返回 nil
    private var weekComparisonText: String? {
        let now = weekSummary
        let before = lastWeekSummary
        guard now.count > 0 || before.count > 0 else { return nil }
        let distanceDelta = now.distanceMeters - before.distanceMeters
        let countDelta = now.count - before.count
        let durationDelta = now.durationSeconds - before.durationSeconds
        let distance = distanceDelta == 0
            ? "持平"
            : (distanceDelta > 0 ? "+" : "-") + "\(SwimFormat.meters(abs(distanceDelta))) 米"
        let count = countDelta == 0 ? "持平" : (countDelta > 0 ? "+" : "") + "\(countDelta) 次"
        let duration = abs(durationDelta) < 0.5
            ? "持平"
            : (durationDelta > 0 ? "+" : "-") + SwimFormat.durationLong(abs(durationDelta))
        return "较上周 里程 \(distance) · 次数 \(count) · 时长 \(duration)"
    }

    private var weekActiveDays: Int {
        WorkoutStats.activeDays(of: snapshots, in: weekInterval)
    }

    private var streakWeeks: Int {
        WorkoutStats.consecutiveWeekStreak(of: snapshots)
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
        GoalCardView(week: weekProgress, month: monthProgress, year: yearProgress) {
            showSettings = true
        }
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
            StatGrid(metrics: [
                StatMetric(
                    title: "里程",
                    value: SwimFormat.meters(weekSummary.distanceMeters),
                    unit: "米",
                    color: Theme.metricDistance
                ),
                StatMetric(title: "训练次数", value: "\(weekSummary.count)", unit: "次"),
                StatMetric(
                    title: "训练时长",
                    value: weekSummary.durationSeconds > 0 ? SwimFormat.durationLong(weekSummary.durationSeconds) : "—",
                    color: Theme.metricTime
                ),
                StatMetric(
                    title: "平均配速",
                    value: weekSummary.avgPacePer100.map { SwimFormat.pace($0) } ?? "—",
                    unit: weekSummary.avgPacePer100 == nil ? nil : "/100米",
                    color: Theme.metricPace
                ),
                StatMetric(title: "训练天数", value: "\(weekActiveDays)", unit: "天"),
                StatMetric(title: "连续训练", value: "\(streakWeeks)", unit: "周", color: Theme.exerciseGreen)
            ])
            if let comparison = weekComparisonText {
                Text(comparison)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .padding(.horizontal, 4)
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
