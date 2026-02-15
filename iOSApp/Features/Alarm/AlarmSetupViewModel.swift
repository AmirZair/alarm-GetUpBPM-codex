import Foundation
import SwiftUI
import GetUpBPMShared

@MainActor
final class AlarmSetupViewModel: ObservableObject {
    @Published var selectedTime = Date()
    @Published var preferRestingHeartRate = true
    @Published var sleepSessionsToUse = 10
    @Published var sleepWindowMinutesPerSession = 0
    @Published var sleepMode: SleepBaselineMode = .nightlyMedians
    @Published var deltaBPM = 10.0
    @Published var emergencyOverrideMinutes = 5
    @Published var latestBaseline: BaselineComputationResult?
    @Published var statusMessage = ""
    @Published var authorizationState = PermissionState.unknown

    enum PermissionState {
        case unknown
        case granted
        case denied
    }

    private let calculator = BaselineCalculator()
    private let healthService: IOSHealthKitService
    private let notificationScheduler: IOSAlarmNotificationScheduler
    private let connectivityService: IOSWatchConnectivityService
    private let payloadStore: AlarmPayloadStore

    init(
        healthService: IOSHealthKitService,
        notificationScheduler: IOSAlarmNotificationScheduler,
        connectivityService: IOSWatchConnectivityService,
        payloadStore: AlarmPayloadStore
    ) {
        self.healthService = healthService
        self.notificationScheduler = notificationScheduler
        self.connectivityService = connectivityService
        self.payloadStore = payloadStore
    }

    func requestPermissions() async {
        do {
            try await healthService.requestAuthorization()
            try await notificationScheduler.requestAuthorization()
            authorizationState = .granted
            statusMessage = "Permissions granted."
        } catch {
            authorizationState = .denied
            statusMessage = "Permission error: \(error.localizedDescription)"
        }
    }

    func saveAlarm() async {
        do {
            let settings = makeBaselineSettings()
            let schedule = makeSchedule()

            let restingHR = try await healthService.fetchLatestRestingHeartRate()
            let sleepSessions = try await healthService.fetchRecentSleepHeartRateSessions(
                maxSessions: settings.sleepSessionsToUse
            )

            guard let baseline = calculator.computeBaseline(
                restingHeartRate: restingHR,
                sleepSessions: sleepSessions,
                settings: settings
            ) else {
                statusMessage = "No baseline available yet. Sleep HR data may be missing."
                return
            }

            let payload = AlarmPayload(schedule: schedule, settings: settings)
            try payloadStore.savePayload(payload)
            try payloadStore.saveBaseline(baseline)

            latestBaseline = baseline

            try await notificationScheduler.scheduleNotification(
                for: payload,
                baseline: baseline
            )
            connectivityService.send(payload: payload, baseline: baseline)

            statusMessage = "Alarm saved for \(formattedTime(from: selectedTime)); baseline \(Int(baseline.baselineBPM)) bpm (\(baseline.source.rawValue))."
        } catch {
            statusMessage = "Failed to save alarm: \(error.localizedDescription)"
        }
    }

    func scheduleDebugAlarmInTwoMinutes() async {
        do {
            let settings = makeBaselineSettings()
            let alarmDate = Date().addingTimeInterval(120)
            let schedule = AlarmSchedule(
                hour: Calendar.current.component(.hour, from: alarmDate),
                minute: Calendar.current.component(.minute, from: alarmDate)
            )

            let restingHR = try await healthService.fetchLatestRestingHeartRate()
            let sleepSessions = try await healthService.fetchRecentSleepHeartRateSessions(
                maxSessions: settings.sleepSessionsToUse
            )

            let baseline = calculator.computeBaseline(
                restingHeartRate: restingHR,
                sleepSessions: sleepSessions,
                settings: settings
            ) ?? BaselineComputationResult(source: .sleepMedian, baselineBPM: 50)

            let payload = AlarmPayload(schedule: schedule, settings: settings)
            try payloadStore.savePayload(payload)
            try payloadStore.saveBaseline(baseline)

            try await notificationScheduler.scheduleNotification(
                for: payload,
                baseline: baseline
            )
            connectivityService.send(payload: payload, baseline: baseline)

            statusMessage = "Debug alarm set for +2 minutes."
        } catch {
            statusMessage = "Failed debug schedule: \(error.localizedDescription)"
        }
    }

    private func makeSchedule() -> AlarmSchedule {
        let components = Calendar.current.dateComponents([.hour, .minute], from: selectedTime)
        return AlarmSchedule(
            hour: components.hour ?? 7,
            minute: components.minute ?? 0,
            isEnabled: true,
            updatedAt: .now
        )
    }

    private func makeBaselineSettings() -> BaselineSettings {
        BaselineSettings(
            preferRestingHeartRate: preferRestingHeartRate,
            sleepSessionsToUse: sleepSessionsToUse,
            sleepWindowMinutesPerSession: sleepWindowMinutesPerSession > 0 ? sleepWindowMinutesPerSession : nil,
            sleepBaselineMode: sleepMode,
            deltaBPM: deltaBPM,
            emergencyOverrideMinutes: emergencyOverrideMinutes
        )
    }

    private func formattedTime(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
