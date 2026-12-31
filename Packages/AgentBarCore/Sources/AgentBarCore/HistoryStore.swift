import Foundation

public struct HistoryStore: Sendable {
    public var fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public func load() throws -> HistorySnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return HistorySnapshot()
        }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(HistorySnapshot.self, from: data)
    }

    public func save(_ snapshot: HistorySnapshot) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o700],
            ofItemAtPath: directory.path
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: fileURL.path
        )
    }

    public func clear() throws {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
        }
    }
}

public enum SupportPaths {
    public static func realSupportDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("AgentBar", isDirectory: true)
    }

    public static func demoSupportDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("AgentBarDemo-\(UUID().uuidString)", isDirectory: true)
    }

    public static func prepare(_ directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o700],
            ofItemAtPath: directory.path
        )
        let inbox = directory.appendingPathComponent("inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o700],
            ofItemAtPath: inbox.path
        )
    }

    public static func historyURL(in directory: URL) -> URL {
        directory.appendingPathComponent("history.json")
    }

    public static func socketURL(in directory: URL) -> URL {
        directory.appendingPathComponent("agentbar.sock")
    }

    public static func inboxURL(in directory: URL) -> URL {
        directory.appendingPathComponent("inbox", isDirectory: true)
    }
}
