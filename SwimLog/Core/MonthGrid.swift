import Foundation

struct CalendarDay: Identifiable, Hashable {
    var id: Int
    /// nil 表示前置空白格
    var date: Date?
    var dayNumber: Int
    var distanceMeters: Int
    var workoutCount: Int
}

/// 月历网格生成与按天聚合。
enum MonthGrid {
    private static let baseSymbols = ["日", "一", "二", "三", "四", "五", "六"]

    /// 星期表头，按 calendar.firstWeekday 旋转
    static func weekdaySymbols(calendar: Calendar) -> [String] {
        let first = max(0, calendar.firstWeekday - 1)
        return Array(baseSymbols[first...]) + Array(baseSymbols[..<first])
    }

    static func days(forMonthContaining anchor: Date, workouts: [WorkoutSnapshot], calendar: Calendar) -> [CalendarDay] {
        let monthInterval = calendar.dateInterval(of: .month, for: anchor)
            ?? DateInterval(start: anchor, duration: 0)
        let firstDay = monthInterval.start
        let dayCount = calendar.range(of: .day, in: .month, for: anchor)?.count ?? 30

        let weekdayOfFirst = calendar.component(.weekday, from: firstDay) // 1...7
        let leadingBlanks = (weekdayOfFirst - calendar.firstWeekday + 7) % 7

        var aggregate: [Date: (distance: Int, count: Int)] = [:]
        for w in workouts {
            let day = calendar.startOfDay(for: w.date)
            var current = aggregate[day] ?? (0, 0)
            current.distance += w.distanceMeters
            current.count += 1
            aggregate[day] = current
        }

        var days: [CalendarDay] = []
        var id = 0
        for _ in 0..<leadingBlanks {
            days.append(CalendarDay(id: id, date: nil, dayNumber: 0, distanceMeters: 0, workoutCount: 0))
            id += 1
        }
        for offset in 0..<dayCount {
            let date = calendar.date(byAdding: .day, value: offset, to: firstDay) ?? firstDay
            let dayStart = calendar.startOfDay(for: date)
            let value = aggregate[dayStart] ?? (0, 0)
            days.append(CalendarDay(id: id, date: date, dayNumber: offset + 1, distanceMeters: value.distance, workoutCount: value.count))
            id += 1
        }
        return days
    }

    /// 把 days 补齐为整周行（尾行补空白格），供迷你月历使用。
    /// fixedWeeks 非空时补齐到固定行数（迷你月历统一 6 行，行高才对齐）
    static func weekRows(from days: [CalendarDay], fixedWeeks: Int? = nil) -> [[CalendarDay]] {
        var total = days.count
        if let fixedWeeks {
            total = max(total, fixedWeeks * 7)
        }
        let paddedCount = (total + 6) / 7 * 7
        var padded = days
        for offset in 0..<(paddedCount - days.count) {
            padded.append(CalendarDay(id: -(offset + 1), date: nil, dayNumber: 0, distanceMeters: 0, workoutCount: 0))
        }
        return stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<($0 + 7)]) }
    }
}
