import SwiftUI
import SwiftData

struct HistoryView: View {
    enum CalendarMode: String, CaseIterable, Identifiable {
        case month = "月"
        case year = "年"

        var id: String { rawValue }
    }

    private struct YearMonthGrid: Identifiable {
        var month: Date
        var days: [CalendarDay]

        var id: Date { month }
    }

    var onAddWorkout: (Date) -> Void

    @State private var mode: CalendarMode = DebugLaunch.historyShowsYear ? .year : .month
    @State private var monthAnchor: Date = Date()
    @State private var selectedDay: Date = Date()
    @State private var path: [UUID] = DebugLaunch.historyDetailWorkoutID.map { [$0] } ?? []
    @State private var sharePayload: SharePosterPayload?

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

    private var monthActiveDays: Int {
        days.filter { $0.workoutCount > 0 }.count
    }

    private var selectedWorkouts: [SwimWorkout] {
        workouts.filter { calendar.isDate($0.date, inSameDayAs: selectedDay) }
    }

    // MARK: - 年维度数据

    private var year: Int { calendar.component(.year, from: monthAnchor) }

    private var yearMonthGrids: [YearMonthGrid] {
        (1...12).compactMap { monthNumber in
            calendar.date(from: DateComponents(year: year, month: monthNumber, day: 1)).map { month in
                YearMonthGrid(
                    month: month,
                    days: MonthGrid.days(forMonthContaining: month, workouts: snapshots, calendar: calendar)
                )
            }
        }
    }

    private var yearMaxDayDistance: Int {
        max(1, yearMonthGrids.flatMap(\.days).map(\.distanceMeters).max() ?? 1)
    }

    private var yearTotalMeters: Int {
        yearMonthGrids.flatMap(\.days).reduce(0) { $0 + $1.distanceMeters }
    }

    private var yearTotalCount: Int {
        yearMonthGrids.flatMap(\.days).reduce(0) { $0 + $1.workoutCount }
    }

    private var yearActiveDays: Int {
        yearMonthGrids.flatMap(\.days).filter { $0.workoutCount > 0 }.count
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                pageContent()
            }
            .background(Theme.background)
            .navigationTitle("历史")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            onAddWorkout(newWorkoutDate())
                        } label: {
                            Label("添加训练", systemImage: "plus")
                        }
                        Divider()
                        Button {
                            prepareShare()
                        } label: {
                            Label("分享历史", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("更多")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let workout = workouts.first(where: { $0.id == id }) {
                    WorkoutDetailView(workout: workout)
                }
            }
            .onChange(of: mode) { _, newMode in
                if newMode == .month { selectDay(inMonthOf: monthAnchor) }
            }
            .sheet(item: $sharePayload) { payload in
                SharePreviewSheet(image: payload.image, accessibilityLabel: "历史分享预览", isLongImage: true)
            }
        }
    }

    /// 整页内容：屏幕滚动区与分享长图共用
    private func pageContent(forShare: Bool = false) -> some View {
        VStack(spacing: 16) {
            calendarCard
            if mode == .month {
                daySection(forShare: forShare)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 24)
    }

    /// 整页长图离屏渲染，成功后弹预览
    private func prepareShare() {
        guard let image = PageShareRenderer.render(pageContent(forShare: true)) else { return }
        sharePayload = SharePosterPayload(image: image)
    }

    // MARK: - 日历卡片

    private var calendarCard: some View {
        VStack(spacing: 12) {
            PillSwitch(options: CalendarMode.allCases, label: \.rawValue, selection: $mode)

            HStack {
                Button {
                    shift(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(mode == .month ? "上一月" : "上一年")
                Spacer()
                VStack(spacing: 2) {
                    Text(mode == .month ? SwimFormat.yearMonth(monthAnchor) : "\(year)年")
                        .font(.headline.weight(.bold))
                    Text(headerSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                Button {
                    shift(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(mode == .month ? "下一月" : "下一年")
            }
            .foregroundStyle(.primary)

            if mode == .month {
                monthGrid
            } else {
                yearGrid
            }
        }
        .cardStyle()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let dx = value.translation.width
                    guard abs(dx) > abs(value.translation.height) else { return }
                    shift(dx < 0 ? 1 : -1)
                }
        )
    }

    private var headerSubtitle: String {
        switch mode {
        case .month:
            return monthTotalCount > 0
                ? "\(monthTotalCount) 次 · \(monthActiveDays) 天 · \(SwimFormat.meters(monthTotalMeters)) 米"
                : "暂无训练"
        case .year:
            return yearTotalCount > 0
                ? "\(yearTotalCount) 次 · \(yearActiveDays) 天 · \(SwimFormat.meters(yearTotalMeters)) 米"
                : "暂无训练"
        }
    }

    private var monthGrid: some View {
        VStack(spacing: 12) {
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
                            .frame(height: 44)
                    }
                }
            }
        }
    }

    // MARK: - 年视图（12 个迷你月历）

    private var yearGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 14) {
            ForEach(yearMonthGrids) { entry in
                monthBlock(entry)
            }
        }
    }

    private func monthBlock(_ entry: YearMonthGrid) -> some View {
        let monthNumber = calendar.component(.month, from: entry.month)
        let isAnchorMonth = calendar.isDate(entry.month, equalTo: monthAnchor, toGranularity: .month)
        let weeks = MonthGrid.weekRows(from: entry.days, fixedWeeks: 6)
        let count = entry.days.reduce(0) { $0 + $1.workoutCount }

        return Button {
            openMonth(entry.month)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(monthNumber)月")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isAnchorMonth ? Theme.accent : .primary)
                VStack(spacing: 3) {
                    HStack(spacing: 2) {
                        ForEach(MonthGrid.weekdaySymbols(calendar: calendar), id: \.self) { symbol in
                            Text(symbol)
                                .font(.system(size: 7, weight: .medium))
                                .foregroundStyle(.tertiary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(weeks.indices, id: \.self) { rowIndex in
                        HStack(spacing: 2) {
                            ForEach(weeks[rowIndex]) { day in
                                miniDayCell(day)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count > 0 ? "\(monthNumber)月，\(count) 次训练" : "\(monthNumber)月")
    }

    @ViewBuilder
    private func miniDayCell(_ day: CalendarDay) -> some View {
        if let date = day.date {
            let isToday = calendar.isDateInToday(date)
            let isFuture = date > calendar.startOfDay(for: Date())
            Circle()
                .fill(dotColor(for: day, isFuture: isFuture))
                .frame(width: 8, height: 8)
                .frame(maxWidth: .infinity)
                .overlay {
                    if isToday {
                        Circle()
                            .stroke(Theme.accent, lineWidth: 1)
                            .frame(width: 11, height: 11)
                    }
                }
        } else {
            Color.clear
                .frame(height: 8)
                .frame(maxWidth: .infinity)
        }
    }

    /// 有训练按当年最大单日里程做深浅；空日淡灰，未来日期更淡
    private func dotColor(for day: CalendarDay, isFuture: Bool) -> Color {
        guard day.distanceMeters > 0 else {
            return isFuture ? Theme.quaternaryFill : Theme.tertiaryFill
        }
        let ratio = sqrt(Double(day.distanceMeters) / Double(yearMaxDayDistance))
        return Theme.accent.opacity(0.35 + 0.65 * ratio)
    }

    // MARK: - 月视图日格

    private func dayCell(day: CalendarDay, date: Date) -> some View {
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDay)
        let isFuture = date > calendar.startOfDay(for: Date())
        let barHeight: CGFloat = day.distanceMeters > 0
            ? 3 + sqrt(Double(day.distanceMeters) / Double(maxDayDistance)) * 7
            : 0

        return Button {
            selectedDay = date
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 2) {
                Text("\(day.dayNumber)")
                    .font(.system(size: 16, weight: (isToday || isSelected) ? .bold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(isToday ? Theme.accent : (isFuture ? Theme.tertiaryLabel : .primary))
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
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressablePill)
        .animation(.snappy(duration: 0.2), value: isSelected)
        .accessibilityLabel(
            day.distanceMeters > 0
                ? "\(day.dayNumber)日，\(SwimFormat.meters(day.distanceMeters)) 米"
                : "\(day.dayNumber)日"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - 翻页与选中

    private func shift(_ delta: Int) {
        switch mode {
        case .month: shiftMonth(delta)
        case .year: shiftYear(delta)
        }
    }

    private func shiftMonth(_ delta: Int) {
        guard let newAnchor = calendar.date(byAdding: .month, value: delta, to: monthAnchor) else { return }
        monthAnchor = newAnchor
        selectDay(inMonthOf: newAnchor)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func shiftYear(_ delta: Int) {
        guard let newAnchor = calendar.date(byAdding: .year, value: delta, to: monthAnchor) else { return }
        monthAnchor = newAnchor
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// 选中该月里最近有训练的一天，否则月首
    private func selectDay(inMonthOf anchor: Date) {
        if let match = workouts.first(where: { calendar.isDate($0.date, equalTo: anchor, toGranularity: .month) }) {
            selectedDay = match.date
        } else if let monthStart = calendar.dateInterval(of: .month, for: anchor)?.start {
            selectedDay = monthStart
        }
    }

    private func openMonth(_ month: Date) {
        monthAnchor = month
        mode = .month
        selectDay(inMonthOf: month)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// 添加训练表单的默认日期：所选那天沿用当前时间（选的是今天则直接用现在）
    private func newWorkoutDate() -> Date {
        let now = Date()
        guard !calendar.isDate(selectedDay, inSameDayAs: now) else { return now }
        let time = calendar.dateComponents([.hour, .minute], from: now)
        return calendar.date(
            bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: selectedDay
        ) ?? selectedDay
    }

    // MARK: - 选中日

    private func daySection(forShare: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(SwimFormat.monthDay(selectedDay)) \(SwimFormat.weekday(selectedDay))")
                    .font(.title3.weight(.bold))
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
                        onAddWorkout(newWorkoutDate())
                    } label: {
                        Text("添加训练")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(Theme.accent.opacity(0.16), in: Capsule())
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.pressablePill)
                }
                .frame(maxWidth: .infinity)
                .cardStyle()
            } else {
                VStack(spacing: 8) {
                    ForEach(selectedWorkouts) { workout in
                        // 离屏渲染没有 NavigationStack，NavigationLink 会把内容画成禁用的发暗态
                        if forShare {
                            WorkoutRow(workout: workout, showsDate: false)
                        } else {
                            NavigationLink(value: workout.id) {
                                WorkoutRow(workout: workout, showsDate: false)
                            }
                            .buttonStyle(.pressableCard)
                        }
                    }
                }
            }
        }
    }
}
