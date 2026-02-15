import Foundation
import Testing
@testable import GetUpBPMShared

struct BaselineCalculatorTests {
    private let calculator = BaselineCalculator()

    @Test
    func medianHandlesEvenAndOddCounts() {
        #expect(BaselineCalculator.median([50, 60, 70]) == 60)
        #expect(BaselineCalculator.median([50, 60, 70, 80]) == 65)
        #expect(BaselineCalculator.median([]) == nil)
    }

    @Test
    func prefersRestingHeartRateWhenEnabled() {
        let settings = BaselineSettings(
            preferRestingHeartRate: true,
            sleepSessionsToUse: 10,
            sleepWindowMinutesPerSession: nil,
            sleepBaselineMode: .nightlyMedians,
            deltaBPM: 10,
            emergencyOverrideMinutes: 5
        )

        let result = calculator.computeBaseline(
            restingHeartRate: 52,
            sleepSessions: [sampleSession(dayOffset: -1, values: [45, 48, 50])],
            settings: settings
        )

        #expect(result?.source == .restingHeartRate)
        #expect(result?.baselineBPM == 52)
    }

    @Test
    func fallsBackToSleepMedianWhenRestingHeartRateMissing() {
        let settings = BaselineSettings(
            preferRestingHeartRate: true,
            sleepSessionsToUse: 2,
            sleepWindowMinutesPerSession: nil,
            sleepBaselineMode: .nightlyMedians,
            deltaBPM: 10,
            emergencyOverrideMinutes: 5
        )

        let sessionA = sampleSession(dayOffset: -1, values: [50, 52, 54])
        let sessionB = sampleSession(dayOffset: -2, values: [60, 62, 64])

        let result = calculator.computeBaseline(
            restingHeartRate: nil,
            sleepSessions: [sessionA, sessionB],
            settings: settings
        )

        #expect(result?.source == .sleepMedian)
        #expect(result?.baselineBPM == 57)
    }

    @Test
    func supportsWindowedSleepBaselineFromSessionEnd() {
        var settings = BaselineSettings()
        settings.preferRestingHeartRate = false
        settings.sleepSessionsToUse = 1
        settings.sleepWindowMinutesPerSession = 30

        let endDate = Date(timeIntervalSinceReferenceDate: 100_000)
        let session = SleepSessionHeartRates(
            startDate: endDate.addingTimeInterval(-8 * 60 * 60),
            endDate: endDate,
            samples: [
                TimedHeartRateSample(timestamp: endDate.addingTimeInterval(-60 * 60), bpm: 45),
                TimedHeartRateSample(timestamp: endDate.addingTimeInterval(-20 * 60), bpm: 50),
                TimedHeartRateSample(timestamp: endDate.addingTimeInterval(-10 * 60), bpm: 60)
            ]
        )

        let result = calculator.computeBaseline(
            restingHeartRate: nil,
            sleepSessions: [session],
            settings: settings
        )

        #expect(result?.baselineBPM == 55)
    }

    private func sampleSession(dayOffset: Int, values: [Double]) -> SleepSessionHeartRates {
        let endDate = Calendar.current.date(byAdding: .day, value: dayOffset, to: Date()) ?? Date()
        let startDate = endDate.addingTimeInterval(-7 * 60 * 60)

        let samples = values.enumerated().map { index, bpm in
            TimedHeartRateSample(timestamp: startDate.addingTimeInterval(Double(index) * 600), bpm: bpm)
        }

        return SleepSessionHeartRates(startDate: startDate, endDate: endDate, samples: samples)
    }
}
