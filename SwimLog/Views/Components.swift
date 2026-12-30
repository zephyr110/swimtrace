import SwiftUI
import UIKit

// MARK: - 键盘

extension View {
    /// 数字键盘没有回车键，在键盘上方加一个「完成」收起键盘
    func keyboardDoneToolbar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
                    )
                }
            }
        }
    }
}

// MARK: - 活动圆环

struct ActivityRing: View {
    var color: Color
    var progress: Double
    var lineWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.22), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(shown, 0), 1)))
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.72), color],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .onAppear {
            if reduceMotion {
                shown = progress
            } else {
                withAnimation(.easeOut(duration: 0.9)) { shown = progress }
            }
        }
        .onChange(of: progress) { _, newValue in
            if reduceMotion {
                shown = newValue
            } else {
                withAnimation(.easeOut(duration: 0.6)) { shown = newValue }
            }
        }
    }
}

struct GoalRingsView: View {
    var week: GoalProgress
    var month: GoalProgress
    var year: GoalProgress
    var size: CGFloat = 150

    var body: some View {
        ZStack {
            ActivityRing(color: Theme.weekColor, progress: week.fraction, lineWidth: size * 0.115)
                .padding(size * 0.155)
            ActivityRing(color: Theme.monthColor, progress: month.fraction, lineWidth: size * 0.115)
                .padding(size * 0.08)
            ActivityRing(color: Theme.yearColor, progress: year.fraction, lineWidth: size * 0.115)
        }
        .frame(width: size, height: size)
        // 环上的数值由旁边的图例行朗读，避免读屏重复播报
        .accessibilityHidden(true)
    }
}

/// 目标卡下的一列：当前里程 / 目标与百分比 / 还差（或已达成）
struct GoalLegendColumn: View {
    var progress: GoalProgress
    var color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(progress.period.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(color)
                if progress.isSet && progress.remainingMeters > 0 {
                    Text("剩 \(GoalCalculator.daysRemaining(in: progress.interval)) 天")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            if progress.isSet {
                Text(SwimFormat.meters(progress.currentMeters))
                    .font(.title3.weight(.heavy))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("/ \(SwimFormat.meters(progress.goalMeters)) 米 · \(Int((progress.ratio * 100).rounded()))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if progress.remainingMeters > 0 {
                    Text("还差 \(SwimFormat.meters(progress.remainingMeters)) 米")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text("已达成")
                        .font(.caption2)
                        .foregroundStyle(color)
                }
            } else {
                Text("未设目标")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 训练行

struct WorkoutRow: View {
    let workout: SwimWorkout
    /// 所在区块的标题已给出日期时传 false，避免行内重复
    var showsDate = true

    private var subtitle: String {
        let kind = workout.isOpenWater ? "公开水域" : workout.stroke.displayName
        return showsDate ? "\(kind) · \(SwimFormat.monthDay(workout.date))" : kind
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.strokeColor(workout.stroke).opacity(0.22))
                    .frame(width: 42, height: 42)
                Image(systemName: workout.isOpenWater ? "figure.open.water.swim" : "figure.pool.swim")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.strokeColor(workout.stroke))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(SwimFormat.meters(workout.distanceMeters)) 米")
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let pace = PaceCalculator.avgPacePer100(workout.snapshot) {
                    Text("\(SwimFormat.pace(pace))/100米")
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                }
                Text(SwimFormat.duration(workout.durationSeconds))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

// MARK: - 指标数值

/// 数值 + 单位：大号等宽数字配小号灰色单位（对齐健身 App 的指标写法）
struct MetricValue: View {
    var value: String
    var unit: String? = nil
    var font: Font = .title3.weight(.heavy)
    var unitFont: Font = .subheadline.weight(.semibold)

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value)
                .font(font)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let unit {
                Text(unit)
                    .font(unitFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - 指标小卡

/// 详情 / 概览用的小指标卡
struct StatTile: View {
    var title: String
    var value: String
    var unit: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            MetricValue(value: value, unit: unit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle(cornerRadius: 18)
    }
}
