import Foundation

/// 分段粒度 100 / 50 / 25 米：录入、展示合并与自动组合共用同一套换算。
enum SplitGranularity {
    /// 可选粒度，界面顺序从粗到细
    static let all: [Int] = [100, 50, 25]

    /// 休息达到这个秒数就算长休息：合并不跨它断开，自动组合也按它切组
    static let restThresholdSeconds: Double = 10

    /// 分段本身的长度（取第一段）；不在 100 / 50 / 25 里返回 nil
    static func nativeLength(of splits: [SwimSplit]) -> Int? {
        guard let first = splits.first, all.contains(first.distanceMeters) else { return nil }
        return first.distanceMeters
    }

    /// 默认展示粒度：沿用记录时的粒度，认不出时退回 50
    static func defaultGranularity(for splits: [SwimSplit]) -> Int {
        nativeLength(of: splits) ?? 50
    }

    /// 能否按 meter 米查看：原生段比目标细总能合并，比目标粗得要能整除拆细（100 米段拆得出 50 / 25 米段）
    static func isAvailable(_ splits: [SwimSplit], for meter: Int) -> Bool {
        meter > 0 && !splits.isEmpty && splits.allSatisfy { split in
            split.distanceMeters > 0 && (split.distanceMeters <= meter || split.distanceMeters % meter == 0)
        }
    }

    /// 按 meter 米重排分段：比目标细的相邻段合并，比目标粗的原生段按用时均分拆细（段前休息只跟第一块）。
    /// 合并时 respectRest 为 true 不跨长休息，末尾不足一块的保留为短块（distanceMeters < meter）；拆不整时返回 nil。
    static func aggregated(_ splits: [SwimSplit], to meter: Int, respectRest: Bool = true) -> [SwimSplit]? {
        guard meter > 0 else { return nil }
        guard splits.isEmpty || isAvailable(splits, for: meter) else { return nil }
        var result: [SwimSplit] = []
        for split in splits {
            if split.distanceMeters > meter {
                let pieces = split.distanceMeters / meter
                for piece in 0..<pieces {
                    result.append(SwimSplit(
                        distanceMeters: meter,
                        seconds: split.seconds / Double(pieces),
                        restSecondsBefore: piece == 0 ? split.restSecondsBefore : nil
                    ))
                }
                continue
            }
            let rested = respectRest && (split.restSecondsBefore ?? 0) >= restThresholdSeconds
            let canMerge = !rested && !result.isEmpty && result[result.count - 1].distanceMeters + split.distanceMeters <= meter
            if canMerge {
                result[result.count - 1].distanceMeters += split.distanceMeters
                result[result.count - 1].seconds += split.seconds
            } else {
                result.append(SwimSplit(distanceMeters: split.distanceMeters, seconds: split.seconds, restSecondsBefore: split.restSecondsBefore))
            }
        }
        return result
    }

    /// 每 meter 米的平均用时（按距离加权）
    static func averageSeconds(_ splits: [SwimSplit], per meter: Int) -> Double? {
        let distance = splits.reduce(0) { $0 + $1.distanceMeters }
        let seconds = splits.reduce(0.0) { $0 + $1.seconds }
        guard distance > 0, seconds > 0 else { return nil }
        return seconds * Double(meter) / Double(distance)
    }

    /// 最快一段的下标（按折算到每 meter 米比较）
    static func fastestIndex(_ splits: [SwimSplit], per meter: Int) -> Int? {
        guard !splits.isEmpty else { return nil }
        return splits.indices.min { splits[$0].normalizedSeconds(per: meter) < splits[$1].normalizedSeconds(per: meter) }
    }
}

extension SwimSplit {
    /// 折算到每 meter 米的用时：不足 meter 米的尾段按比例外推，跨段长比较都用它
    func normalizedSeconds(per meter: Int) -> Double {
        seconds * Double(meter) / Double(max(1, distanceMeters))
    }
}

extension SwimSet {
    /// 折算到每 meter 米的用时：与分段共用同一归一化口径
    func normalizedSeconds(per meter: Int) -> Double {
        seconds * Double(meter) / Double(max(1, distanceMeters))
    }
}

extension Array where Element == SwimSplit {
    /// 分段表的距离列：每段的累计距离（50 米、100 米…，同健身 App 的 Distance 列）
    var cumulativeDistanceRows: [(distance: Int, split: SwimSplit)] {
        var total = 0
        return map { split in
            total += split.distanceMeters
            return (total, split)
        }
    }
}
