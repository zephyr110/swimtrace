import SwiftUI

/// 没有快照时的兜底：提示打开 App 同步
struct WidgetEmptyStateContent: View {
    let title: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "figure.pool.swim")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            Text("打开泳迹同步数据")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
