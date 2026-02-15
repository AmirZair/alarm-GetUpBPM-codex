import SwiftUI
import GetUpBPMShared

@main
struct GetUpBPMWatchApp: App {
    @StateObject private var viewModel: WakeSessionViewModel

    init() {
        let payloadStore = AlarmPayloadStore(appGroupIdentifier: GetUpBPMConstants.appGroupIdentifier)
        let logStore = FileWakeEventLogStore(appGroupIdentifier: GetUpBPMConstants.appGroupIdentifier)

        _viewModel = StateObject(
            wrappedValue: WakeSessionViewModel(
                liveHeartRateService: WatchLiveHeartRateService(),
                notificationScheduler: WatchAlarmNotificationScheduler(),
                connectivityReceiver: WatchConnectivityReceiver(),
                payloadStore: payloadStore,
                eventLogStore: logStore
            )
        )
    }

    var body: some Scene {
        WindowGroup {
            WakeSessionView(viewModel: viewModel)
        }
    }
}
