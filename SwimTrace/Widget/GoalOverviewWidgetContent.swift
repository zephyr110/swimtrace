import SwiftUI

/// 中卡「目标总览」：周 / 月 / 年三列开口环，环心完成度与剩余天数，环下当前 / 目标里程
struct GoalOverviewWidgetContent: View {
    let model: WidgetRenderModel

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            WidgetGoalColumn(model: model, period: .week)
            WidgetGoalColumn(model: model, period: .month)
            WidgetGoalColumn(model: model, period: .year)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 一列目标环：开口环 + 百分比与剩余天数 + 周期名 + 当前 / 目标里程
private struct WidgetGoalColumn: View {
    let model: WidgetRenderModel
    let period: GoalPeriod

    private static let ringWidth: CGFloat = 76
    private static let lineWidth: CGFloat = 8.5

    var body: some View {
        let progress = model.progress(for: period)
        let color = GoalWidgetContent.color(for: period)
        VStack(spacing: 0) {
            ZStack {
                WidgetOpenArcRing(
                    fraction: progress.isSet ? progress.fraction : 0,
                    color: color,
                    width: Self.ringWidth,
                    lineWidth: Self.lineWidth
                )
                centerText(progress, color: color)
                    // 文字略偏上：环的开口在下
                    .offset(y: -6)
            }
            .frame(width: Self.ringWidth, height: Self.ringWidth)
            HStack(spacing: 3) {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
                Text(period.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(color)
            }
            .padding(.top, 2)
            valueLine(progress, color: color)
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
                        .font(.metric(20))
                        .foregroundStyle(.white)
                    Text("%")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                if progress.remainingMeters > 0 {
                    Text("剩 \(model.daysRemaining(in: progress)) 天")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    Text("已达成")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(color)
                }
            }
        } else {
            Text("未设目标")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    /// 当前米数与目标分两行：一列宽约 100pt，三个数挤一行会顶到一起
    private func valueLine(_ progress: GoalProgress, color: Color) -> some View {
        VStack(spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 1.5) {
                Text(SwimFormat.meters(progress.currentMeters))
                    .font(.metric(15))
                    .foregroundStyle(color)
                Text("米")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            if progress.isSet {
                Text("目标 \(SwimFormat.meters(progress.goalMeters)) 米")
                    .font(.system(size: 9.5, weight: .semibold))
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
