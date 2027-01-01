import SwiftUI
import UIKit

/// 分段粒度胶囊选择器：/100米、/50米、/25米，不可用的粒度置灰禁用
struct GranularitySegmentedPicker: View {
    @Binding var selection: Int
    let isAvailable: (Int) -> Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(SplitGranularity.all, id: \.self) { unit in
                let available = isAvailable(unit)
                let selected = unit == selection
                Button {
                    selection = unit
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Text("/\(unit)米")
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(selected ? Theme.accent : (available ? Color.primary : Color.secondary.opacity(0.45)))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(selected ? Theme.accent.opacity(0.28) : Theme.tertiaryFill, in: Capsule())
                }
                .buttonStyle(.pressablePill)
                .disabled(!available)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(.snappy(duration: 0.2), value: selection)
    }
}
