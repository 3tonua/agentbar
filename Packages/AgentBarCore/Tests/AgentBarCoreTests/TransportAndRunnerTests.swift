import Foundation
import Testing
@testable import AgentBarCore

struct TransportAndRunnerTests {
    @Test func inboxRoundTripKeepsOnlySafeFields() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AgentBarTransport-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try SupportPaths.prepare(directory)

        let raw = Data(#"{"session_id":"sess-a","cwd":"/tmp/orchard","hook_event_name":"SessionStart","tool_input":{"command":"SECRET"}}"#.utf8)
        let sanitized = try HookSanitizer.sanitize(data: raw, provider: .claude, now: Date())
        let envelope = try HookSanitizer.envelopeData(from: sanitized)
        try EventTransport.send(data: envelope, provider: .claude, supportDirectory: directory)

        let inbox = SupportPaths.inboxURL(in: directory)
        let files = try FileManager.default.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil)
        #expect(files.count == 1)
        let stored = try Data(contentsOf: files[0])
        let text = String(decoding: stored, as: UTF8.self)
        #expect(!text.contains("SECRET"))
        let incoming = try EventTransport.unwrap(stored)
        #expect(incoming.provider == .claude)
        let hook = try HookSanitizer.sanitize(data: incoming.data, provider: incoming.provider, now: Date())
        #expect(hook.sessionID == "sess-a")
    }

    @Test func runnerDoesNotNeedToPersistCommand() {
        let report = CLIRunner.run(
            executable: URL(fileURLWithPath: "/usr/bin/true"),
            arguments: [],
            projectPath: "/tmp",
            sessionID: "runner-1"
        )
        #expect(report.exitCode == 0)
        let event = CLIRunner.finishEvent(report: report)
        #expect(event.kind == .sessionEnded)
        #expect(event.detail == "Exit 0")
        let encoded = try! JSONEncoder().encode(event)
        let text = String(decoding: encoded, as: UTF8.self)
        #expect(!text.contains("/usr/bin/true"))
    }

    @Test func runnerFailureIsIsolated() {
        let report = CLIRunner.run(
            executable: URL(fileURLWithPath: "/usr/bin/false"),
            arguments: [],
            projectPath: "/tmp",
            sessionID: "runner-2"
        )
        #expect(report.exitCode != 0)
        #expect(CLIRunner.finishEvent(report: report).kind == .failed)
    }

    @Test func historyStoreRoundTrip() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AgentBarHistory-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = HistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        let fixture = DemoFixtures.snapshot(now: Date(timeIntervalSince1970: 1_788_000_000))
        try store.save(fixture)
        let loaded = try store.load()
        #expect(loaded.sessions.count == fixture.sessions.count)
        try store.clear()
        #expect(try store.load().sessions.isEmpty)
    }

    @Test func demoSnapshotHasAttentionAndRunning() {
        let sessions = DemoFixtures.snapshot(now: Date(timeIntervalSince1970: 1_788_000_000)).sessions
        #expect(sessions.contains { $0.state == .needsApproval })
        #expect(sessions.contains { $0.state == .running })
        #expect(sessions.contains { $0.observationMode })
        #expect(Set(sessions.filter { $0.projectName == "orchard" }.map(\.sessionID)).count == 2)
    }
}
