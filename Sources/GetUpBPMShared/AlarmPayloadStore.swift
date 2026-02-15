import Foundation

public final class AlarmPayloadStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private enum Keys {
        static let payload = "getupbpm.alarmPayload"
        static let latestBaseline = "getupbpm.latestBaseline"
    }

    public init(appGroupIdentifier: String) {
        self.defaults = UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    public func savePayload(_ payload: AlarmPayload) throws {
        let data = try encoder.encode(payload)
        defaults.set(data, forKey: Keys.payload)
    }

    public func loadPayload() throws -> AlarmPayload? {
        guard let data = defaults.data(forKey: Keys.payload) else {
            return nil
        }
        return try decoder.decode(AlarmPayload.self, from: data)
    }

    public func saveBaseline(_ baseline: BaselineComputationResult) throws {
        let data = try encoder.encode(baseline)
        defaults.set(data, forKey: Keys.latestBaseline)
    }

    public func loadBaseline() throws -> BaselineComputationResult? {
        guard let data = defaults.data(forKey: Keys.latestBaseline) else {
            return nil
        }
        return try decoder.decode(BaselineComputationResult.self, from: data)
    }
}
