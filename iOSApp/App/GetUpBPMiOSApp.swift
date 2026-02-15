import SwiftUI
import GetUpBPMShared

@main
struct GetUpBPMiOSApp: App {
    @StateObject private var viewModel: AlarmSetupViewModel

    init() {
        let healthService = IOSHealthKitService()
        let notificationScheduler = IOSAlarmNotificationScheduler()
        let connectivity = IOSWatchConnectivityService()
        let payloadStore = AlarmPayloadStore(appGroupIdentifier: GetUpBPMConstants.appGroupIdentifier)

        _viewModel = StateObject(
            wrappedValue: AlarmSetupViewModel(
                healthService: healthService,
                notificationScheduler: notificationScheduler,
                connectivityService: connectivity,
                payloadStore: payloadStore
            )
        )
    }

    var body: some Scene {
        WindowGroup {
            AlarmSetupView(viewModel: viewModel)
        }
    }
}
