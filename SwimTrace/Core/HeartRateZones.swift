import SwiftUI

/// 心率区间（1…5）：按单次训练观测心率范围（最低…最高）的 60 / 70 / 80 / 90% 分界，
/// 与 Apple 健身的 Karvonen 分区同构，用观测最低近似静息、观测峰值近似最大心率
enum HeartRateZone: Int, CaseIterable, Identifiable {
    case zone1 = 1, zone2, zone3, zone4, zone5

    var id: Int { rawValue }

    var title: String { "区间 \(rawValue)" }

    /// 蓝 / 青 / 黄绿 / 橙 / 玫红，对齐 Apple 健身心率区间的配色
    var color: Color {
        switch self {
        case .zone1: Color(red: 0.0, green: 0.478, blue: 1.0)
        case .zone2: Theme.metricPace
        case .zone3: Theme.exerciseGreen
        case .zone4: Color(red: 1.0, green: 0.584, blue: 0.243)
        case .zone5: Theme.movePink
        }
    }
}

struct HeartRateZoneStats {
    /// 观测到的最低 / 最高心率（bpm）
    let low: Int
    let high: Int
    /// 相邻区间的 4 个分界值，保留小数避免窄范围取整后区间塌掉
    let thresholds: [Double]
    private let durations: [HeartRateZone: Double]

    init?(samples: [HeartRateSample], durationSeconds: Double) {
        guard let first = samples.first else { return nil }
        var low = first.bpm
        var high = first.bpm
        for sample in samples.dropFirst() {
            low = min(low, sample.bpm)
            high = max(high, sample.bpm)
        }
        self.low = low
        self.high = high
        let span = Double(high - low)
        let cuts = [0.6, 0.7, 0.8, 0.9].map { Double(low) + span * $0 }
        thresholds = cuts
        // 每个样本的值算持续到下一个样本，最后一个算到训练结束
        let end = max(durationSeconds, samples.last?.elapsedSeconds ?? 0)
        var totals: [HeartRateZone: Double] = [:]
        for (index, sample) in samples.enumerated() {
            let next = index + 1 < samples.count ? samples[index + 1].elapsedSeconds : end
            let zone = HeartRateZone(rawValue: Self.index(of: sample.bpm, thresholds: cuts) + 1) ?? .zone5
            totals[zone, default: 0] += max(0, next - sample.elapsedSeconds)
        }
        durations = totals
    }

    func zone(for bpm: Int) -> HeartRateZone {
        HeartRateZone(rawValue: Self.index(of: bpm, thresholds: thresholds) + 1) ?? .zone5
    }

    func duration(for zone: HeartRateZone) -> Double {
        durations[zone] ?? 0
    }

    /// 最长区间的时长，区间色条以它为满格
    var maxDuration: Double {
        durations.values.max() ?? 0
    }

    /// 区间范围文案（整数口径）："<133 次/分" / "133–136 次/分" / "145+ 次/分"
    func rangeText(for zone: HeartRateZone) -> String {
        let cuts = thresholds.map { Int($0.rounded(.up)) }
        switch zone {
        case .zone1:
            return "<\(cuts[0]) 次/分"
        case .zone5:
            return "\(cuts[3])+ 次/分"
        default:
            let lower = cuts[zone.rawValue - 2]
            let upper = cuts[zone.rawValue - 1] - 1
            return lower <= upper ? "\(lower)–\(upper) 次/分" : "—"
        }
    }

    private static func index(of bpm: Int, thresholds: [Double]) -> Int {
        thresholds.filter { Double(bpm) >= $0 }.count
    }
}
