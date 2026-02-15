import Foundation
import Testing
@testable import GetUpBPMShared

struct GatingRuleTests {
    @Test
    func gatePassesOnlyAtOrAboveTarget() {
        #expect(
            GatingRule.isSatisfied(
                currentHeartRate: 59,
                baselineBPM: 50,
                deltaBPM: 10
            ) == false
        )

        #expect(
            GatingRule.isSatisfied(
                currentHeartRate: 60,
                baselineBPM: 50,
                deltaBPM: 10
            ) == true
        )
    }

    @Test
    func emergencyOverrideOpensAtConfiguredDuration() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let beforeWindow = start.addingTimeInterval(4 * 60 + 59)
        let atWindow = start.addingTimeInterval(5 * 60)

        #expect(
            GatingRule.emergencyOverrideAvailable(
                alarmStartedAt: start,
                now: beforeWindow,
                emergencyOverrideMinutes: 5
            ) == false
        )

        #expect(
            GatingRule.emergencyOverrideAvailable(
                alarmStartedAt: start,
                now: atWindow,
                emergencyOverrideMinutes: 5
            ) == true
        )
    }
}
