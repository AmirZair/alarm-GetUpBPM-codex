import Foundation
import WatchConnectivity
import GetUpBPMShared

final class WatchConnectivityReceiver: NSObject, WCSessionDelegate {
    private let session: WCSession?
    private let decoder = JSONDecoder()

    var onPayloadReceived: ((AlarmPayload, BaselineComputationResult?) -> Void)?

    override init() {
        if WCSession.isSupported() {
            session = WCSession.default
        } else {
            session = nil
        }

        super.init()
        session?.delegate = self
        session?.activate()
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handle(message: applicationContext)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handle(message: userInfo)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(message: message)
    }

    private func handle(message: [String: Any]) {
        guard let payloadData = message["payload"] as? Data,
              let payload = try? decoder.decode(AlarmPayload.self, from: payloadData) else {
            return
        }

        let baseline: BaselineComputationResult?
        if let baselineData = message["baseline"] as? Data {
            baseline = try? decoder.decode(BaselineComputationResult.self, from: baselineData)
        } else {
            baseline = nil
        }

        onPayloadReceived?(payload, baseline)
    }
}
