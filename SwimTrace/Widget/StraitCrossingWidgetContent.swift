import SwiftUI

/// 中卡「横渡海峡」：今年累计里程换算成已横渡的海峡，预渲染路线地图打底
struct StraitCrossingWidgetContent: View {
    let model: WidgetRenderModel
    /// 今年横渡海峡的底图（App 侧预渲染缓存进 App Group）；nil 时画水色底 + 路线光晕
    var basemap: UIImage?

    var body: some View {
        if let state = model.straitState {
            Color.clear
                .aspectRatio(WidgetStraitStrip.aspectRatio, contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        stripContent(state, size: geo.size)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom),
                            lineWidth: 0.5
                        )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityText(state))
        }
    }

    private func stripContent(_ state: WidgetStraitState, size: CGSize) -> some View {
        let points = WidgetStraitStrip.normalizedPoints(for: state.strait.route).map {
            CGPoint(x: $0.x * size.width, y: $0.y * size.height)
        }
        return ZStack(alignment: .leading) {
            if let basemap {
                Image(uiImage: basemap)
                    .resizable()
                    .frame(width: size.width, height: size.height)
            } else {
                Color(red: 35 / 255, green: 34 / 255, blue: 39 / 255)
                    .frame(width: size.width, height: size.height)
            }
            RouteGlow(points: points, endpoint: .dots, lineWidth: 1.8)
                .frame(width: size.width, height: size.height)
            // 左侧压暗托住文字，右缘渐隐让路线露出来
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.9), location: 0),
                    .init(color: .black.opacity(0.74), location: 0.42),
                    .init(color: .black.opacity(0.2), location: 0.68),
                    .init(color: .clear, location: 0.86),
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            stripText(state)
                .frame(maxWidth: size.width * 0.55, alignment: .leading)
                .padding(.leading, 16)
        }
    }

    @ViewBuilder
    private func stripText(_ state: WidgetStraitState) -> some View {
        if let crossing = state.crossing {
            VStack(alignment: .leading, spacing: 2) {
                Text("今年累计")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(SwimFormat.meters(state.meters))
                        .font(.metric(26))
                        .foregroundStyle(Theme.accent)
                    Text("米")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.accent)
                }
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("相当于横渡 ")
                        .foregroundStyle(.white.opacity(0.62))
                    Text(crossing.strait.name)
                        .foregroundStyle(.white)
                        .fontWeight(.semibold)
                    Text(" \(crossing.countText) 次")
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.62))
                }
                .font(.system(size: 12.5))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("横渡 \(state.strait.name)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("还差")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.62))
                    Text(SwimFormat.meters(state.remainingMeters ?? 0))
                        .font(.metric(26))
                        .foregroundStyle(Theme.accent)
                    Text("米")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.accent)
                }
                Capsule()
                    .fill(.white.opacity(0.16))
                    .frame(width: 150, height: 5)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: 150 * state.fraction)
                    }
                    .padding(.top, 4)
            }
        }
    }

    private func accessibilityText(_ state: WidgetStraitState) -> String {
        if let crossing = state.crossing {
            return "今年累计 \(SwimFormat.meters(state.meters)) 米，相当于横渡\(crossing.strait.name) \(crossing.countText) 次"
        }
        return "今年累计 \(SwimFormat.meters(state.meters)) 米，横渡\(state.strait.name)还差 \(SwimFormat.meters(state.remainingMeters ?? 0)) 米"
    }
}
