import SwiftUI
import UIKit

/// 摘要页耗能评级卡：周期动态千卡大号打头，按日均耗能评 4 级别 × 3 档（自绘圆圈数字 + 级别名），底部四级别档位条；
/// 轻触卡片展开 12 档自选面板（按周期记住手动值），再点收起
struct EnergyRatingCardView: View {
    /// 有千卡数据的周期，按周、月、年排序
    let ratings: [EnergyRating.Snapshot]
    @Binding var selection: GoalPeriod
    /// 分享长图用：固定收起态，周期改画静态标签
    var forShare: Bool = false

    /// 手动改过的评级（按周期）；初值直接读 UserDefaults，离屏渲染不靠 onAppear 也能拿到
    @State private var manual: [GoalPeriod: EnergyRating.Tier] = EnergyRatingManual.load()
    /// 轻触卡片展开档位面板
    @State private var isExpanded = false

    /// 选中周期不在 ratings 里时退回最后一个可用周期
    private var item: EnergyRating.Snapshot? {
        ratings.first { $0.period == selection } ?? ratings.last
    }

    var body: some View {
        if let item {
            card(item)
                .onChange(of: ratings.map(\.period)) { _, periods in
                    guard !periods.contains(selection) else { return }
                    selection = periods.last ?? selection
                }
        }
    }

    private func effectiveTier(for item: EnergyRating.Snapshot) -> EnergyRating.Tier {
        manual[item.period] ?? item.tier
    }

    private func card(_ item: EnergyRating.Snapshot) -> some View {
        let tier = effectiveTier(for: item)
        let expanded = isExpanded && !forShare
        let content = VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                PeriodMenu(selection: $selection, available: Set(ratings.map(\.period)), isStatic: forShare)
                Spacer(minLength: 4)
                Text("耗能评级")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(item.kcal))
                    .font(.metric(36))
                    .foregroundStyle(Theme.movePink)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("千卡")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.movePink)
            }
            .padding(.top, 2)
            .accessibilityElement(children: .combine)
            HStack(alignment: .center, spacing: 8) {
                ratingChip(tier, expanded: expanded)
                Text("日均 \(SwimFormat.meters(Int(item.dailyKcal.rounded()))) 千卡 · \(item.count) 次训练")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
            }
            .padding(.top, 6)
            if expanded {
                tierPicker(item: item, current: tier)
                    .padding(.top, 14)
                    .transition(.opacity)
            } else {
                tierLadder(current: tier)
                    .padding(.top, 12)
                    .transition(.opacity)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(.snappy, value: item.id)
        .animation(.snappy, value: tier)

        return Group {
            if expanded {
                // 展开后卡内有档位按钮，整卡不再包按钮，只保留点空白收起
                content.onTapGesture {
                    withAnimation(.snappy(duration: 0.25)) { isExpanded = false }
                }
            } else {
                // 整卡轻触展开，带按压反馈；卡内周期 Menu 是子控件，会先吃掉自己的点按
                Button {
                    withAnimation(.snappy(duration: 0.25)) { isExpanded = true }
                } label: {
                    content
                }
                .buttonStyle(.pressableCard)
                .disabled(forShare)
            }
        }
    }

    /// 当前评级胶囊（自绘圆圈数字 + 级别名）：箭头只提示可展开，点按由整卡接管
    private func ratingChip(_ tier: EnergyRating.Tier, expanded: Bool) -> some View {
        HStack(spacing: 4) {
            TierBadge(tier: tier)
            if !forShare {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .rotationEffect(.degrees(expanded ? 180 : 0))
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.movePink)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Theme.movePink.opacity(0.16), in: Capsule())
        .contentShape(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("耗能评级 \(tier.name)")
    }

    /// 展开后的 12 档选择面板：每个级别一行，行尾三个自绘圆圈数字
    private func tierPicker(item: EnergyRating.Snapshot, current: EnergyRating.Tier) -> some View {
        VStack(spacing: 4) {
            ForEach(EnergyRating.Level.allCases, id: \.self) { level in
                HStack(spacing: 8) {
                    Text(level.name)
                        .font(.subheadline.weight(level == current.level ? .semibold : .regular))
                        .foregroundStyle(level == current.level ? Color.primary : Color.secondary)
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        ForEach(1...3, id: \.self) { step in
                            let option = EnergyRating.Tier(level: level, step: step)
                            Button {
                                select(option, for: item.period)
                            } label: {
                                stepCircle(step, isSelected: option == current)
                            }
                            .buttonStyle(.pressablePill)
                            .accessibilityLabel(option.name)
                            .accessibilityAddTraits(option == current ? .isSelected : [])
                        }
                    }
                }
                .frame(height: 36)
            }
            if manual[item.period] != nil {
                resetRow(item)
            }
        }
    }

    /// 单个档位按钮：自绘圆圈数字（选中实心粉圆黑字，未选细描边白字）
    private func stepCircle(_ step: Int, isSelected: Bool) -> some View {
        StepBadge(step: step, size: 28, isFilled: isSelected)
            .foregroundStyle(isSelected ? Theme.onAccent : Color.secondary)
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
    }

    /// 手动改过后才出现：清掉手动值回到按数据自动评定
    private func resetRow(_ item: EnergyRating.Snapshot) -> some View {
        Button {
            select(nil, for: item.period)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.caption.weight(.bold))
                Text("按数据自动评定")
                TierBadge(tier: item.tier, size: 13)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.movePink)
            .padding(.top, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) {
                Hairline()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressablePill)
        .accessibilityLabel("按数据自动评定 \(item.tier.name)")
    }

    /// 记下手动档位（nil 为恢复自动）并收起面板
    private func select(_ tier: EnergyRating.Tier?, for period: GoalPeriod) {
        manual[period] = tier
        EnergyRatingManual.save(manual)
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.snappy(duration: 0.25)) { isExpanded = false }
    }

    /// 12 档档位条：4 个级别各 3 档，已达档淡粉、当前档亮粉带光晕、未达档半透明白；每个级别下方挂级别名
    private func tierLadder(current: EnergyRating.Tier) -> some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(EnergyRating.Level.allCases, id: \.self) { level in
                VStack(spacing: 4) {
                    HStack(spacing: 2) {
                        ForEach(1...3, id: \.self) { step in
                            let tier = EnergyRating.Tier(level: level, step: step)
                            Capsule(style: .continuous)
                                .fill(ladderColor(tier, current: current))
                                .frame(height: 7)
                                .shadow(color: tier == current ? Theme.movePink.opacity(0.6) : .clear, radius: 4)
                        }
                    }
                    Text(level.name)
                        .font(.caption2.weight(level == current.level ? .semibold : .regular))
                        .foregroundStyle(level == current.level ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func ladderColor(_ tier: EnergyRating.Tier, current: EnergyRating.Tier) -> Color {
        if tier == current { return Theme.movePink }
        if tier < current { return Theme.movePink.opacity(0.4) }
        return Color.white.opacity(0.12)
    }
}

/// 自绘带圈档位数字 + 级别名；颜色跟随 foregroundStyle
private struct TierBadge: View {
    let tier: EnergyRating.Tier
    var size: CGFloat = 15

    var body: some View {
        HStack(spacing: 4) {
            StepBadge(step: tier.step, size: size)
            Text(tier.level.name)
        }
    }
}

/// 自绘带圈档位数字：圆环与数字都自己画，不用字体自带的带圈字形
private struct StepBadge: View {
    let step: Int
    var size: CGFloat = 15
    /// 选中态：实心粉圆底、不描边，数字颜色由外部 foregroundStyle 给
    var isFilled: Bool = false

    var body: some View {
        Text("\(step)")
            .font(.system(size: size * 0.6, weight: .bold))
            .monospacedDigit()
            .frame(width: size, height: size)
            .background {
                if isFilled {
                    Circle().fill(Theme.movePink)
                }
            }
            .overlay {
                if !isFilled {
                    Circle().strokeBorder(style: StrokeStyle(lineWidth: max(1, size * 0.085)))
                }
            }
    }
}
