import Foundation
import HealthKit

final class WatchLiveHeartRateService: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    enum ServiceError: LocalizedError {
        case healthDataUnavailable
        case heartRateTypeUnavailable
        case workoutNotRunning

        var errorDescription: String? {
            switch self {
            case .healthDataUnavailable:
                "Health data unavailable on Apple Watch."
            case .heartRateTypeUnavailable:
                "Heart rate type unavailable."
            case .workoutNotRunning:
                "No active workout session."
            }
        }
    }

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?
    private var liveWorkoutBuilder: HKLiveWorkoutBuilder?

    var onHeartRateUpdate: ((Double) -> Void)?

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw ServiceError.healthDataUnavailable
        }

        guard let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate) else {
            throw ServiceError.heartRateTypeUnavailable
        }

        let readTypes: Set<HKObjectType> = [heartRateType]
        let shareTypes: Set<HKSampleType> = [HKObjectType.workoutType()]
        try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
    }

    func startWorkoutStreaming() async throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .other
        configuration.locationType = .indoor

        let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
        let builder = session.associatedWorkoutBuilder()
        builder.dataSource = HKLiveWorkoutDataSource(
            healthStore: healthStore,
            workoutConfiguration: configuration
        )

        session.delegate = self
        builder.delegate = self

        workoutSession = session
        liveWorkoutBuilder = builder

        let startDate = Date()
        session.startActivity(with: startDate)
        try await beginCollection(builder: builder, startDate: startDate)
    }

    func stopWorkoutStreaming() async {
        guard let session = workoutSession,
              let builder = liveWorkoutBuilder else {
            return
        }

        session.end()
        let endDate = Date()

        do {
            try await endCollection(builder: builder, endDate: endDate)
            try await finishWorkout(builder: builder)
        } catch {
            // Best effort shutdown.
        }

        workoutSession = nil
        liveWorkoutBuilder = nil
    }

    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didFailWithError error: Error
    ) {
        // Production app should surface this to diagnostics.
    }

    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
    }

    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
    }

    func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate),
              collectedTypes.contains(heartRateType),
              let statistics = workoutBuilder.statistics(for: heartRateType),
              let quantity = statistics.mostRecentQuantity() else {
            return
        }

        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        onHeartRateUpdate?(bpm)
    }

    private func beginCollection(builder: HKLiveWorkoutBuilder, startDate: Date) async throws {
        try await withCheckedThrowingContinuation { continuation in
            builder.beginCollection(withStart: startDate) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    private func endCollection(builder: HKLiveWorkoutBuilder, endDate: Date) async throws {
        try await withCheckedThrowingContinuation { continuation in
            builder.endCollection(withEnd: endDate) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    private func finishWorkout(builder: HKLiveWorkoutBuilder) async throws {
        try await withCheckedThrowingContinuation { continuation in
            builder.finishWorkout { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }
}
