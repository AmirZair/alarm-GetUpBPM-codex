import Foundation

public protocol WakeEventLogStoring: Sendable {
    func load() async throws -> [WakeEventLog]
    func append(_ log: WakeEventLog) async throws
}

public actor FileWakeEventLogStore: WakeEventLogStoring {
    private let fileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(
        appGroupIdentifier: String? = nil,
        fileName: String = "wake-events.json",
        fallbackDirectory: URL? = nil
    ) {
        let fm = FileManager.default

        if let fallbackDirectory {
            self.fileURL = fallbackDirectory.appendingPathComponent(fileName)
            return
        }

        if let appGroupIdentifier,
           let container = fm.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            self.fileURL = container.appendingPathComponent(fileName)
            return
        }

        self.fileURL = fm.temporaryDirectory.appendingPathComponent(fileName)
    }

    public func load() async throws -> [WakeEventLog] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([WakeEventLog].self, from: data)
    }

    public func append(_ log: WakeEventLog) async throws {
        var current = try await load()
        current.append(log)

        let data = try encoder.encode(current)
        try data.write(to: fileURL, options: .atomic)
    }
}
