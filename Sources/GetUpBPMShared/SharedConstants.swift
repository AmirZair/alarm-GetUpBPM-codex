import Foundation

public enum GetUpBPMConstants {
    public static let appGroupIdentifier = "group.com.example.getupbpm"
    public static let notificationCategoryID = "GETUPBPM_ALARM"
    public static let notificationStopActionID = "GETUPBPM_STOP"
    public static let watchWakePath = "getupbpm/wake"

    public static func notificationIdentifier(for alarmID: UUID) -> String {
        "getupbpm.alarm.\(alarmID.uuidString)"
    }
}
