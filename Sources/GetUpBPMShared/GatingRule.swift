import Foundation

public struct GatingRule: Sendable {
    public init() {}

    public static func targetHeartRate(
        baselineBPM: Double,
        deltaBPM: Double
    ) -> Double {
        baselineBPM + deltaBPM
    }

    public static func isSatisfied(
        currentHeartRate: Double,
        baselineBPM: Double,
        deltaBPM: Double
    ) -> Bool {
        currentHeartRate >= targetHeartRate(
            baselineBPM: baselineBPM,
            deltaBPM: deltaBPM
        )
    }

    public static func emergencyOverrideAvailable(
        alarmStartedAt: Date,
        now: Date,
        emergencyOverrideMinutes: Int
    ) -> Bool {
        now.timeIntervalSince(alarmStartedAt) >= Double(max(0, emergencyOverrideMinutes)) * 60
    }
}
