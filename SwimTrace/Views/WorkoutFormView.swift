import SwiftUI
import SwiftData

struct WorkoutFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private let editing: SwimWorkout?

    @State private var date: Date
    @State private var distanceText: String
    @State private var strokes: Set<SwimStroke>
    /// 多泳姿时每种泳姿的米数输入（泳姿 → 文本）
    @State private var strokeMeterTexts: [SwimStroke: String]
    /// 米数被手动改过（不再是均分状态）：改总距离时不自动重分，保存时校验合计
    @State private var strokeMetersManual: Bool
    @State private var isOpenWater: Bool
    /// 25 / 50 / 0（自定义）
    @State private var poolChoice: Int
    @State private var customPoolText: String
    @State private var useSplits: Bool
    @State private var splitTexts: [String]
    /// 分段长度：100 / 50 / 25 米
    @State private var splitGranularity: Int
    @State private var minutesText: String
    @State private var secondsText: String
    @State private var strokesText: String
    @State private var heartRateText: String
    @State private var caloriesText: String
    @State private var waterTempText: String
    @State private var airTempText: String
    @State private var notes: String
    @State private var venue: PoolVenue?
    @State private var showVenuePicker = false
    @State private var showError = false
    @State private var errorMessage = ""

    private static let distancePresets = [50, 100, 200, 400, 500, 800, 1000, 1500, 2000, 3000, 3800]

    init(workout: SwimWorkout? = nil, defaultDate: Date = Date()) {
        editing = workout
        if let workout {
            _date = State(initialValue: workout.date)
            _distanceText = State(initialValue: "\(workout.distanceMeters)")
            _strokes = State(initialValue: Set(workout.strokes))
            let savedMeters = workout.strokeMeters
            _strokeMeterTexts = State(initialValue: Dictionary(
                uniqueKeysWithValues: savedMeters.map { ($0.key, "\($0.value)") }
            ))
            let evenMeters = Self.evenStrokeMeters(for: workout.strokes, total: workout.distanceMeters)
            _strokeMetersManual = State(initialValue: !savedMeters.isEmpty && savedMeters != evenMeters)
            _isOpenWater = State(initialValue: workout.isOpenWater)
            if workout.isOpenWater || workout.poolLengthMeters == 25 || workout.poolLengthMeters == 50 {
                _poolChoice = State(initialValue: workout.isOpenWater ? 50 : workout.poolLengthMeters)
                _customPoolText = State(initialValue: "")
            } else {
                _poolChoice = State(initialValue: 0)
                _customPoolText = State(initialValue: "\(workout.poolLengthMeters)")
            }
            _useSplits = State(initialValue: !workout.splits.isEmpty)
            _splitTexts = State(initialValue: workout.splits.map(Self.trimmedText))
            _splitGranularity = State(initialValue: SplitGranularity.defaultGranularity(for: workout.splits))
            let total = Int(workout.durationSeconds.rounded())
            _minutesText = State(initialValue: "\(total / 60)")
            _secondsText = State(initialValue: "\(total % 60)")
            _strokesText = State(initialValue: workout.strokeCount.map(String.init) ?? "")
            _heartRateText = State(initialValue: workout.averageHeartRate.map(String.init) ?? "")
            _caloriesText = State(initialValue: workout.activeEnergyKcal.map(String.init) ?? "")
            _waterTempText = State(initialValue: Self.trimmedTemperature(workout.waterTemperatureCelsius))
            _airTempText = State(initialValue: Self.trimmedTemperature(workout.airTemperatureCelsius))
            _notes = State(initialValue: workout.notes)
            _venue = State(initialValue: workout.poolVenue)
        } else {
            _date = State(initialValue: defaultDate)
            _distanceText = State(initialValue: "")
            _strokes = State(initialValue: [.freestyle])
            _strokeMeterTexts = State(initialValue: [:])
            _strokeMetersManual = State(initialValue: false)
            _isOpenWater = State(initialValue: false)
            _poolChoice = State(initialValue: 25)
            _customPoolText = State(initialValue: "")
            _useSplits = State(initialValue: true)
            _splitTexts = State(initialValue: [])
            _splitGranularity = State(initialValue: 50)
            _minutesText = State(initialValue: "")
            _secondsText = State(initialValue: "")
            _strokesText = State(initialValue: "")
            _heartRateText = State(initialValue: "")
            _caloriesText = State(initialValue: "")
            _waterTempText = State(initialValue: "")
            _airTempText = State(initialValue: "")
            _notes = State(initialValue: "")
            _venue = State(initialValue: nil)
        }
    }

    private var distanceValue: Int? {
        Int(distanceText.trimmingCharacters(in: .whitespaces))
    }

    /// 距离是所选分段长度的整数倍时，应有的分段数
    private var validSplitCount: Int? {
        guard let d = distanceValue, d > 0, d % splitGranularity == 0 else { return nil }
        return d / splitGranularity
    }

    private var splitsTotal: Double {
        splitTexts.compactMap(Self.parseSeconds).reduce(0, +)
    }

    /// 表单里选中的泳姿，按选择器的固定顺序
    private var orderedStrokes: [SwimStroke] {
        SwimStroke.pickerCases.filter { strokes.contains($0) }
    }

    private var strokeMeterSum: Int {
        orderedStrokes.reduce(0) { $0 + (Self.positiveInt(strokeMeterTexts[$1] ?? "") ?? 0) }
    }

    var body: some View {
        NavigationStack {
            Form {
                basicSection
                timingSection
                advancedSection
                notesSection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneToolbar()
            .interactiveDismissDisabled()
            .navigationTitle(editing == nil ? "添加训练" : "编辑训练")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") { save() }
                        .font(.headline)
                }
            }
            .alert("无法保存", isPresented: $showError) {
                Button("好", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .onChange(of: distanceText) { _, newText in
                if useSplits { resizeSplits() }
                syncStrokeMeters(to: Self.positiveInt(newText))
            }
            .onAppear {
                // 旧的多泳姿记录没有分泳姿米数：按总距离均分垫上
                if orderedStrokes.count > 1, strokeMeterSum == 0 {
                    splitStrokeMetersEvenly()
                }
            }
            .onChange(of: useSplits) { _, newValue in
                if newValue { resizeSplits() }
            }
            .onChange(of: splitGranularity) { oldUnit, newUnit in
                if useSplits { changeGranularity(from: oldUnit, to: newUnit) }
            }
            .onChange(of: isOpenWater) { _, open in
                if open { useSplits = false }
            }
            .sheet(isPresented: $showVenuePicker) {
                PoolVenuePickerView(selection: $venue)
            }
        }
    }

    // MARK: - 表单分区

    private var basicSection: some View {
        Section("训练") {
            Group {
                DatePicker("日期与时间", selection: $date, displayedComponents: [.date, .hourAndMinute])
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                HStack {
                    Text("距离")
                    Spacer()
                    TextField("0", text: $distanceText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                        .monospacedDigit()
                    Text("米")
                        .foregroundStyle(.secondary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.distancePresets, id: \.self) { preset in
                            let selected = distanceValue == preset
                            Button {
                                distanceText = "\(preset)"
                            } label: {
                                Text("\(preset)")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        selected ? Theme.accent.opacity(0.28) : Theme.tertiaryFill,
                                        in: Capsule()
                                    )
                                    .foregroundStyle(selected ? Theme.accent : .primary)
                            }
                            .buttonStyle(.pressablePill)
                        }
                    }
                    .padding(.vertical, 2)
                    .animation(.snappy(duration: 0.2), value: distanceValue)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("泳姿")
                    FlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(SwimStroke.pickerCases) { style in
                            strokeChip(style)
                        }
                    }
                    .animation(.snappy(duration: 0.2), value: strokes)
                    if orderedStrokes.count > 1 {
                        strokeMeterEditor
                    }
                }
                Picker("水域", selection: $isOpenWater) {
                    Text("泳池").tag(false)
                    Text("公开水域").tag(true)
                }
                .pickerStyle(.segmented)
                if !isOpenWater {
                    HStack {
                        Text("泳池长度")
                        Spacer()
                        Picker("泳池长度", selection: $poolChoice) {
                            Text("25 米").tag(25)
                            Text("50 米").tag(50)
                            Text("自定义").tag(0)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 220)
                    }
                    if poolChoice == 0 {
                        HStack {
                            Text("自定义长度")
                            Spacer()
                            TextField("0", text: $customPoolText)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 90)
                                .monospacedDigit()
                            Text("米")
                                .foregroundStyle(.secondary)
                        }
                    }
                    venueRow
                }
            }
            .listRowBackground(Theme.card)
        }
    }

    private var timingSection: some View {
        Section("计时") {
            Group {
                if !isOpenWater {
                    Toggle("按每 \(splitGranularity) 米分段录入", isOn: $useSplits)
                        .tint(Theme.accent)
                    if useSplits {
                        HStack {
                            Text("分段长度")
                            Spacer()
                            Picker("分段长度", selection: $splitGranularity) {
                                ForEach(SplitGranularity.all, id: \.self) { unit in
                                    Text("\(unit) 米").tag(unit)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 200)
                            .accessibilityIdentifier("splitGranularityPicker")
                        }
                    }
                    if useSplits, validSplitCount == nil, let distance = distanceValue, distance > 0 {
                        Text("分段录入要求距离为 \(splitGranularity) 米的整数倍，当前距离将按总用时保存。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if useSplits && !isOpenWater, let count = validSplitCount {
                    HStack {
                        Text("共 \(count) 段")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("合计 \(SwimFormat.duration(splitsTotal))")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.accent)
                    }
                    ForEach(splitTexts.indices, id: \.self) { index in
                        HStack {
                            Text("#\(index + 1)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .frame(width: 34, alignment: .leading)
                            TextField("秒", text: $splitTexts[index])
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                                .frame(width: 90)
                            Text("秒")
                                .foregroundStyle(.secondary)
                            Spacer()
                            if let seconds = Self.parseSeconds(splitTexts[index]) {
                                let pace = SwimSplit(distanceMeters: splitGranularity, seconds: seconds).normalizedSeconds(per: 100)
                                Text("\(SwimFormat.pace(pace))/100米")
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } else {
                    HStack {
                        Text("用时")
                        Spacer()
                        TextField("0", text: $minutesText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 46)
                        Text("分")
                            .foregroundStyle(.secondary)
                        TextField("0", text: $secondsText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 46)
                        Text("秒")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
    }

    private var advancedSection: some View {
        Section("进阶数据") {
            Group {
                metricRow("划水次数", unit: "次", text: $strokesText)
                metricRow("平均心率", unit: "次/分", text: $heartRateText)
                metricRow("动态千卡", unit: "千卡", text: $caloriesText)
                metricRow("水温", unit: "°C", text: $waterTempText, keyboard: .numbersAndPunctuation)
                if isOpenWater {
                    metricRow("气温", unit: "°C", text: $airTempText, keyboard: .numbersAndPunctuation)
                }
            }
            .listRowBackground(Theme.card)
        }
    }

    /// 留空的指标行，占位符用破折号表示选填
    private func metricRow(
        _ title: String,
        unit: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .numberPad
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("—", text: text)
                .keyboardType(keyboard)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 90)
            Text(unit)
                .foregroundStyle(.secondary)
        }
    }

    private var notesSection: some View {
        Section("备注") {
            TextField(isOpenWater ? "天气、水域、泳况……" : "训练感受、泳道……", text: $notes, axis: .vertical)
                .lineLimit(2...5)
                .listRowBackground(Theme.card)
        }
    }

    private var venueRow: some View {
        Button {
            showVenuePicker = true
        } label: {
            HStack(spacing: 8) {
                Text("游泳馆")
                Spacer(minLength: 8)
                Text(venue?.name ?? "选择")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .accessibilityIdentifier("venueRow")
    }

    /// 泳姿可多选，选中样式与距离预设的胶囊一致
    private func strokeChip(_ style: SwimStroke) -> some View {
        let selected = strokes.contains(style)
        return Button {
            if selected {
                strokes.remove(style)
            } else {
                strokes.insert(style)
            }
            // 手动填过米数就保留，新加的泳姿留空由用户补
            if !strokeMetersManual {
                splitStrokeMetersEvenly()
            }
        } label: {
            Text(style.displayName)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    selected ? Theme.accent.opacity(0.28) : Theme.tertiaryFill,
                    in: Capsule()
                )
                .foregroundStyle(selected ? Theme.accent : .primary)
        }
        .buttonStyle(.pressablePill)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// 多泳姿时逐种填米数：名字前带泳姿色圆点（同详情页胶囊），合计需等于总距离
    private var strokeMeterEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("每种泳姿米数")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(orderedStrokes) { style in
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.strokeColor(style))
                        .frame(width: 8, height: 8)
                    Text(style.displayName)
                        .font(.subheadline)
                    Spacer(minLength: 8)
                    TextField("0", text: meterBinding(style))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(width: 90)
                    Text("米")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if let total = distanceValue {
                let sum = strokeMeterSum
                HStack {
                    Spacer(minLength: 0)
                    Text(sum == total
                         ? "合计 \(SwimFormat.meters(sum)) 米"
                         : "合计 \(SwimFormat.meters(sum)) / \(SwimFormat.meters(total)) 米")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(sum == total ? Color.secondary : Color.orange)
                }
            }
        }
        .padding(.top, 2)
    }

    private func meterBinding(_ style: SwimStroke) -> Binding<String> {
        Binding(
            get: { strokeMeterTexts[style] ?? "" },
            set: { newValue in
                strokeMeterTexts[style] = newValue
                strokeMetersManual = true
            }
        )
    }

    // MARK: - 逻辑

    /// 多泳姿的米数按总距离均分（余数给排在前面的泳姿）
    private static func evenStrokeMeters(for list: [SwimStroke], total: Int) -> [SwimStroke: Int] {
        guard list.count > 1, total > 0 else { return [:] }
        let base = total / list.count
        let remainder = total % list.count
        return Dictionary(uniqueKeysWithValues: list.enumerated().map { index, style in
            (style, base + (index < remainder ? 1 : 0))
        })
    }

    private func splitStrokeMetersEvenly() {
        guard let total = distanceValue else { return }
        let meters = Self.evenStrokeMeters(for: orderedStrokes, total: total)
        guard !meters.isEmpty else { return }
        for (style, value) in meters {
            strokeMeterTexts[style] = "\(value)"
        }
        strokeMetersManual = false
    }

    /// 总距离改动时米数还处于均分状态就跟着重分；手动改过的不动，保存时校验
    private func syncStrokeMeters(to newTotal: Int?) {
        guard orderedStrokes.count > 1, let newTotal, newTotal > 0, !strokeMetersManual else { return }
        splitStrokeMetersEvenly()
    }

    private func resizeSplits() {
        guard let count = validSplitCount else { return }
        if splitTexts.count < count {
            splitTexts.append(contentsOf: Array(repeating: "", count: count - splitTexts.count))
        } else if splitTexts.count > count {
            splitTexts = Array(splitTexts.prefix(count))
        }
    }

    /// 已填分段各行对应的距离：合并出的尾行可能不足一格（总距离不是格长的整数倍时），其余都是整格
    private static func splitDistances(count: Int, unit: Int, total: Int?) -> [Int] {
        guard count > 0 else { return [] }
        guard let total, total > 0, total > (count - 1) * unit, total <= count * unit else {
            return Array(repeating: unit, count: count)
        }
        return Array(repeating: unit, count: count - 1) + [total - (count - 1) * unit]
    }

    /// 切换分段长度：已填的用时按新粒度合并或均分（有无效输入时只调整行数）
    private func changeGranularity(from oldUnit: Int, to newUnit: Int) {
        let parsed = splitTexts.map(Self.parseSeconds)
        if !splitTexts.isEmpty, parsed.allSatisfy({ $0 != nil }) {
            let seconds = parsed.map { $0 ?? 0 }
            let distances = Self.splitDistances(count: seconds.count, unit: oldUnit, total: distanceValue)
            let current = zip(distances, seconds).map { SwimSplit(distanceMeters: $0, seconds: $1) }
            if let blocks = SplitGranularity.aggregated(current, to: newUnit) {
                splitTexts = blocks.map { Self.trimmedText($0) }
            } else if newUnit < oldUnit, oldUnit % newUnit == 0 {
                // 更细的粒度拆不开原值，按每段实际能拆出的份数均分（尾段不足一格时只拆一份，不能凭空多出时间）
                splitTexts = current.flatMap { split in
                    let pieces = max(1, split.distanceMeters / newUnit)
                    return Array(repeating: Self.trimmedText(SwimSplit(distanceMeters: newUnit, seconds: split.seconds / Double(pieces))), count: pieces)
                }
            }
        }
        resizeSplits()
    }

    /// 编辑既有训练时把原来的段前休息与收尾休息带到保存结果上：
    /// 段前休息按累计距离相同的原分段对齐（改距离或粒度后行数变了也尽量保留），收尾休息沿用自动组合的口径
    private func restoredRestSeconds(for splits: inout [SwimSplit]) -> Double {
        guard let original = editing?.splits, !original.isEmpty else { return 0 }
        var restsByOffset: [Int: Double] = [:]
        var offset = 0
        for split in original {
            if let rest = split.restSecondsBefore { restsByOffset[offset] = rest }
            offset += split.distanceMeters
        }
        var rest = 0.0
        for index in splits.indices {
            guard let value = restsByOffset[index * splitGranularity] else { continue }
            splits[index].restSecondsBefore = value
            rest += value
        }
        let tail = SwimSetCalculator.sets(from: original, durationSeconds: editing?.durationSeconds ?? 0)
            .last?.restAfterSeconds ?? 0
        return rest + tail
    }

    private func save() {
        guard let distance = distanceValue, distance > 0 else {
            fail("请填写有效的距离（米）。")
            return
        }
        let strokeList = SwimStroke.pickerCases.filter { strokes.contains($0) }
        guard !strokeList.isEmpty else {
            fail("请至少选择一种泳姿。")
            return
        }

        // 多泳姿要逐种填米数，合计等于总距离
        var strokeMeters: [SwimStroke: Int] = [:]
        if strokeList.count > 1 {
            for style in strokeList {
                guard let meters = Self.positiveInt(strokeMeterTexts[style] ?? "") else {
                    fail("请为每种泳姿填写米数。")
                    return
                }
                strokeMeters[style] = meters
            }
            let sum = strokeMeters.values.reduce(0, +)
            guard sum == distance else {
                fail("各泳姿米数合计 \(sum) 米，需与总距离 \(distance) 米一致。")
                return
            }
        }

        var splits: [SwimSplit] = []
        var duration: Double = 0

        // 距离不是所选分段长度的整数倍时按总用时保存，与计时区显示的输入框一致
        if useSplits && !isOpenWater, let count = validSplitCount {
            if splitTexts.count != count { resizeSplits() }
            for (index, text) in splitTexts.enumerated() {
                guard let seconds = Self.parseSeconds(text) else {
                    fail("第 \(index + 1) 段用时无效，请填写大于 0 的秒数。")
                    return
                }
                splits.append(SwimSplit(distanceMeters: splitGranularity, seconds: seconds))
                duration += seconds
            }
            duration += restoredRestSeconds(for: &splits)
        } else {
            let minutes = Double(minutesText.trimmingCharacters(in: .whitespaces)) ?? -1
            let seconds = Self.parseSeconds(secondsText) ?? 0
            guard minutes >= 0, minutes == minutes.rounded(), seconds < 60 else {
                fail("请填写有效的用时（秒数需小于 60）。")
                return
            }
            duration = minutes * 60 + seconds
            guard duration > 0 else {
                fail("请填写有效的用时。")
                return
            }
        }

        let cleanedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

        let resolvedPoolLength: Int
        if isOpenWater {
            resolvedPoolLength = 0
        } else if poolChoice == 0 {
            guard let value = Int(customPoolText.trimmingCharacters(in: .whitespaces)), value > 0 else {
                fail("请填写有效的泳池长度（米）。")
                return
            }
            resolvedPoolLength = value
        } else {
            resolvedPoolLength = poolChoice
        }

        var metricValues: [Int?] = []
        for (name, text) in [("划水次数", strokesText), ("平均心率", heartRateText), ("动态千卡", caloriesText)] {
            let cleaned = text.trimmingCharacters(in: .whitespaces)
            if cleaned.isEmpty {
                metricValues.append(nil)
            } else if let value = Int(cleaned), value > 0 {
                metricValues.append(value)
            } else {
                fail("\(name)需为大于 0 的整数。")
                return
            }
        }

        let waterParsed = parsedTemperature("水温", waterTempText, range: -2...45)
        guard waterParsed.ok else { return }
        let airParsed = parsedTemperature("气温", airTempText, range: -40...60)
        guard airParsed.ok else { return }
        let airTemperature = isOpenWater ? airParsed.value : nil

        if let editing {
            let wasOpenWater = editing.isOpenWater
            editing.date = date
            editing.distanceMeters = distance
            editing.durationSeconds = duration
            editing.poolLengthMeters = resolvedPoolLength
            editing.strokes = strokeList
            editing.strokeMeters = strokeMeters
            editing.splits = splits
            editing.isOpenWater = isOpenWater
            editing.poolVenue = isOpenWater ? nil : venue
            editing.strokeCount = metricValues[0]
            editing.averageHeartRate = metricValues[1]
            editing.activeEnergyKcal = metricValues[2]
            editing.waterTemperatureCelsius = waterParsed.value
            // 泳池训练的气温来自天气补全，编辑时别清掉；公开水域改成泳池才清
            if isOpenWater {
                editing.airTemperatureCelsius = airParsed.value
            } else if wasOpenWater {
                editing.airTemperatureCelsius = nil
            }
            // 改为泳池记录时清掉旧轨迹；保持公开水域则保留 GPS 轨迹
            if !isOpenWater { editing.route = [] }
            editing.notes = cleanedNotes
        } else {
            let workout = SwimWorkout(
                date: date,
                distanceMeters: distance,
                durationSeconds: duration,
                poolLengthMeters: resolvedPoolLength,
                stroke: strokeList[0],
                strokes: strokeList,
                strokeMeters: strokeMeters,
                splits: splits,
                isOpenWater: isOpenWater,
                poolVenue: isOpenWater ? nil : venue,
                strokeCount: metricValues[0],
                averageHeartRate: metricValues[1],
                activeEnergyKcal: metricValues[2],
                waterTemperatureCelsius: waterParsed.value,
                airTemperatureCelsius: airTemperature,
                notes: cleanedNotes
            )
            context.insert(workout)
        }

        do {
            try context.save()
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            dismiss()
        } catch {
            fail("写入数据失败：\(error.localizedDescription)")
        }
    }

    private func fail(_ message: String) {
        errorMessage = message
        showError = true
    }

    /// 温度选填：空 → nil；否则需在合理范围内
    private func parsedTemperature(_ name: String, _ text: String, range: ClosedRange<Double>) -> (ok: Bool, value: Double?) {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if cleaned.isEmpty { return (true, nil) }
        guard let value = Double(cleaned), value.isFinite, range.contains(value) else {
            fail("\(name)需为 \(Int(range.lowerBound)) ~ \(Int(range.upperBound)) °C 之间的数值。")
            return (false, nil)
        }
        return (true, (value * 10).rounded() / 10)
    }

    private static func trimmedTemperature(_ value: Double?) -> String {
        guard let value else { return "" }
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() { return "\(Int(rounded))" }
        return String(format: "%.1f", rounded)
    }

    private static func trimmedText(_ split: SwimSplit) -> String {
        let value = (split.seconds * 10).rounded() / 10
        if value == value.rounded() {
            return "\(Int(value))"
        }
        return String(format: "%.1f", value)
    }

    private static func parseSeconds(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), value > 0 else { return nil }
        return value
    }

    private static func positiveInt(_ text: String) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }
}
