import Foundation
import HealthKit
import GetUpBPMShared

final class IOSHealthKitService {
    enum ServiceError: LocalizedError {
        case healthDataUnavailable
        case quantityTypeUnavailable
        case categoryTypeUnavailable

        var errorDescription: String? {
            switch self {
            case .healthDataUnavailable:
                "Health data is not available on this device."
            case .quantityTypeUnavailable:
                "Required HealthKit quantity type is unavailable."
            case .categoryTypeUnavailable:
                "Sleep analysis type is unavailable."
            }
        }
    }

    private let healthStore: HKHealthStore

    init(healthStore: HKHealthStore = HKHealthStore()) {
        self.healthStore = healthStore
    }

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw ServiceError.healthDataUnavailable
        }

        guard let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate),
              let resting = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw ServiceError.quantityTypeUnavailable
        }

        let readTypes: Set<HKObjectType> = [heartRate, resting, sleep]
        try await healthStore.requestAuthorization(toShare: [], read: readTypes)
    }

    func fetchLatestRestingHeartRate() async throws -> Double? {
        guard let restingType = HKObjectType.quantityType(forIdentifier: .restingHeartRate) else {
            throw ServiceError.quantityTypeUnavailable
        }

        let samples = try await quantitySamples(
            type: restingType,
            predicate: nil,
            limit: 1,
            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
        )

        guard let sample = samples.first else {
            return nil
        }

        return sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
    }

    func fetchRecentSleepHeartRateSessions(maxSessions: Int) async throws -> [SleepSessionHeartRates] {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate) else {
            throw ServiceError.categoryTypeUnavailable
        }

        let endDate = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -30, to: endDate) ?? endDate.addingTimeInterval(-30 * 86_400)
        let sleepPredicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)

        let sleepSamples = try await categorySamples(
            type: sleepType,
            predicate: sleepPredicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
        )

        let sessions = sleepSamples
            .filter { isAsleepSample($0) }
            .prefix(max(1, maxSessions))

        var result: [SleepSessionHeartRates] = []

        for session in sessions {
            let hrPredicate = HKQuery.predicateForSamples(
                withStart: session.startDate,
                end: session.endDate,
                options: [.strictStartDate, .strictEndDate]
            )

            let heartRateSamples = try await quantitySamples(
                type: heartRateType,
                predicate: hrPredicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            )

            let converted = heartRateSamples.map { sample in
                TimedHeartRateSample(
                    timestamp: sample.endDate,
                    bpm: sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
                )
            }

            guard !converted.isEmpty else {
                continue
            }

            result.append(
                SleepSessionHeartRates(
                    startDate: session.startDate,
                    endDate: session.endDate,
                    samples: converted
                )
            )
        }

        return result
    }

    private func isAsleepSample(_ sample: HKCategorySample) -> Bool {
        var asleepValues: Set<Int> = [HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue]

        if #available(iOS 16.0, *) {
            asleepValues.insert(HKCategoryValueSleepAnalysis.asleepCore.rawValue)
            asleepValues.insert(HKCategoryValueSleepAnalysis.asleepDeep.rawValue)
            asleepValues.insert(HKCategoryValueSleepAnalysis.asleepREM.rawValue)
        } else {
            asleepValues.insert(HKCategoryValueSleepAnalysis.asleep.rawValue)
        }

        return asleepValues.contains(sample.value)
    }

    private func quantitySamples(
        type: HKQuantityType,
        predicate: NSPredicate?,
        limit: Int,
        sortDescriptors: [NSSortDescriptor]
    ) async throws -> [HKQuantitySample] {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: limit,
                sortDescriptors: sortDescriptors
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKQuantitySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    private func categorySamples(
        type: HKCategoryType,
        predicate: NSPredicate?,
        limit: Int,
        sortDescriptors: [NSSortDescriptor]
    ) async throws -> [HKCategorySample] {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: limit,
                sortDescriptors: sortDescriptors
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                continuation.resume(returning: (samples as? [HKCategorySample]) ?? [])
            }
            healthStore.execute(query)
        }
    }
}
