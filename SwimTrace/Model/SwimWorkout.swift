import Foundation
import SwiftData

enum WorkoutSource: String, Codable {
    case manual
    case appleHealth
}

/// 为兼容 CloudKit：所有属性带默认值，不使用 unique 约束。
@Model
final class SwimWorkout {
    var id: UUID = UUID()
    var date: Date = Date()
    var distanceMeters: Int = 0
    var durationSeconds: Double = 0
    var poolLengthMeters: Int = 50
    var strokeRaw: String = SwimStroke.freestyle.rawValue
    /// 本次训练的全部泳姿（按表单顺序）；空数组表示旧数据或单泳姿，退回 strokeRaw
    var strokesRaw: [String] = []
    /// 多泳姿训练每种泳姿的米数（键为泳姿 rawValue）；单泳姿或旧数据为空
    var strokeMetersRaw: [String: Int] = [:]
    /// 分段（100 / 50 / 25 米粒度，可空：无分段的训练只参与“整次恰好等于 D”的最速候选）
    var splits: [SwimSplit] = []
    /// 公开水域：没有泳池长度与分段，可带 GPS 轨迹
    var isOpenWater: Bool = false
    /// 公开水域 GPS 轨迹（泳池训练为空）
    var route: [SwimRoutePoint] = []
    /// 泳池训练的游泳馆位置（公开水域为空）
    var poolVenue: PoolVenue?
    /// 训练过程心率采样（Apple 健康导入与演示数据有，手动录入为空）
    var heartRateSamples: [HeartRateSample] = []
    /// 训练后心率回落采样，elapsedSeconds 相对训练结束（Apple 健康导入与演示数据有，手动录入为空）
    var postWorkoutHeartRateSamples: [HeartRateSample] = []
    /// 进阶指标（可空）：划水次数 / 平均心率（次/分）/ 动态千卡 / 水温 / 气温（°C）
    var strokeCount: Int?
    var averageHeartRate: Int?
    var activeEnergyKcal: Int?
    var waterTemperatureCelsius: Double?
    var airTemperatureCelsius: Double?
    /// 训练时当地相对湿度（%）与空气质量指数（US AQI），由天气接口补全，可空
    var humidityPercent: Int?
    var airQualityIndex: Int?
    var notes: String = ""
    var sourceRaw: String = WorkoutSource.manual.rawValue
    /// 来自 Apple 健康时记录 HKWorkout 的 UUID，用于去重
    var healthKitUUID: UUID?
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        date: Date = Date(),
        distanceMeters: Int,
        durationSeconds: Double,
        poolLengthMeters: Int = 50,
        stroke: SwimStroke = .freestyle,
        strokes: [SwimStroke] = [],
        strokeMeters: [SwimStroke: Int] = [:],
        splits: [SwimSplit] = [],
        isOpenWater: Bool = false,
        route: [SwimRoutePoint] = [],
        poolVenue: PoolVenue? = nil,
        heartRateSamples: [HeartRateSample] = [],
        postWorkoutHeartRateSamples: [HeartRateSample] = [],
        strokeCount: Int? = nil,
        averageHeartRate: Int? = nil,
        activeEnergyKcal: Int? = nil,
        waterTemperatureCelsius: Double? = nil,
        airTemperatureCelsius: Double? = nil,
        humidityPercent: Int? = nil,
        airQualityIndex: Int? = nil,
        notes: String = "",
        source: WorkoutSource = .manual,
        healthKitUUID: UUID? = nil
    ) {
        self.id = id
        self.date = date
        self.distanceMeters = distanceMeters
        self.durationSeconds = durationSeconds
        self.poolLengthMeters = poolLengthMeters
        self.strokeRaw = stroke.rawValue
        let listed = SwimStroke.pickerCases.filter { strokes.contains($0) }
        if !listed.isEmpty {
            self.strokesRaw = listed.map(\.rawValue)
            self.strokeRaw = listed[0].rawValue
            // 单泳姿的米数就是总距离，只存多泳姿的分项
            if listed.count > 1 {
                self.strokeMetersRaw = Self.storedStrokeMeters(strokeMeters, for: listed)
            }
        }
        self.splits = splits
        self.isOpenWater = isOpenWater
        self.route = route
        self.poolVenue = poolVenue
        self.heartRateSamples = heartRateSamples
        self.postWorkoutHeartRateSamples = postWorkoutHeartRateSamples
        self.strokeCount = strokeCount
        self.averageHeartRate = averageHeartRate
        self.activeEnergyKcal = activeEnergyKcal
        self.waterTemperatureCelsius = waterTemperatureCelsius
        self.airTemperatureCelsius = airTemperatureCelsius
        self.humidityPercent = humidityPercent
        self.airQualityIndex = airQualityIndex
        self.notes = notes
        self.sourceRaw = source.rawValue
        self.healthKitUUID = healthKitUUID
        self.createdAt = Date()
    }

    var stroke: SwimStroke {
        get { SwimStroke(rawValue: strokeRaw) ?? .unknown }
        set { strokeRaw = newValue.rawValue }
    }

    /// 全部泳姿：按表单顺序去重；旧数据只有 strokeRaw 时退回单泳姿，未知为空
    var strokes: [SwimStroke] {
        get {
            let stored = strokesRaw.compactMap(SwimStroke.init(rawValue:))
            let listed = SwimStroke.pickerCases.filter { stored.contains($0) }
            if !listed.isEmpty { return listed }
            return stroke == .unknown ? [] : [stroke]
        }
        set {
            let listed = SwimStroke.pickerCases.filter { newValue.contains($0) }
            strokesRaw = listed.map(\.rawValue)
            // 取消选中的泳姿不再保留米数
            let kept = Set(listed.map(\.rawValue))
            strokeMetersRaw = listed.count > 1 ? strokeMetersRaw.filter { kept.contains($0.key) } : [:]
            if let first = listed.first { strokeRaw = first.rawValue }
        }
    }

    /// 多泳姿时每种泳姿的米数；单泳姿、旧数据或未填写为空
    var strokeMeters: [SwimStroke: Int] {
        get {
            let list = strokes
            guard list.count > 1 else { return [:] }
            return Dictionary(uniqueKeysWithValues: list.compactMap { style in
                strokeMetersRaw[style.rawValue].map { (style, $0) }
            })
        }
        set {
            let list = strokes
            guard list.count > 1 else {
                strokeMetersRaw = [:]
                return
            }
            strokeMetersRaw = Self.storedStrokeMeters(newValue, for: list)
        }
    }

    /// 多泳姿米数的存储形态：只保留当前选中泳姿的分项（init 与 `strokeMeters` 写入共用）
    private static func storedStrokeMeters(_ meters: [SwimStroke: Int], for list: [SwimStroke]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: list.compactMap { style in
            meters[style].map { (style.rawValue, $0) }
        })
    }

    /// 泳姿概览：单泳姿就是名称，多泳姿“自由泳等 3 种”，未知为“未知”
    var strokeSummary: String {
        let list = strokes
        if list.isEmpty { return SwimStroke.unknown.displayName }
        if list.count == 1 { return list[0].displayName }
        return "\(list[0].displayName)等 \(list.count) 种"
    }

    /// 类别标题：单泳姿 "泳池游泳 · 自由泳"；多泳姿只留类别，泳姿由胶囊行逐个列出
    var kindTitle: String {
        let kind = isOpenWater ? "公开水域" : "泳池游泳"
        let list = strokes
        guard list.count == 1 else { return kind }
        return "\(kind) · \(list[0].displayName)"
    }

    /// 时段副标题 "14:00–14:33 · 50 米泳池"（公开水域只有时段）
    var timeSubtitle: String {
        let range = SwimFormat.timeRange(from: date, durationSeconds: durationSeconds)
        if !isOpenWater, poolLengthMeters > 0 {
            return "\(range) · \(poolLengthMeters) 米泳池"
        }
        return range
    }

    var source: WorkoutSource { WorkoutSource(rawValue: sourceRaw) ?? .manual }

    var snapshot: WorkoutSnapshot {
        WorkoutSnapshot(
            id: id,
            date: date,
            distanceMeters: distanceMeters,
            durationSeconds: durationSeconds,
            splits: splits,
            isOpenWater: isOpenWater,
            stroke: stroke,
            strokes: strokes,
            activeEnergyKcal: activeEnergyKcal,
            strokeCount: strokeCount,
            averageHeartRate: resolvedAverageHeartRate
        )
    }

    /// 平均心率：记录值优先，没有时退回心率样本均值（四舍五入，与心率详情的大数字同口径）
    private var resolvedAverageHeartRate: Int? {
        if let averageHeartRate { return averageHeartRate }
        guard !heartRateSamples.isEmpty else { return nil }
        let mean = Double(heartRateSamples.reduce(0) { $0 + $1.bpm }) / Double(heartRateSamples.count)
        return Int(mean.rounded())
    }
}
