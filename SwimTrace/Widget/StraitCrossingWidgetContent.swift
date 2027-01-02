import SwiftUI

/// 中卡「横渡海峡」：复刻 App 摘要页的横渡海峡卡——暗灰海图打底，大号里程 + 相当于横渡 + 底部目标进度条
struct StraitCrossingWidgetContent: View {
    let model: WidgetRenderModel
    /// 今年横渡海峡的底图（App 侧预渲染缓存进 App Group）；nil 时画水色底 + 路线光晕
    var basemap: UIImage?

    var body: some View {
        if let state = model.straitState {
            GeometryReader { geo in
                cardContent(state, size: geo.size)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText(state))
        }
    }

    private func cardContent(_ state: WidgetStraitState, size: CGSize) -> some View {
        ZStack {
            map(state, size: size)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    periodLabel
                    Spacer(minLength: 4)
                    BasemapCredit()
                }
                hero(state, size: size)
                Spacer(minLength: 6)
                if model.yearProgress.goalMeters > 0 {
                    goalBar(state, goalMeters: model.yearProgress.goalMeters)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
    }

    // MARK: - 地图

    private func map(_ state: WidgetStraitState, size: CGSize) -> some View {
        // 底图用 scaledToFill 居中裁切，路线点走同一 fillRect 才能对齐
        let rect = WidgetStraitStrip.fillRect(for: size)
        let points = WidgetStraitStrip.normalizedPoints(for: state.strait.route).map {
            CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
        }
        return ZStack {
            if let basemap {
                Image(uiImage: basemap)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                Color(red: 35 / 255, green: 34 / 255, blue: 39 / 255)
            }
            RouteGlow(points: points, endpoint: .dots, lineWidth: 2)
                .frame(width: size.width, height: size.height)
        }
        .frame(width: size.width, height: size.height)
    }

    // MARK: - 文字

    /// App 横渡卡的周期下拉在小组件里不可点，只留静态的「今年 ⌄」
    private var periodLabel: some View {
        HStack(spacing: 3) {
            Text(GoalPeriod.year.title)
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .bold))
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white.opacity(0.85))
    }

    private func hero(_ state: WidgetStraitState, size: CGSize) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(SwimFormat.meters(state.meters))
                    .font(.metric(36))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("米")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            subtitle(state)
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        // 路线最左缘在 0.655W（最宽的几条海峡），文字到它前面收住，别压到端点
        .frame(maxWidth: size.width * 0.59, alignment: .leading)
    }

    @ViewBuilder
    private func subtitle(_ state: WidgetStraitState) -> some View {
        if let crossing = state.crossing {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("相当于横渡 ")
                    .foregroundStyle(.white.opacity(0.6))
                Text(crossing.strait.name)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                Text(" \(crossing.countText) 次")
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.6))
            }
        } else {
            // 不够最小海峡时 App 卡不出现，这里退回「还差多少米」
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("横渡 ")
                    .foregroundStyle(.white.opacity(0.6))
                Text(state.strait.name)
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                Text(" 还差 \(SwimFormat.meters(state.remainingMeters ?? 0)) 米")
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    /// 底部全宽胶囊进度条（同 App 横渡卡）：按今年目标完成比例填充（超额封顶），中央「当前/目标 (百分比)」
    private func goalBar(_ state: WidgetStraitState, goalMeters: Int) -> some View {
        let ratio = model.yearProgress.ratio
        let fraction = min(max(ratio, 0), 1)
        let percent = String(format: "%.1f", ratio * 100)
        return GeometryReader { geo in
            ZStack {
                Capsule(style: .continuous)
                    .fill(.white.opacity(0.14))
                // 填充画矩形再整体裁成胶囊：小比例时填充贴着底轨左端圆角走，不会缩成一根独立竖胶囊
                Rectangle()
                    .fill(Theme.accent)
                    .frame(width: geo.size.width * fraction)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(SwimFormat.meters(state.meters))/\(SwimFormat.meters(goalMeters)) (\(percent)%)")
                    .font(.system(size: 17, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    // 白字直接压青色填充段只有约 1.5:1，垫一层半透明黑底把它抬到 4.5:1 以上
                    .background(Capsule().fill(.black.opacity(0.45)))
                    .padding(.horizontal, 4)
            }
            .clipShape(Capsule(style: .continuous))
        }
        .frame(height: 32)
    }

    private func accessibilityText(_ state: WidgetStraitState) -> String {
        let goal = model.yearProgress
        let progressText = goal.goalMeters > 0
            ? "，目标 \(SwimFormat.meters(goal.goalMeters)) 米，已完成 \(String(format: "%.1f", goal.ratio * 100))%"
            : ""
        if let crossing = state.crossing {
            return "今年累计 \(SwimFormat.meters(state.meters)) 米，相当于横渡\(crossing.strait.name) \(crossing.countText) 次\(progressText)"
        }
        return "今年累计 \(SwimFormat.meters(state.meters)) 米，横渡\(state.strait.name)还差 \(SwimFormat.meters(state.remainingMeters ?? 0)) 米\(progressText)"
    }
}
