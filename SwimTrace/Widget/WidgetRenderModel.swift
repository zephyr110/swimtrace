import Foundation

/// 中卡横渡条的状态：今年里程已达成的最宽海峡；不足最小海峡时给第一个海峡的进度
struct WidgetStraitState: Equatable {
    let strait: Strait
    /// nil = 今年里程还没到最小海峡宽度
    let crossing: StraitCrossing?
    let meters: Int

    var remainingMeters: Int? {
        guard crossing == nil else { return nil }
        return max(0, strait.widthMeters - meters)
    }

    var fraction: Double {
        guard strait.widthMeters > 0 else { return 0 }
        return min(1, Double(meters) / Double(strait.widthMeters))
    }
}

/// 小组件单个时间点的全部展示数据：周期进度与今日汇总都按传入的 now 现算
struct WidgetRenderModel {
    let snapshot: WidgetSnapshot
    let now: Date
    let calendar: Calendar

    let weekProgress: GoalProgress
    let monthProgress: GoalProgress
    let yearProgress: GoalProgress

    private let rebuilt: [WorkoutSnapshot]
    private let totalsByDay: [String: WidgetDayTotal]

    init(snapshot: WidgetSnapshot, now: Date = Date(), calendar: Calendar = GoalCalculator.makeCalendar()) {
        self.snapshot = snapshot
        self.now = now
        self.calendar = calendar
        let rebuilt = snapshot.rebuiltWorkouts(calendar: calendar)
        self.rebuilt = rebuilt
        weekProgress = GoalCalculator.progress(for: .week, goalMeters: snapshot.goals.weeklyMeters, workouts: rebuilt, now: now, calendar: calendar)
        monthProgress = GoalCalculator.progress(for: .month, goalMeters: snapshot.goals.monthlyMeters, workouts: rebuilt, now: now, calendar: calendar)
        yearProgress = GoalCalculator.progress(for: .year, goalMeters: snapshot.goals.yearlyMeters, workouts: rebuilt, now: now, calendar: calendar)
        totalsByDay = Dictionary(snapshot.days.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func progress(for period: GoalPeriod) -> GoalProgress {
        switch period {
        case .week: weekProgress
        case .month: monthProgress
        case .year: yearProgress
        }
    }

    func daysRemaining(in progress: GoalProgress) -> Int {
        GoalCalculator.daysRemaining(in: progress.interval, now: now, calendar: calendar)
    }

    /// 今日汇总；今天没训练为 nil
    var today: WidgetDayTotal? {
        totalsByDay[WidgetDayTotal.key(for: now, calendar: calendar)]
    }

    /// 今日百米配速（秒）：总用时 ÷ 总距离，与 WorkoutStats.Summary.avgPacePer100 同口径
    var todayPacePer100: Double? {
        guard let total = today, total.distanceMeters > 0, total.durationSeconds > 0 else { return nil }
        return total.durationSeconds / Double(total.distanceMeters) * 100
    }

    /// 本月累计训练时长（秒）
    var monthDurationSeconds: Double {
        let interval = monthProgress.interval
        return snapshot.days.reduce(0) { sum, total in
            guard let date = total.date(calendar: calendar), date >= interval.start, date < interval.end else { return sum }
            return sum + total.durationSeconds
        }
    }

    /// 当月日历格：里程与次数从快照回补（还原快照是每天一条，次数会被数成 1）
    var monthDays: [CalendarDay] {
        MonthGrid.days(forMonthContaining: now, workouts: rebuilt, calendar: calendar).map { day in
            guard let date = day.date, let total = totalsByDay[WidgetDayTotal.key(for: date, calendar: calendar)] else { return day }
            var patched = day
            patched.distanceMeters = total.distanceMeters
            patched.workoutCount = total.count
            return patched
        }
    }

    /// 今年里程的横渡状态（不足最小海峡时取第一个海峡的进度）
    var straitState: WidgetStraitState? {
        let meters = yearProgress.currentMeters
        if let crossing = StraitCatalog.crossing(for: meters) {
            return WidgetStraitState(strait: crossing.strait, crossing: crossing, meters: meters)
        }
        guard let first = StraitCatalog.all.first else { return nil }
        return WidgetStraitState(strait: first, crossing: nil, meters: meters)
    }
}
