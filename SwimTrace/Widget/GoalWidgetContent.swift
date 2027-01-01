import SwiftUI

/// 小卡 2/3「月目标 / 年目标」：开口进度环绕环心完成度与剩余天数，开口处放当前/目标里程
struct GoalWidgetContent: View {
    let model: WidgetRenderModel
    let period: GoalPeriod

    private static let ringWidth: CGFloat = 134
    private static let lineWidth: CGFloat = 12

    static func color(for period: GoalPeriod) -> Color {
        switch period {
        case .week: Theme.weekColor
        case .month: Theme.monthColor
        case .year: Theme.yearColor
        }
    }

    private var title: String {
        switch period {
        case .week: "本周目标"
        case .month: "本月目标"
        case .year: "今年目标"
        }
    }

    var body: some View {
        let progress = model.progress(for: period)
        let color = Self.color(for: period)
        ZStack {
            WidgetOpenArcRing(
                fraction: progress.isSet ? progress.fraction : 0,
                color: color,
                width: Self.ringWidth,
                lineWidth: Self.lineWidth
            )
            VStack(spacing: 0) {
                center(progress, color: color)
                    .padding(.top, 26)
                Spacer(minLength: 4)
                titleRow(color)
                valueRow(progress, color: color)
                    .padding(.top, 3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(progress))
    }

    @ViewBuilder
    private func center(_ progress: GoalProgress, color: Color) -> some View {
        if progress.isSet {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(percent(progress))")
                        .font(.metric(33))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("%")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                statusText(progress, color: color)
                    .padding(.top, 1)
            }
        } else {
            Text("未设目标")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func statusText(_ progress: GoalProgress, color: Color) -> some View {
        if progress.remainingMeters > 0 {
            Text("剩 \(model.daysRemaining(in: progress)) 天")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        } else {
            Text("已达成")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
        }
    }

    private func titleRow(_ color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(color)
        }
    }

    private func valueRow(_ progress: GoalProgress, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(SwimFormat.meters(progress.currentMeters))
                .font(.metric(19))
                .foregroundStyle(color)
            if progress.isSet {
                Text("/ \(SwimFormat.meters(progress.goalMeters)) 米")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            } else {
                Text("米")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func percent(_ progress: GoalProgress) -> Int {
        min(999, Int((progress.ratio * 100).rounded()))
    }

    private func accessibilityText(_ progress: GoalProgress) -> String {
        if progress.isSet {
            let status = progress.remainingMeters > 0 ? "还剩 \(model.daysRemaining(in: progress)) 天" : "已达成"
            return "\(title)，已完成 \(percent(progress))%，\(SwimFormat.meters(progress.currentMeters)) 米，目标 \(SwimFormat.meters(progress.goalMeters)) 米，\(status)"
        }
        return "\(title)，未设目标，目前 \(SwimFormat.meters(progress.currentMeters)) 米"
    }
}
