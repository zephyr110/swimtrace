import SwiftUI

/// 底图来源署名（Esri Dark Gray Canvas 的署名要求，贴右上角收成小字）；横渡卡与横渡海峡小组件共用
struct BasemapCredit: View {
    var body: some View {
        Text("© Esri · © OpenStreetMap")
            .font(.system(size: 8, weight: .medium))
            // 0.4 压在底图上只有约 3.7:1，8pt 小字再亮一档
            .foregroundStyle(.white.opacity(0.55))
            .accessibilityHidden(true)
    }
}
