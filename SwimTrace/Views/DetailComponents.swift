import SwiftUI

/// 训练详情与分享海报共用的行块：同一份样式与取数，两处渲染不会漂移

/// 多泳姿胶囊行：每个泳姿一枚按泳姿着色的胶囊（带该泳姿米数），放不下自动换行
struct StrokeTagRow: View {
    let strokes: [SwimStroke]
    let meters: [SwimStroke: Int]

    var body: some View {
        FlowLayout(spacing: 6, lineSpacing: 6) {
            ForEach(strokes) { stroke in
                let color = Theme.strokeColor(stroke)
                HStack(spacing: 4) {
                    Text(stroke.displayName)
                    if let value = meters[stroke] {
                        Text("\(SwimFormat.meters(value)) 米")
                            .fontWeight(.medium)
                            .monospacedDigit()
                            .opacity(0.75)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(color.opacity(0.14), in: Capsule())
                .overlay(Capsule().strokeBorder(color.opacity(0.22), lineWidth: 0.5))
            }
        }
    }
}

/// 刷新个人最速横幅：奖杯标题 + 项数 + 距离胶囊（放不下自动换行）
struct PersonalBestBanner: View {
    let bests: [PersonalBest]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "trophy.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.accent)
                Text("刷新个人最速")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Text("\(bests.count) 项")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(bests) { best in
                    Text("\(SwimFormat.meters(best.distanceMeters)) 米")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Theme.accent.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.22), lineWidth: 0.5))
                }
            }
        }
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.accent.opacity(0.16), Theme.accent.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Theme.accent.opacity(0.22), lineWidth: 0.5)
                )
        }
    }
}

/// 未刷新但本距离有个人最速：差了多少
struct GapToBestPill: View {
    let distance: Int
    let gap: Double

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "stopwatch")
                .font(.caption2.weight(.semibold))
            Text("距 \(distance) 米个人最速 +\(SwimFormat.raceTime(gap))")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.06), in: Capsule())
    }
}

/// 分段明细表的一行：序号 / 累计距离 / 配速 / 与均值的差值（最快一段加粗），左右边距由调用方给
struct SplitTableRow: View {
    let index: Int
    /// 累计距离
    let distance: Int
    let split: SwimSplit
    let granularity: Int
    /// 每 granularity 米的平均用时；nil 时不显示差值列（只一段时）
    let averageSeconds: Double?
    let isFastest: Bool

    var body: some View {
        let pace = split.normalizedSeconds(per: granularity)
        let delta = averageSeconds.map { pace - $0 }
        HStack(spacing: 0) {
            Text("\(index + 1)")
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            Text("\(SwimFormat.meters(distance)) 米")
                .foregroundStyle(Theme.metricDistance)
                .frame(width: 104, alignment: .leading)
            Text(SwimFormat.pace(pace))
                .fontWeight(isFastest ? .semibold : .regular)
                .foregroundStyle(Theme.metricPace)
                .frame(width: 104, alignment: .leading)
            Spacer(minLength: 0)
            if let delta {
                Text(SwimFormat.splitDelta(delta))
                    .font(.footnote)
                    .foregroundStyle(delta < -0.05 ? Theme.exerciseGreen : .secondary)
            }
        }
        .font(.subheadline)
        .monospacedDigit()
    }
}

/// 自动组合的一行：序号 / 距离 / 用时 / 配速 / 休息 + 按粒度合并后的分段 chips
struct SwimSetRow: View {
    let set: SwimSet
    let granularity: Int

    var body: some View {
        let pace = set.normalizedSeconds(per: granularity)
        let blocks = SplitGranularity.aggregated(set.splits, to: granularity) ?? set.splits
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                Text("\(set.index)")
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .leading)
                Text("\(SwimFormat.meters(set.distanceMeters)) 米")
                    .foregroundStyle(Theme.metricDistance)
                    .frame(width: 84, alignment: .leading)
                Text(SwimFormat.durationLong(set.seconds))
                    .foregroundStyle(Theme.metricTime)
                    .frame(width: 70, alignment: .leading)
                Text(SwimFormat.pace(pace))
                    .foregroundStyle(Theme.metricPace)
                    .frame(width: 84, alignment: .leading)
                Spacer(minLength: 0)
                if let rest = set.restAfterSeconds {
                    Text("休息 \(SwimFormat.pace(rest))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
            .monospacedDigit()
            if blocks.count > 1 {
                FlowLayout(spacing: 5, lineSpacing: 5) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        Text(SwimFormat.pace(block.normalizedSeconds(per: granularity)))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.tertiaryFill, in: Capsule())
                    }
                }
                .padding(.leading, 30)
            }
        }
    }
}
