import Foundation
import WatchConnectivity
import GetUpBPMShared

final class IOSWatchConnectivityService: NSObject, WCSessionDelegate {
    private let session: WCSession?
    private let encoder = JSONEncoder()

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

    func send(payload: AlarmPayload, baseline: BaselineComputationResult?) {
        guard let session else {
            return
        }

        do {
            var context: [String: Any] = [
                "payload": try encoder.encode(payload)
            ]

            if let baseline {
                context["baseline"] = try encoder.encode(baseline)
            }

            try session.updateApplicationContext(context)
            session.transferUserInfo(context)

            if session.isReachable {
                session.sendMessage(context, replyHandler: nil, errorHandler: nil)
            }
        } catch {
            // Best effort sync; local app group store remains source of truth.
        }
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
    }

    func sessionDidBecomeInactive(_ session: WCSession) {
    }

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
}
