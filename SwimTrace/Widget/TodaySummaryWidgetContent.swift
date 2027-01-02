import SwiftUI

/// 小卡 1「今日总结」：三段粗弧（上划水、右心率、左配速）围着今日距离与用时，底部三列同色指标
struct TodaySummaryWidgetContent: View {
    let model: WidgetRenderModel

    private static let ringWidth: CGFloat = 134
    private static let lineWidth: CGFloat = 12

    var body: some View {
        let today = model.today
        ZStack {
            WidgetTriArcRing(
                colors: [Theme.exerciseGreen, Theme.metricHeartRate, Theme.metricPace],
                width: Self.ringWidth,
                lineWidth: Self.lineWidth,
                dimmed: today == nil
            )
            VStack(spacing: 0) {
                center(today)
                    .padding(.top, 22)
                Spacer(minLength: 4)
                metricsRow(today)
                    .padding(.bottom, 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(today))
    }

    private func center(_ today: WidgetDayTotal?) -> some View {
        let dim: Double = today == nil ? 0.45 : 1
        return VStack(spacing: 0) {
            Text(SwimFormat.meters(today?.distanceMeters ?? 0))
                .font(.metric(21))
                .foregroundStyle(.white.opacity(dim))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("距离 (米)")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.top, 3)
            Text(SwimFormat.durationLong(today?.durationSeconds ?? 0))
                .font(.metric(21))
                .foregroundStyle(.white.opacity(dim))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, 7)
        }
        // 环内最宽处只有内径，长数字收在弧内
        .frame(width: Self.ringWidth * 0.68)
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
                .font(.metric(16))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(color)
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
