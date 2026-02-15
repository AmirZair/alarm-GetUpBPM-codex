import Foundation
import UserNotifications
import GetUpBPMShared

final class IOSAlarmNotificationScheduler {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func requestAuthorization() async throws {
        let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        guard granted else {
            throw NSError(domain: "GetUpBPM", code: 1, userInfo: [NSLocalizedDescriptionKey: "Notification permission denied"])
        }

        let stopAction = UNNotificationAction(
            identifier: GetUpBPMConstants.notificationStopActionID,
            title: "I'm Awake",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: GetUpBPMConstants.notificationCategoryID,
            actions: [stopAction],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([category])
    }

    func scheduleNotification(
        for payload: AlarmPayload,
        baseline: BaselineComputationResult
    ) async throws {
        let triggerDate = nextTriggerDate(for: payload.schedule)
        let target = Int(GatingRule.targetHeartRate(
            baselineBPM: baseline.baselineBPM,
            deltaBPM: payload.settings.deltaBPM
        ))

        let content = UNMutableNotificationContent()
        content.title = "GetUpBPM Alarm"
        content.body = "Raise heart rate to \(target) bpm to dismiss."
        content.sound = .default
        content.categoryIdentifier = GetUpBPMConstants.notificationCategoryID
        content.userInfo = [
            "alarmID": payload.schedule.id.uuidString,
            "baseline": baseline.baselineBPM,
            "delta": payload.settings.deltaBPM,
            "target": target
        ]

        if #available(iOS 15.0, *) {
            content.interruptionLevel = .timeSensitive
        }

        let triggerComponents = Calendar.current.dateComponents(
            [.hour, .minute],
            from: triggerDate
        )

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: triggerComponents,
            repeats: false
        )

        let identifier = GetUpBPMConstants.notificationIdentifier(for: payload.schedule.id)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        try await center.add(request)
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
