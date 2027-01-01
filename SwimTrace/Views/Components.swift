import SwiftUI
import UIKit

// MARK: - 键盘

extension View {
    /// 数字键盘没有回车键，在键盘上方加一个“完成”收起键盘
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

// MARK: - 训练行

struct WorkoutRow: View {
    let workout: SwimWorkout
    /// 所在区块的标题已给出日期时传 false，避免行内重复
    var showsDate = true

    private var title: String {
        let kind = workout.isOpenWater ? "公开水域" : workout.strokeSummary
        return showsDate ? "\(kind) · \(SwimFormat.monthDay(workout.date))" : kind
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline)
                    .lineLimit(1)
                MetricValue(
                    value: SwimFormat.meters(workout.distanceMeters),
                    unit: "米",
                    font: .system(size: 27, weight: .regular),
                    unitFont: .system(size: 16, weight: .regular),
                    unitColor: Theme.metricDistance
                )
                .foregroundStyle(Theme.metricDistance)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                if let pace = PaceCalculator.avgPacePer100(workout.snapshot) {
                    Text("\(SwimFormat.pace(pace))/100米")
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.metricPace)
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
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .cardSurface(cornerRadius: 16)
    }
}

// MARK: - 指标数值

/// 数值 + 单位：大号等宽数字配小号灰色单位（对齐健身 App 的指标写法）
struct MetricValue: View {
    var value: String
    var unit: String? = nil
    var font: Font = .title3.weight(.heavy)
    var unitFont: Font = .subheadline.weight(.semibold)
    /// 单位默认次要灰；传值则与数值同色（健身 App 的彩色指标连单位一起着色）
    var unitColor: Color? = nil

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
                    .foregroundStyle(unitColor ?? Color.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - 指标网格

/// 指标网格里的一项
struct StatMetric: Identifiable {
    var title: String
    var value: String
    var unit: String? = nil
    /// 数值着色（用时黄 / 距离蓝 / 配速青 / 心率橙红 / 千卡粉 / 泳池紫 / 划水绿）；nil 用主色白
    var color: Color? = nil

    var id: String { title }
}

/// 指标网格：按列排布，行间细线分隔；数值沿用健身 App 训练详情的大号常规体彩色指标
struct StatGrid: View {
    var columns: Int = 2
    var metrics: [StatMetric]
    /// 不垫卡片底，直接铺在页面黑底上（训练详情的指标表就这么排）
    var flat: Bool = false
    /// 卡片底部的一行说明（如较上周对比），跟着卡走
    var footer: String? = nil

    /// 每行都补齐到 columns 格，末尾不足时留空位，保证列宽一致
    private var rows: [[StatMetric?]] {
        stride(from: 0, to: metrics.count, by: columns).map { start in
            (0..<columns).map { offset in
                start + offset < metrics.count ? metrics[start + offset] : nil
            }
        }
    }

    /// 黑底上的分隔线要比卡片底上的更亮才看得见
    private var lineColor: Color { flat ? Color.white.opacity(0.16) : Theme.hairline }

    var body: some View {
        if flat {
            grid
        } else {
            // 单元格纵向 12 + 首末行补 4 = 上下 16，与 cardStyle 的 16 内边距对齐
            grid
                .padding(.vertical, 4)
                .cardSurface()
        }
    }

    private var grid: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                if rowIndex > 0 {
                    Rectangle()
                        .fill(lineColor)
                        .frame(height: 0.5)
                        // 分隔线两端内缩：flat 跟数值一样内缩 20（健身 App 的指标表如此），卡片底内缩 16 与纪录卡片一致
                        .padding(.horizontal, flat ? 20 : 16)
                }
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, metric in
                        Group {
                            if let metric {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(metric.title)
                                        .font(.subheadline)
                                        .foregroundStyle(.primary)
                                    MetricValue(
                                        value: metric.value,
                                        unit: metric.unit,
                                        font: .system(size: 30, weight: .regular),
                                        unitFont: .system(size: 18, weight: .regular),
                                        unitColor: metric.color
                                    )
                                    .foregroundStyle(metric.color ?? Color.primary)
                                }
                            } else {
                                Color.clear
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // flat 时铺满全宽，内缩取 20 与健身 App 的指标表对齐
                        .padding(.horizontal, flat ? 20 : 16)
                        .padding(.vertical, flat ? 8 : 12)
                    }
                }
            }
            if let footer {
                Rectangle()
                    .fill(lineColor)
                    .frame(height: 0.5)
                    .padding(.horizontal, flat ? 20 : 16)
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, flat ? 20 : 16)
                    .padding(.top, 10)
                    .padding(.bottom, flat ? 8 : 12)
            }
        }
    }
}

// MARK: - 胶囊分段开关

/// 胶囊分段开关：滑块是半透明白色小胶囊，静音不抢图表颜色
struct PillSwitch<Option: Hashable>: View {
    let options: [Option]
    let label: (Option) -> String
    @Binding var selection: Option

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                Button {
                    selection = option
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Text(label(option))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(option == selection ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background {
                            if option == selection {
                                Capsule().fill(Color.white.opacity(0.14))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.pressablePill)
                .accessibilityLabel(label(option))
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.white.opacity(0.06), in: Capsule())
        .animation(.snappy(duration: 0.2), value: selection)
    }
}

// MARK: - 周期下拉

/// 卡片左上角的周期下拉：显示当前周期，点开在 本周 / 本月 / 今年 间切换；没有数据的周期置灰不可选
struct PeriodMenu: View {
    @Binding var selection: GoalPeriod
    /// 可选的周期，其余置灰
    let available: Set<GoalPeriod>
    /// 分享长图用：ImageRenderer 画不了 Menu（会画成禁止符号），只画静态标签
    var isStatic: Bool = false

    var body: some View {
        if isStatic {
            label
                .accessibilityHidden(true)
        } else {
            Menu {
                ForEach(GoalPeriod.allCases) { period in
                    Button {
                        selection = period
                    } label: {
                        if period == selection {
                            Label(period.title, systemImage: "checkmark")
                        } else {
                            Text(period.title)
                        }
                    }
                    .disabled(!available.contains(period))
                }
            } label: {
                label
            }
            .accessibilityLabel("切换周期，当前\(selection.title)")
        }
    }

    private var label: some View {
        HStack(spacing: 3) {
            Text(selection.title)
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .bold))
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.85))
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

// MARK: - 图例虚线

/// 图例用的短虚线，线型和图里的平均虚线一致
struct DashedSwatch: View {
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 0.5))
            path.addLine(to: CGPoint(x: 14, y: 0.5))
        }
        .stroke(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        .frame(width: 14, height: 1)
    }
}

// MARK: - 流式布局

/// 横向流式布局：一行放不下就换行（胶囊标签组用）
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(maxWidth: proposal.width ?? .infinity, subviews: subviews)
        let contentWidth = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? contentWidth, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(maxWidth: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func rows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var result: [Row] = []
        var current = Row()
        for (index, subview) in subviews.enumerated() {
            let size = subview.sizeThatFits(.unspecified)
            if !current.indices.isEmpty, current.width + spacing + size.width > maxWidth {
                result.append(current)
                current = Row()
            }
            current.width += current.indices.isEmpty ? size.width : spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { result.append(current) }
        return result
    }
}
