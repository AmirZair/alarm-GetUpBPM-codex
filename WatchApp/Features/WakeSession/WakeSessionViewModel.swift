import Foundation
import SwiftUI
import WatchKit
import GetUpBPMShared

@MainActor
final class WakeSessionViewModel: ObservableObject {
    enum AlarmState {
        case idle
        case ringing
        case dismissed
    }

    @Published var alarmState: AlarmState = .idle
    @Published var payload: AlarmPayload?
    @Published var baseline: BaselineComputationResult?
    @Published var currentHeartRate: Double = 0
    @Published var maxHeartRate: Double = 0
    @Published var statusText = "Waiting for alarm sync from iPhone."

    private let liveHeartRateService: WatchLiveHeartRateService
    private let notificationScheduler: WatchAlarmNotificationScheduler
    private let connectivityReceiver: WatchConnectivityReceiver
    private let payloadStore: AlarmPayloadStore
    private let eventLogStore: FileWakeEventLogStore

    private var hapticTimer: Timer?
    private var alarmStartedAt: Date?

    init(
        liveHeartRateService: WatchLiveHeartRateService,
        notificationScheduler: WatchAlarmNotificationScheduler,
        connectivityReceiver: WatchConnectivityReceiver,
        payloadStore: AlarmPayloadStore,
        eventLogStore: FileWakeEventLogStore
    ) {
        self.liveHeartRateService = liveHeartRateService
        self.notificationScheduler = notificationScheduler
        self.connectivityReceiver = connectivityReceiver
        self.payloadStore = payloadStore
        self.eventLogStore = eventLogStore

        liveHeartRateService.onHeartRateUpdate = { [weak self] bpm in
            Task { @MainActor [weak self] in
                self?.handleHeartRateUpdate(bpm)
            }
        }

        connectivityReceiver.onPayloadReceived = { [weak self] payload, baseline in
            Task { @MainActor [weak self] in
                await self?.applyIncoming(payload: payload, baseline: baseline)
            }
        }
    }

    var targetHeartRate: Double {
        guard let baseline, let payload else {
            return 0
        }
        return GatingRule.targetHeartRate(
            baselineBPM: baseline.baselineBPM,
            deltaBPM: payload.settings.deltaBPM
        )
    }

    var emergencyOverrideAvailable: Bool {
        guard let payload,
              let alarmStartedAt else {
            return false
        }

        return GatingRule.emergencyOverrideAvailable(
            alarmStartedAt: alarmStartedAt,
            now: Date(),
            emergencyOverrideMinutes: payload.settings.emergencyOverrideMinutes
        )
    }

    func bootstrap() async {
        do {
            try await notificationScheduler.requestAuthorization()
            try await liveHeartRateService.requestAuthorization()

            if let savedPayload = try payloadStore.loadPayload() {
                payload = savedPayload
            }
            if let savedBaseline = try payloadStore.loadBaseline() {
                baseline = savedBaseline
            }

            statusText = payload == nil
                ? "Waiting for alarm sync from iPhone."
                : "Alarm loaded."

            try await scheduleWatchAlarmIfPossible()
        } catch {
            statusText = "Bootstrap error: \(error.localizedDescription)"
        }
    }

    func activateAlarmIfDue() async {
        guard alarmState == .idle,
              let payload else {
            return
        }

        let fireDate = nextTriggerDate(for: payload.schedule)
        let delta = Date().timeIntervalSince(fireDate)

        if delta >= 0, delta < 10 * 60 {
            await startWakeSession()
        }
    }

    func startWakeSession() async {
        guard alarmState != .ringing else {
            return
        }

        if baseline == nil {
            baseline = (try? payloadStore.loadBaseline()) ?? BaselineComputationResult(source: .sleepMedian, baselineBPM: 50)
        }

        alarmState = .ringing
        alarmStartedAt = Date()
        maxHeartRate = currentHeartRate
        statusText = "Alarm ringing. Raise your heart rate to stop."

        startHapticsLoop()

        do {
            try await liveHeartRateService.startWorkoutStreaming()
        } catch {
            statusText = "Could not start HR stream: \(error.localizedDescription)"
        }
    }

    func stopIfAllowed() async {
        guard alarmState == .ringing else {
            return
        }

        guard emergencyOverrideAvailable else {
            statusText = "Emergency stop available in \(remainingOverrideSeconds())s"
            return
        }

        await dismissAlarm(usedEmergencyOverride: true)
    }

    private func applyIncoming(payload: AlarmPayload, baseline: BaselineComputationResult?) async {
        self.payload = payload
        if let baseline {
            self.baseline = baseline
        }

        do {
            try payloadStore.savePayload(payload)
            if let baseline {
                try payloadStore.saveBaseline(baseline)
            }
            try await scheduleWatchAlarmIfPossible()
            statusText = "Alarm synced from iPhone."
        } catch {
            statusText = "Sync save error: \(error.localizedDescription)"
        }
    }

    private func scheduleWatchAlarmIfPossible() async throws {
        guard let payload,
              let baseline else {
            return
        }
        try await notificationScheduler.scheduleWatchNotification(for: payload, baseline: baseline)
    }

    private func handleHeartRateUpdate(_ bpm: Double) {
        currentHeartRate = bpm
        maxHeartRate = max(maxHeartRate, bpm)

        guard alarmState == .ringing,
              let baseline,
              let payload else {
            return
        }

        let passed = GatingRule.isSatisfied(
            currentHeartRate: bpm,
            baselineBPM: baseline.baselineBPM,
            deltaBPM: payload.settings.deltaBPM
        )

        if passed {
            Task {
                await dismissAlarm(usedEmergencyOverride: false)
            }
        }
    }

    private func dismissAlarm(usedEmergencyOverride: Bool) async {
        hapticTimer?.invalidate()
        hapticTimer = nil

        await liveHeartRateService.stopWorkoutStreaming()

        defer {
            alarmState = .dismissed
            statusText = usedEmergencyOverride
                ? "Alarm stopped by emergency override."
                : "Alarm dismissed by HR threshold."
        }

        guard let payload,
              let baseline,
              let alarmStartedAt else {
            return
        }

        let log = WakeEventLog(
            alarmID: payload.schedule.id,
            alarmStartedAt: alarmStartedAt,
            dismissedAt: Date(),
            baselineSource: baseline.source,
            baselineBPM: baseline.baselineBPM,
            targetBPM: targetHeartRate,
            maxObservedBPM: maxHeartRate,
            usedEmergencyOverride: usedEmergencyOverride
        )

        try? await eventLogStore.append(log)
    }

    private func startHapticsLoop() {
        hapticTimer?.invalidate()
        hapticTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            WKInterfaceDevice.current().play(.notification)
        }
        WKInterfaceDevice.current().play(.notification)
    }

    private func remainingOverrideSeconds() -> Int {
        guard let payload,
              let startedAt else {
            return 0
        }

        let total = payload.settings.emergencyOverrideMinutes * 60
        let elapsed = Int(Date().timeIntervalSince(startedAt))
        return max(0, total - elapsed)
    }

    private var startedAt: Date? {
        alarmStartedAt
    }

    private func nextTriggerDate(for schedule: AlarmSchedule) -> Date {
        let now = Date()
        var components = Calendar.current.dateComponents([.year, .month, .day], from: now)
        components.hour = schedule.hour
        components.minute = schedule.minute

        let todayCandidate = Calendar.current.date(from: components) ?? now
        if todayCandidate > now {
            return todayCandidate
        }

        return Calendar.current.date(byAdding: .day, value: 1, to: todayCandidate) ?? todayCandidate
    }
}
