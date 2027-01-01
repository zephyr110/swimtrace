import Foundation
import HealthKit
import SwiftData

struct HealthImportResult {
    var imported: Int
    var skippedExisting: Int
    var skippedInvalid: Int

    var message: String {
        if imported == 0 && skippedExisting == 0 && skippedInvalid == 0 {
            return "没有找到游泳训练记录"
        }
        var parts = ["新增 \(imported) 条"]
        if skippedExisting > 0 { parts.append("跳过已导入 \(skippedExisting) 条") }
        if skippedInvalid > 0 { parts.append("忽略无效 \(skippedInvalid) 条") }
        return "导入完成：" + parts.joined(separator: "，")
    }
}

enum HealthImportError: LocalizedError {
    case unavailable
    case denied

    var errorDescription: String? {
        switch self {
        case .unavailable: "此设备不支持 Apple 健康，或系统未提供健康数据"
        case .denied: "未获得读取健康数据的权限，请前往 设置 > 健康 > 数据访问与设备 允许泳迹读取"
        }
    }
}

final class HealthKitImporter {
    private let store = HKHealthStore()

    @MainActor
    func importWorkouts(into context: ModelContext) async throws -> HealthImportResult {
        guard HKHealthStore.isHealthDataAvailable() else { throw HealthImportError.unavailable }

        let workoutType = HKObjectType.workoutType()
        guard let distanceType = HKQuantityType.quantityType(forIdentifier: .distanceSwimming),
              let strokeType = HKQuantityType.quantityType(forIdentifier: .swimmingStrokeCount),
              let energyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
              let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else {
            throw HealthImportError.unavailable
        }
        let waterTemperatureType = HKQuantityType(.waterTemperature)
        let typesToRead: Set<HKObjectType> = [workoutType, distanceType, strokeType, energyType, heartRateType, waterTemperatureType]

        try await requestAuthorization(typesToRead: typesToRead)

        let hkWorkouts = try await fetchSwimmingWorkouts()

        // 水温样本（Apple Watch Ultra 游泳时自动记录）与逐点心率都是补充数据，读不到不影响导入
        var temperatureSamples: [TemperatureSample] = []
        var heartRateSamples: [HeartRateRawSample] = []
        if let earliest = hkWorkouts.map(\.startDate).min(), let latest = hkWorkouts.map(\.endDate).max() {
            temperatureSamples = (try? await fetchWaterTemperatures(from: earliest, to: latest)) ?? []
            // 心率多取训练结束后的一个回落窗口，供“体能训练后心率”用
            heartRateSamples = (try? await fetchHeartRates(
                from: earliest,
                to: latest.addingTimeInterval(PostWorkoutHeartRate.window)
            )) ?? []
        }

        let existing = Set(try context.fetch(FetchDescriptor<SwimWorkout>()).compactMap(\.healthKitUUID))
        var imported = 0
        var skippedExisting = 0
        var skippedInvalid = 0
        var seen: Set<UUID> = []

        for hk in hkWorkouts {
            if existing.contains(hk.uuid) || seen.contains(hk.uuid) {
                skippedExisting += 1
                continue
            }
            seen.insert(hk.uuid)
            guard let workout = Self.map(
                hk,
                temperatureSamples: temperatureSamples,
                heartRateSamples: heartRateSamples
            ) else {
                skippedInvalid += 1
                continue
            }
            context.insert(workout)
            imported += 1
        }

        if imported > 0 { try context.save() }
        return HealthImportResult(imported: imported, skippedExisting: skippedExisting, skippedInvalid: skippedInvalid)
    }

    private func requestAuthorization(typesToRead: Set<HKObjectType>) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            store.requestAuthorization(toShare: [], read: typesToRead) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if !success {
                    continuation.resume(throwing: HealthImportError.denied)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func fetchSwimmingWorkouts() async throws -> [HKWorkout] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HKWorkout], Error>) in
            let predicate = HKQuery.predicateForWorkouts(with: .swimming)
            let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: sort
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (samples as? [HKWorkout]) ?? [])
                }
            }
            store.execute(query)
        }
    }

    private func fetchWaterTemperatures(from start: Date, to end: Date) async throws -> [TemperatureSample] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[TemperatureSample], Error>) in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
            let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            let query = HKSampleQuery(
                sampleType: HKQuantityType(.waterTemperature),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: sort
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    let converted = (samples as? [HKQuantitySample] ?? []).map {
                        TemperatureSample(start: $0.startDate, value: $0.quantity.doubleValue(for: .degreeCelsius()))
                    }
                    continuation.resume(returning: converted)
                }
            }
            store.execute(query)
        }
    }

    private func fetchHeartRates(from start: Date, to end: Date) async throws -> [HeartRateRawSample] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[HeartRateRawSample], Error>) in
            let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
            let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            let query = HKSampleQuery(
                sampleType: HKQuantityType(.heartRate),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: sort
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    let unit = HKUnit.count().unitDivided(by: .minute())
                    let converted = (samples as? [HKQuantitySample] ?? []).map {
                        HeartRateRawSample(start: $0.startDate, bpm: $0.quantity.doubleValue(for: unit))
                    }
                    continuation.resume(returning: converted)
                }
            }
            store.execute(query)
        }
    }

    // MARK: - Mapping

    private static func map(
        _ hk: HKWorkout,
        temperatureSamples: [TemperatureSample],
        heartRateSamples: [HeartRateRawSample]
    ) -> SwimWorkout? {
        let distanceValue = hk.statistics(for: HKQuantityType(.distanceSwimming))?
            .sumQuantity()?.doubleValue(for: .meter()) ?? 0
        let totalDistance = Int(distanceValue.rounded())
        guard totalDistance >= 50 else { return nil }

        let metadata = hk.metadata ?? [:]
        let locationRaw = metadata[HKMetadataKeySwimmingLocationType] as? Int
        let isOpenWater = HealthWorkoutMapper.isOpenWater(fromLocationRaw: locationRaw)
        let isPool = locationRaw == HKWorkoutSwimmingLocationType.pool.rawValue
        let laps: [LapInterval] = (hk.workoutEvents ?? [])
            .filter { $0.type == .lap }
            .map { LapInterval(start: $0.dateInterval.start, end: $0.dateInterval.end) }
            .sorted { $0.start < $1.start }

        let stroke = HealthWorkoutMapper.stroke(
            fromHealthRaw: metadata[HKMetadataKeySwimmingStrokeStyle] as? Int
        )

        let splits: [SwimSplit]
        if !isOpenWater, isPool || laps.count >= 2 {
            splits = HealthWorkoutMapper.splits(fromLaps: laps, totalDistance: totalDistance)
        } else {
            splits = []
        }

        // 依据单趟平均长度推断泳池长度；公开水域没有泳池长度
        var poolLength = 50
        if isOpenWater {
            poolLength = 0
        } else if !laps.isEmpty {
            let avgLap = Double(totalDistance) / Double(laps.count)
            poolLength = abs(avgLap - 25) < 8 ? 25 : 50
        }

        // 与本次训练关联的统计：划水总数、心率均值、动态千卡总量、训练窗口内的水温均值
        let metrics = HealthWorkoutMapper.metrics(
            strokeSum: hk.statistics(for: HKQuantityType(.swimmingStrokeCount))?
                .sumQuantity()?.doubleValue(for: .count()),
            heartRateAverage: hk.statistics(for: HKQuantityType(.heartRate))?
                .averageQuantity()?.doubleValue(for: HKUnit.count().unitDivided(by: .minute())),
            activeEnergySum: hk.statistics(for: HKQuantityType(.activeEnergyBurned))?
                .sumQuantity()?.doubleValue(for: .kilocalorie()),
            waterTemperature: HealthWorkoutMapper.averageWaterTemperature(
                of: temperatureSamples, from: hk.startDate, to: hk.endDate
            )
        )

        return SwimWorkout(
            date: hk.startDate,
            distanceMeters: totalDistance,
            durationSeconds: hk.duration,
            poolLengthMeters: poolLength,
            stroke: stroke,
            splits: splits,
            isOpenWater: isOpenWater,
            heartRateSamples: HealthWorkoutMapper.heartRateSeries(
                of: heartRateSamples, from: hk.startDate, to: hk.endDate
            ),
            postWorkoutHeartRateSamples: HealthWorkoutMapper.postWorkoutHeartRateSeries(
                of: heartRateSamples, from: hk.endDate
            ),
            strokeCount: metrics.strokeCount,
            averageHeartRate: metrics.averageHeartRate,
            activeEnergyKcal: metrics.activeEnergyKcal,
            waterTemperatureCelsius: metrics.waterTemperatureCelsius,
            source: .appleHealth,
            healthKitUUID: hk.uuid
        )
    }
}
