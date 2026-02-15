import Foundation

public struct BaselineCalculator: Sendable {
    public init() {}

    public func computeBaseline(
        restingHeartRate: Double?,
        sleepSessions: [SleepSessionHeartRates],
        settings: BaselineSettings
    ) -> BaselineComputationResult? {
        if settings.preferRestingHeartRate,
           let restingHeartRate,
           restingHeartRate > 0 {
            return BaselineComputationResult(
                source: .restingHeartRate,
                baselineBPM: restingHeartRate
            )
        }

        guard let sleepMedian = computeSleepBaseline(
            sessions: sleepSessions,
            sessionsToUse: settings.sleepSessionsToUse,
            windowMinutesPerSession: settings.sleepWindowMinutesPerSession,
            mode: settings.sleepBaselineMode
        ) else {
            return nil
        }

        return BaselineComputationResult(
            source: .sleepMedian,
            baselineBPM: sleepMedian
        )
    }

    public func computeSleepBaseline(
        sessions: [SleepSessionHeartRates],
        sessionsToUse: Int,
        windowMinutesPerSession: Int?,
        mode: SleepBaselineMode
    ) -> Double? {
        let selectedSessions = Array(
            sessions
                .sorted(by: { $0.endDate > $1.endDate })
                .prefix(max(1, sessionsToUse))
        )

        guard !selectedSessions.isEmpty else {
            return nil
        }

        switch mode {
        case .allSamplesMedian:
            let allSamples = selectedSessions.flatMap { session in
                samplesInWindow(
                    samples: session.samples,
                    sessionEndDate: session.endDate,
                    windowMinutes: windowMinutesPerSession
                )
            }
            return Self.median(allSamples)

        case .nightlyMedians:
            let nightlyMedians = selectedSessions.compactMap { session -> Double? in
                let samples = samplesInWindow(
                    samples: session.samples,
                    sessionEndDate: session.endDate,
                    windowMinutes: windowMinutesPerSession
                )
                return Self.median(samples)
            }
            return Self.median(nightlyMedians)
        }
    }

    private func samplesInWindow(
        samples: [TimedHeartRateSample],
        sessionEndDate: Date,
        windowMinutes: Int?
    ) -> [Double] {
        guard let windowMinutes,
              windowMinutes > 0 else {
            return samples.map(\.bpm)
        }

        let cutoff = sessionEndDate.addingTimeInterval(-Double(windowMinutes) * 60)
        return samples
            .filter { $0.timestamp >= cutoff && $0.timestamp <= sessionEndDate }
            .map(\.bpm)
    }

    public static func median(_ values: [Double]) -> Double? {
        let sorted = values.sorted()
        guard !sorted.isEmpty else {
            return nil
        }

        let middle = sorted.count / 2
        if sorted.count.isMultiple(of: 2) {
            return (sorted[middle - 1] + sorted[middle]) / 2
        }
        return sorted[middle]
    }
}
