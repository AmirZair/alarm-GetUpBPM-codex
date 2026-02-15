import Foundation
import UserNotifications
import GetUpBPMShared

final class WatchAlarmNotificationScheduler {
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func requestAuthorization() async throws {
        let granted = try await center.requestAuthorization(options: [.alert, .sound])
        guard granted else {
            throw NSError(domain: "GetUpBPMWatch", code: 1, userInfo: [NSLocalizedDescriptionKey: "Watch notification permission denied"])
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

    func scheduleWatchNotification(for payload: AlarmPayload, baseline: BaselineComputationResult) async throws {
        let triggerDate = nextTriggerDate(for: payload.schedule)
        let target = Int(GatingRule.targetHeartRate(
            baselineBPM: baseline.baselineBPM,
            deltaBPM: payload.settings.deltaBPM
        ))

        let content = UNMutableNotificationContent()
        content.title = "GetUpBPM"
        content.body = "Reach \(target) bpm to dismiss alarm."
        content.sound = .default
        content.categoryIdentifier = GetUpBPMConstants.notificationCategoryID
        content.userInfo = [
            "alarmID": payload.schedule.id.uuidString,
            "target": target
        ]

        let triggerComponents = Calendar.current.dateComponents([.hour, .minute], from: triggerDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)

        let identifier = GetUpBPMConstants.notificationIdentifier(for: payload.schedule.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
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
