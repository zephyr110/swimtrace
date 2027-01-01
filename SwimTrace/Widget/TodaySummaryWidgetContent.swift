import SwiftUI

/// 小卡 1「今日总结」：三段半环（百米配速 / 划水次数 / 平均心率）围着今日距离与用时
struct TodaySummaryWidgetContent: View {
    let model: WidgetRenderModel

    private static let ringWidth: CGFloat = 134
    private static let lineWidth: CGFloat = 11

    var body: some View {
        let today = model.today
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                segments(hasData: today != nil)
                center(today)
                    .padding(.top, 28)
            }
            .frame(height: 84)
            Spacer(minLength: 0)
            metricsRow(today)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(today))
    }

    private func segments(hasData: Bool) -> some View {
        let colors: [Color] = [Theme.metricPace, Theme.exerciseGreen, Theme.metricHeartRate]
        let ranges = WidgetSemiRing.segments(
            midDiameter: Self.ringWidth - Self.lineWidth,
            lineWidth: Self.lineWidth,
            gap: 4
        )
        return ZStack {
            ForEach(Array(ranges.enumerated()), id: \.offset) { index, range in
                let color = colors[index]
                Circle()
                    .trim(from: range.lowerBound, to: range.upperBound)
                    .stroke(strokeStyle(color: color, range: range, hasData: hasData), style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round))
            }
        }
        .padding(Self.lineWidth / 2)
        .frame(width: Self.ringWidth, height: Self.ringWidth)
        .frame(height: Self.ringWidth / 2, alignment: .top)
    }

    /// 每段弧自己从暗到亮渐变（角度范围与 trim 区间一致）
    private func strokeStyle(color: Color, range: ClosedRange<CGFloat>, hasData: Bool) -> AnyShapeStyle {
        guard hasData else { return AnyShapeStyle(color.opacity(0.2)) }
        return AnyShapeStyle(
            AngularGradient(
                colors: [color.opacity(0.62), color],
                center: .center,
                startAngle: .radians(Double(range.lowerBound) * 2 * .pi),
                endAngle: .radians(Double(range.upperBound) * 2 * .pi)
            )
        )
    }

    private func center(_ today: WidgetDayTotal?) -> some View {
        let dim: Double = today == nil ? 0.45 : 1
        return VStack(spacing: 0) {
            // 环心只放数字，不带单位
            Text(SwimFormat.meters(today?.distanceMeters ?? 0))
                .font(.metric(30))
                .foregroundStyle(Theme.metricDistance.opacity(dim))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(SwimFormat.durationLong(today?.durationSeconds ?? 0))
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(Theme.metricTime.opacity(dim))
        }
    }

    private func metricsRow(_ today: WidgetDayTotal?) -> some View {
        HStack(spacing: 0) {
            metricColumn(value: model.todayPacePer100.map(SwimFormat.pace) ?? "—", label: "百米配速", color: Theme.metricPace)
            metricColumn(value: today?.strokeCount.map(SwimFormat.meters) ?? "—", label: "划水次数", color: Theme.exerciseGreen)
            metricColumn(value: today?.averageHeartRate.map { "\($0)" } ?? "—", label: "平均心率", color: Theme.metricHeartRate)
        }
    }

    private func metricColumn(value: String, label: String, color: Color) -> some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.metric(15))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private func accessibilityText(_ today: WidgetDayTotal?) -> String {
        guard let today else { return "今日总结，今天还没有训练" }
        let pace = model.todayPacePer100.map { "百米配速 \(SwimFormat.pace($0))" } ?? "无配速"
        let strokes = today.strokeCount.map { "划水次数 \(SwimFormat.meters($0))" } ?? "无划水次数"
        let hr = today.averageHeartRate.map { "平均心率 \($0)" } ?? "无平均心率"
        return "今日总结，\(SwimFormat.meters(today.distanceMeters)) 米，用时 \(SwimFormat.durationLong(today.durationSeconds))，\(pace)，\(strokes)，\(hr)"
    }
}
