import SwiftUI

/// 底图来源署名（Esri Dark Gray Canvas 的署名要求，贴右上角收成小字）；横渡卡与横渡海峡小组件共用
struct BasemapCredit: View {
    var body: some View {
        Text("© Esri · © OpenStreetMap")
            .font(.system(size: 8, weight: .medium))
            .foregroundStyle(.white.opacity(0.4))
            .accessibilityHidden(true)
    }
}
