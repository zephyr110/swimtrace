import SwiftUI
import SwiftData

struct HistoryView: View {
    @Binding var showAddWorkout: Bool

    @State private var monthAnchor: Date = Date()
    @State private var selectedDay: Date = Date()
    @State private var path: [UUID] = DebugLaunch.historyDetailWorkoutID.map { [$0] } ?? []

    @Query(sort: \SwimWorkout.date, order: .reverse) private var workouts: [SwimWorkout]

    private var calendar: Calendar { Calendar.autoupdatingCurrent }

    private var snapshots: [WorkoutSnapshot] { workouts.map(\.snapshot) }

    private var days: [CalendarDay] {
        MonthGrid.days(forMonthContaining: monthAnchor, workouts: snapshots, calendar: calendar)
    }

    private var maxDayDistance: Int {
        max(1, days.map(\.distanceMeters).max() ?? 1)
    }

    private var monthTotalMeters: Int {
        days.reduce(0) { $0 + $1.distanceMeters }
    }

    private var monthTotalCount: Int {
        days.reduce(0) { $0 + $1.workoutCount }
    }

    private var selectedWorkouts: [SwimWorkout] {
        workouts.filter { calendar.isDate($0.date, inSameDayAs: selectedDay) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 16) {
                    calendarCard
                    daySection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("历史")
            .toolbar {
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
        }
    }

    // MARK: - 月历卡片

    private var calendarCard: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    shiftMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("上一月")
                Spacer()
                VStack(spacing: 2) {
                    Text(SwimFormat.yearMonth(monthAnchor))
                        .font(.headline.weight(.bold))
                    Text(monthTotalCount > 0
                         ? "\(monthTotalCount) 次 · \(SwimFormat.meters(monthTotalMeters)) 米"
                         : "暂无训练")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                Button {
                    shiftMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.headline)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("下一月")
            }
            .foregroundStyle(.primary)

            HStack(spacing: 0) {
                ForEach(MonthGrid.weekdaySymbols(calendar: calendar), id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(days) { day in
                    if let date = day.date {
                        dayCell(day: day, date: date)
                    } else {
                        Color.clear
                            .frame(height: 43)
                    }
                }
            }
        }
        .cardStyle()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let dx = value.translation.width
                    guard abs(dx) > abs(value.translation.height) else { return }
                    shiftMonth(dx < 0 ? 1 : -1)
                }
        )
    }

    private func dayCell(day: CalendarDay, date: Date) -> some View {
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDay)
        let isFuture = date > calendar.startOfDay(for: Date())
        let barHeight: CGFloat = day.distanceMeters > 0
            ? 3 + sqrt(Double(day.distanceMeters) / Double(maxDayDistance)) * 7
            : 0

        return Button {
            selectedDay = date
        } label: {
            VStack(spacing: 2) {
                Text("\(day.dayNumber)")
                    .font(.system(size: 16, weight: (isToday || isSelected) ? .bold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isToday ? Theme.accent : (isFuture ? Color(uiColor: .tertiaryLabel) : .primary))
                    .frame(width: 28, height: 28)
                    .background(
                        Circle()
                            .fill(Theme.accent.opacity(isSelected ? 0.20 : 0))
                    )
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: 4, height: barHeight)
                    .opacity(day.distanceMeters > 0 ? 1 : 0)
                    .frame(height: 10, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 43)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func shiftMonth(_ delta: Int) {
        guard let newAnchor = calendar.date(byAdding: .month, value: delta, to: monthAnchor) else { return }
        monthAnchor = newAnchor
        // 选中新月份里最近有训练的一天，否则月首
        if let match = workouts.first(where: { calendar.isDate($0.date, equalTo: newAnchor, toGranularity: .month) }) {
            selectedDay = match.date
        } else if let monthStart = calendar.dateInterval(of: .month, for: newAnchor)?.start {
            selectedDay = monthStart
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    // MARK: - 选中日

    private var daySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(SwimFormat.monthDay(selectedDay)) \(SwimFormat.weekday(selectedDay))")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                if !selectedWorkouts.isEmpty {
                    let total = selectedWorkouts.reduce(0) { $0 + $1.distanceMeters }
                    Text("\(selectedWorkouts.count) 次 · \(SwimFormat.meters(total)) 米")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.horizontal, 4)

            if selectedWorkouts.isEmpty {
                VStack(spacing: 12) {
                    Text("这一天没有训练记录")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button {
                        showAddWorkout = true
                    } label: {
                        Text("添加训练")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 10)
                            .background(Theme.accent.opacity(0.16), in: Capsule())
                            .foregroundStyle(Theme.accent)
                    }
                }
                .frame(maxWidth: .infinity)
                .cardStyle()
            } else {
                VStack(spacing: 8) {
                    ForEach(selectedWorkouts) { workout in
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
