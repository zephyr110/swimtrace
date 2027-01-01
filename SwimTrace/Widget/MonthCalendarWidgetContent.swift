import SwiftUI

/// 中卡「月度概览」：左栏月历 + 本月累计，右栏周/月/年三环目标
struct MonthCalendarWidgetContent: View {
    let model: WidgetRenderModel

    private let calendarWidth: CGFloat = 104

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            calendarColumn
                .frame(width: calendarWidth)
            ringsRow
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - 左栏：月历

    private var calendarColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(SwimFormat.yearMonth(model.now))
                .font(.system(size: 12, weight: .bold))
                .lineLimit(1)
            weekdayRow
                .padding(.top, 2)
            monthGrid
                .padding(.top, 1)
            Spacer(minLength: 1)
            totalsLine
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(calendarAccessibilityText)
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(MonthGrid.weekdaySymbols(calendar: model.calendar).enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.system(size: 8.5, weight: .semibold))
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
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    ForEach(row) { day in
                        dayCell(day, maxDistance: maxDistance, today: today)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: CalendarDay, maxDistance: Int, today: Date) -> some View {
        let isToday = day.date.map { model.calendar.startOfDay(for: $0) == today } ?? false
        let isFuture = day.date.map { model.calendar.startOfDay(for: $0) > today } ?? false
        let ratio = day.distanceMeters > 0 ? sqrt(Double(day.distanceMeters) / Double(maxDistance)) : 0
        return VStack(spacing: 0.5) {
            Text(day.dayNumber > 0 ? "\(day.dayNumber)" : " ")
                .font(.system(size: 9.5, weight: isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(isToday ? Theme.accent : (isFuture ? Theme.tertiaryLabel : .primary))
            Circle()
                .fill(Theme.accent.opacity(0.3 + 0.7 * ratio))
                .frame(width: 2.5, height: 2.5)
                .opacity(day.distanceMeters > 0 ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 13.5)
    }

    /// 拼成一个 Text：HStack 里的独立 Text 各自 minimumScaleFactor 不生效，会在 104 宽里直接截断
    private var totalsLine: some View {
        (Text("本月 ")
            .foregroundStyle(.secondary)
            + Text("\(SwimFormat.meters(model.monthProgress.currentMeters))米")
            .foregroundStyle(Theme.metricDistance)
            + Text(" · ")
            .foregroundStyle(.secondary)
            + Text(SwimFormat.durationLong(model.monthDurationSeconds))
            .foregroundStyle(Theme.metricTime))
            .font(.system(size: 9.5, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var calendarAccessibilityText: String {
        let month = SwimFormat.yearMonth(model.now)
        let activeDays = model.monthDays.filter { $0.distanceMeters > 0 }.count
        return "\(month)日历，训练 \(activeDays) 天，本月累计 \(SwimFormat.meters(model.monthProgress.currentMeters)) 米，用时 \(SwimFormat.durationLong(model.monthDurationSeconds))"
    }

    // MARK: - 右栏：三环目标

    private var ringsRow: some View {
        HStack(spacing: 2) {
            MiniGoalRingColumn(model: model, period: .week)
            MiniGoalRingColumn(model: model, period: .month)
            MiniGoalRingColumn(model: model, period: .year)
        }
    }
}

/// 迷你目标环：整圆进度 + 百分比 + 周期名 + 当前/目标
private struct MiniGoalRingColumn: View {
    let model: WidgetRenderModel
    let period: GoalPeriod

    private let ringSize: CGFloat = 54
    private let lineWidth: CGFloat = 7.5

    var body: some View {
        let progress = model.progress(for: period)
        let color = GoalWidgetContent.color(for: period)
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.18), lineWidth: lineWidth)
                if progress.isSet, progress.fraction > 0 {
                    Circle()
                        .trim(from: 0, to: progress.fraction)
                        .stroke(
                            AngularGradient(colors: [color.opacity(0.72), color], center: .center),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: progress.fraction >= 1 ? color.opacity(0.55) : .clear, radius: 5)
                }
                centerText(progress, color: color)
            }
            .frame(width: ringSize, height: ringSize)
            HStack(spacing: 3) {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
                Text(period.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(color)
            }
            .padding(.top, 4)
            valueLine(progress)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(progress))
    }

    @ViewBuilder
    private func centerText(_ progress: GoalProgress, color: Color) -> some View {
        if progress.isSet {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 0.5) {
                    Text("\(percent(progress))")
                        .font(.metric(15))
                        .foregroundStyle(.white)
                    Text("%")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                if progress.remainingMeters > 0 {
                    Text("剩 \(model.daysRemaining(in: progress)) 天")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text("已达成")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(color)
                }
            }
        } else {
            Text("未设目标")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    /// 当前米数与目标分两行：一行里塞「22,598/20,000」三列会顶到一起
    private func valueLine(_ progress: GoalProgress) -> some View {
        VStack(spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 1.5) {
                Text(SwimFormat.meters(progress.currentMeters))
                    .font(.metric(13))
                    .foregroundStyle(.white)
                Text("米")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            if progress.isSet {
                Text("目标 \(SwimFormat.meters(progress.goalMeters)) 米")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    private func percent(_ progress: GoalProgress) -> Int {
        min(999, Int((progress.ratio * 100).rounded()))
    }

    private func accessibilityText(_ progress: GoalProgress) -> String {
        let title = "\(period.title)目标"
        if progress.isSet {
            let status = progress.remainingMeters > 0 ? "还剩 \(model.daysRemaining(in: progress)) 天" : "已达成"
            return "\(title)，已完成 \(percent(progress))%，\(SwimFormat.meters(progress.currentMeters)) 米，目标 \(SwimFormat.meters(progress.goalMeters)) 米，\(status)"
        }
        return "\(title)，未设目标，目前 \(SwimFormat.meters(progress.currentMeters)) 米"
    }
}
