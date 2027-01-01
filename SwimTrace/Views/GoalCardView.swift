import SwiftUI

/// 摘要页目标卡：本周 / 本月 / 今年三只环形进度并排，环心是达成率与时间
struct GoalCardView: View {
    var week: GoalProgress
    var month: GoalProgress
    var year: GoalProgress
    /// 分享长图离屏渲染时关掉入场动画（ImageRenderer 不触发 onAppear，环会停在 0）
    var animated: Bool = true
    var onSetGoal: () -> Void

    private var hasAnyGoal: Bool { week.isSet || month.isSet || year.isSet }

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 4) {
                GoalGaugeColumn(progress: week, color: Theme.weekColor, animated: animated)
                GoalGaugeColumn(progress: month, color: Theme.monthColor, animated: animated)
                GoalGaugeColumn(progress: year, color: Theme.yearColor, animated: animated)
            }
            if !hasAnyGoal {
                Button(action: onSetGoal) {
                    Text("设定里程目标")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.accent.opacity(0.16), in: Capsule())
                }
                .foregroundStyle(Theme.accent)
                .buttonStyle(.pressablePill)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .cardSurface()
    }
}

/// 目标卡的一列：环形进度（环心显示百分比与倒计时）+ 周期名 + 当前里程 + 目标
private struct GoalGaugeColumn: View {
    var progress: GoalProgress
    var color: Color
    var animated: Bool = true

    /// 达成率整数百分比；超过 999% 截断，避免撑出环心
    private var percent: Int { min(999, Int((progress.ratio * 100).rounded())) }

    private var daysRemaining: Int { GoalCalculator.daysRemaining(in: progress.interval) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                GoalGauge(fraction: progress.fraction, color: color, animated: animated)
                center
            }

            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(progress.period.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
            }
            .padding(.top, 12)

            if progress.isSet {
                MetricValue(
                    value: SwimFormat.meters(progress.currentMeters),
                    unit: "米",
                    font: .system(size: 21, weight: .heavy),
                    unitFont: .footnote.weight(.semibold)
                )
                .padding(.top, 3)

                Text("目标 \(SwimFormat.meters(progress.goalMeters)) 米")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var center: some View {
        if progress.isSet {
            VStack(spacing: 0) {
                (
                    Text("\(percent)")
                        .font(.metric(24))
                    + Text("%")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.secondary)
                )
                .lineLimit(1)
                if progress.remainingMeters > 0 {
                    Text("剩 \(daysRemaining) 天")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    Text("已达成")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(color)
                }
            }
        } else {
            Text("未设目标")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var accessibilityText: String {
        let title = progress.period.title
        guard progress.isSet else { return "\(title)，未设目标" }
        var parts = [
            "\(title)，已完成 \(percent)%",
            "\(SwimFormat.meters(progress.currentMeters)) 米",
            "目标 \(SwimFormat.meters(progress.goalMeters)) 米"
        ]
        if progress.remainingMeters > 0 {
            parts.append("剩 \(daysRemaining) 天")
        } else {
            parts.append("已达成")
        }
        return parts.joined(separator: "，")
    }
}

/// 单圈环形进度：淡色轨道 + 圆头弧线（沿用健身 App 活动圆环的画法，带入场动画）
private struct GoalGauge: View {
    var fraction: Double
    var color: Color
    var animated: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double

    private static let size: CGFloat = 88
    private static let lineWidth: CGFloat = 10

    init(fraction: Double, color: Color, animated: Bool = true) {
        self.fraction = fraction
        self.color = color
        self.animated = animated
        _shown = State(initialValue: animated ? 0 : fraction)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.18), lineWidth: Self.lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(shown, 0), 1)))
                .stroke(
                    AngularGradient(colors: [color.opacity(0.72), color], center: .center),
                    style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                // 达成的整环带微光，呼应横渡卡路线的发光
                .shadow(color: fraction >= 1 ? color.opacity(0.55) : .clear, radius: 5)
        }
        .frame(width: Self.size, height: Self.size)
        .onAppear {
            guard animated else { return }
            if reduceMotion {
                shown = fraction
            } else {
                withAnimation(.easeOut(duration: 0.9)) { shown = fraction }
            }
        }
        .onChange(of: fraction) { _, newValue in
            if reduceMotion {
                shown = newValue
            } else {
                withAnimation(.easeOut(duration: 0.6)) { shown = newValue }
            }
        }
    }
}
