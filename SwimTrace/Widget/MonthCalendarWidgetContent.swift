import SwiftUI

/// 中卡「月度概览」：整宽当月日历 + 本月累计里程与用时
struct MonthCalendarWidgetContent: View {
    let model: WidgetRenderModel

    /// 未来日期用比 Theme.tertiaryLabel 亮一档：小组件字号小，0.3 透明度只有 2.2:1
    private static let futureDay = Color.white.opacity(0.46)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            weekdayRow
                .padding(.top, 3)
            monthGrid
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(calendarAccessibilityText)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(SwimFormat.yearMonth(model.now))
                .font(.system(size: 15, weight: .bold))
                .lineLimit(1)
            Spacer(minLength: 0)
            totalsLine
        }
    }

    /// 拼成一个 Text：HStack 里的独立 Text 各自 minimumScaleFactor 不生效，会在窄处直接截断
    private var totalsLine: some View {
        (Text("本月 ")
            .foregroundStyle(.secondary)
            + Text("\(SwimFormat.meters(model.monthProgress.currentMeters))米")
            .foregroundStyle(Theme.metricDistance)
            + Text(" · ")
            .foregroundStyle(.secondary)
            + Text(SwimFormat.durationLong(model.monthDurationSeconds))
            .foregroundStyle(Theme.metricTime))
            .font(.system(size: 12, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(MonthGrid.weekdaySymbols(calendar: model.calendar).enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var monthGrid: some View {
        let days = model.monthDays
        let rows = MonthGrid.weekRows(from: days)
        let maxDistance = max(1, days.map(\.distanceMeters).max() ?? 1)
        let today = model.calendar.startOfDay(for: model.now)
        // 6 行的月份行高只剩约 15pt，字号和圆点得收一档才放得下
        let compact = rows.count >= 6
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    ForEach(row) { day in
                        dayCell(day, maxDistance: maxDistance, today: today, compact: compact)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }

    private func dayCell(_ day: CalendarDay, maxDistance: Int, today: Date, compact: Bool) -> some View {
        let isToday = day.date.map { model.calendar.startOfDay(for: $0) == today } ?? false
        let isFuture = day.date.map { model.calendar.startOfDay(for: $0) > today } ?? false
        let ratio = day.distanceMeters > 0 ? sqrt(Double(day.distanceMeters) / Double(maxDistance)) : 0
        return VStack(spacing: compact ? 0 : 1) {
            Text(day.dayNumber > 0 ? "\(day.dayNumber)" : " ")
                .font(.system(size: compact ? 10.5 : 11.5, weight: isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(isToday ? Theme.accent : (isFuture ? Self.futureDay : .primary))
            Circle()
                // 最淡的训练点也要过图形 3:1：0.3 起只有约 2:1
                .fill(Theme.accent.opacity(0.45 + 0.55 * ratio))
                .frame(width: compact ? 2.5 : 3.5, height: compact ? 2.5 : 3.5)
                .opacity(day.distanceMeters > 0 ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity)
    }

    private var calendarAccessibilityText: String {
        let month = SwimFormat.yearMonth(model.now)
        let activeDays = model.monthDays.filter { $0.distanceMeters > 0 }.count
        return "\(month)日历，训练 \(activeDays) 天，本月累计 \(SwimFormat.meters(model.monthProgress.currentMeters)) 米，用时 \(SwimFormat.durationLong(model.monthDurationSeconds))"
    }
}
