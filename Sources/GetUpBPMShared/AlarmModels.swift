import Foundation

public enum BaselineSource: String, Codable, CaseIterable, Sendable {
    case restingHeartRate
    case sleepMedian
}

public enum SleepBaselineMode: String, Codable, CaseIterable, Sendable {
    case nightlyMedians
    case allSamplesMedian
}

public struct BaselineSettings: Codable, Equatable, Sendable {
    public var preferRestingHeartRate: Bool
    public var sleepSessionsToUse: Int
    public var sleepWindowMinutesPerSession: Int?
    public var sleepBaselineMode: SleepBaselineMode
    public var deltaBPM: Double
    public var emergencyOverrideMinutes: Int

    public init(
        preferRestingHeartRate: Bool = true,
        sleepSessionsToUse: Int = 10,
        sleepWindowMinutesPerSession: Int? = nil,
        sleepBaselineMode: SleepBaselineMode = .nightlyMedians,
        deltaBPM: Double = 10,
        emergencyOverrideMinutes: Int = 5
    ) {
        self.preferRestingHeartRate = preferRestingHeartRate
        self.sleepSessionsToUse = sleepSessionsToUse
        self.sleepWindowMinutesPerSession = sleepWindowMinutesPerSession
        self.sleepBaselineMode = sleepBaselineMode
        self.deltaBPM = deltaBPM
        self.emergencyOverrideMinutes = emergencyOverrideMinutes
    }
}

public struct AlarmSchedule: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var hour: Int
    public var minute: Int
    public var isEnabled: Bool
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        hour: Int,
        minute: Int,
        isEnabled: Bool = true,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.isEnabled = isEnabled
        self.updatedAt = updatedAt
    }
}

public struct TimedHeartRateSample: Codable, Equatable, Sendable {
    public var timestamp: Date
    public var bpm: Double

    public init(timestamp: Date, bpm: Double) {
        self.timestamp = timestamp
        self.bpm = bpm
    }
}

public struct SleepSessionHeartRates: Codable, Equatable, Sendable {
    public var startDate: Date
    public var endDate: Date
    public var samples: [TimedHeartRateSample]

    public init(startDate: Date, endDate: Date, samples: [TimedHeartRateSample]) {
        self.startDate = startDate
        self.endDate = endDate
        self.samples = samples
    }
}

public struct BaselineComputationResult: Codable, Equatable, Sendable {
    public var source: BaselineSource
    public var baselineBPM: Double
    public var computedAt: Date

    public init(source: BaselineSource, baselineBPM: Double, computedAt: Date = .now) {
        self.source = source
        self.baselineBPM = baselineBPM
        self.computedAt = computedAt
    }
}

public struct WakeEventLog: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var alarmID: UUID
    public var alarmStartedAt: Date
    public var dismissedAt: Date
    public var baselineSource: BaselineSource
    public var baselineBPM: Double
    public var targetBPM: Double
    public var maxObservedBPM: Double
    public var usedEmergencyOverride: Bool

    public init(
        id: UUID = UUID(),
        alarmID: UUID,
        alarmStartedAt: Date,
        dismissedAt: Date,
        baselineSource: BaselineSource,
        baselineBPM: Double,
        targetBPM: Double,
        maxObservedBPM: Double,
        usedEmergencyOverride: Bool
    ) {
        self.id = id
        self.alarmID = alarmID
        self.alarmStartedAt = alarmStartedAt
        self.dismissedAt = dismissedAt
        self.baselineSource = baselineSource
        self.baselineBPM = baselineBPM
        self.targetBPM = targetBPM
        self.maxObservedBPM = maxObservedBPM
        self.usedEmergencyOverride = usedEmergencyOverride
    }

    public var timeToDismissSeconds: TimeInterval {
        dismissedAt.timeIntervalSince(alarmStartedAt)
    }
}

public struct AlarmPayload: Codable, Equatable, Sendable {
    public var schedule: AlarmSchedule
    public var settings: BaselineSettings

    public init(schedule: AlarmSchedule, settings: BaselineSettings) {
        self.schedule = schedule
        self.settings = settings
    }
}
