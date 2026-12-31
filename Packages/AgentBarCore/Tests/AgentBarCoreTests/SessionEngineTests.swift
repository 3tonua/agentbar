import Foundation
import Testing
@testable import AgentBarCore

struct SessionEngineTests {
    @Test func twoSessionsInOneProjectStayDistinct() async throws {
        let engine = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 1000)))
        let first = try payload(session: "sess-a", event: "SessionStart", cwd: "/tmp/orchard")
        let second = try payload(session: "sess-b", event: "SessionStart", cwd: "/tmp/orchard")
        _ = try await engine.ingestHook(first, provider: .claude)
        _ = try await engine.ingestHook(second, provider: .claude)
        let sessions = await engine.orderedSessions()
        #expect(sessions.count == 2)
        #expect(Set(sessions.map(\.sessionID)) == ["sess-a", "sess-b"])
        #expect(Set(sessions.map(\.projectName)) == ["orchard"])
    }

    @Test func failureInOneSessionDoesNotChangeTheOther() async throws {
        let clock = FixedClock(Date(timeIntervalSince1970: 2000))
        let engine = SessionEngine(clock: clock)
        _ = try await engine.ingestHook(try payload(session: "sess-a", event: "SessionStart"), provider: .claude)
        _ = try await engine.ingestHook(try payload(session: "sess-b", event: "SessionStart"), provider: .claude)
        _ = try await engine.ingestHook(try payload(session: "sess-a", event: "StopFailure", extra: ["error": "server_error"]), provider: .claude)
        let sessions = Dictionary(uniqueKeysWithValues: await engine.orderedSessions().map { ($0.sessionID, $0) })
        #expect(sessions["sess-a"]?.state == .failed)
        #expect(sessions["sess-b"]?.state == .running)
    }

    @Test func duplicateDeliveryDoesNotNotifyTwice() async throws {
        let engine = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 3000)))
        let start = try payload(session: "sess-a", event: "SessionStart", timestamp: "2026-12-31T10:00:00Z")
        let stop = try payload(session: "sess-a", event: "Stop", timestamp: "2026-12-31T10:01:00Z")
        _ = try await engine.ingestHook(start, provider: .claude)
        let first = try await engine.ingestHook(stop, provider: .claude)
        let second = try await engine.ingestHook(stop, provider: .claude)
        #expect(first.shouldNotify)
        #expect(second.duplicate)
        #expect(!second.shouldNotify)
    }

    @Test func historyRestoreDoesNotRenotify() async throws {
        let engine = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 4000)))
        _ = try await engine.ingestHook(try payload(session: "sess-a", event: "SessionStart", timestamp: "2026-12-31T10:00:00Z"), provider: .claude)
        let finished = try await engine.ingestHook(
            try payload(session: "sess-a", event: "SessionEnd", timestamp: "2026-12-31T10:02:00Z"),
            provider: .claude
        )
        #expect(finished.shouldNotify)
        let snapshot = await engine.snapshot()
        let restored = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 4000)), snapshot: snapshot)
        let replay = try await restored.ingestHook(
            try payload(session: "sess-a", event: "SessionEnd", timestamp: "2026-12-31T10:02:00Z"),
            provider: .claude
        )
        #expect(replay.duplicate)
        #expect(!replay.shouldNotify)
        #expect(NotificationPolicy.shouldNotify(previous: .finished, current: .finished, lastNotified: .finished, restored: true) == false)
    }

    @Test func lateEventDoesNotRewindState() async throws {
        let engine = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 5000)))
        _ = try await engine.ingestHook(
            try payload(session: "sess-a", event: "PermissionRequest", timestamp: "2026-12-31T10:05:00Z"),
            provider: .claude
        )
        let late = try await engine.ingestHook(
            try payload(session: "sess-a", event: "PreToolUse", timestamp: "2026-12-31T10:01:00Z"),
            provider: .claude
        )
        #expect(late.late)
        let session = await engine.orderedSessions().first
        #expect(session?.state == .needsApproval)
    }

    @Test func staleAfterSilence() async throws {
        let start = Date(timeIntervalSince1970: 10_000)
        let engine = SessionEngine(
            configuration: EngineConfiguration(staleAfter: 30),
            clock: FixedClock(start)
        )
        _ = try await engine.ingestHook(
            try payload(session: "sess-a", event: "SessionStart", timestamp: iso(start)),
            provider: .claude
        )
        let later = SessionEngine(
            configuration: EngineConfiguration(staleAfter: 30),
            clock: FixedClock(start.addingTimeInterval(45)),
            snapshot: await engine.snapshot()
        )
        await later.refreshStale()
        #expect(await later.orderedSessions().first?.state == .stale)
    }

    @Test func markSeenClearsFinishedAttention() async throws {
        let engine = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 6000)))
        _ = try await engine.ingestHook(try payload(session: "sess-a", event: "SessionEnd"), provider: .claude)
        var session = await engine.orderedSessions().first!
        #expect(session.needsAttention)
        await engine.markSeen(sessionID: session.id)
        session = await engine.orderedSessions().first!
        #expect(!session.needsAttention)
        #expect(session.state == .finished)
    }

    @Test func claimedStatusesCanBeProduced() async throws {
        let engine = SessionEngine(clock: FixedClock(Date(timeIntervalSince1970: 7000)))
        let cases: [(String, String, SessionState)] = [
            ("run", "SessionStart", .running),
            ("approve", "PermissionRequest", .needsApproval),
            ("input", "Stop", .needsInput),
            ("done", "SessionEnd", .finished),
            ("fail", "StopFailure", .failed),
            ("odd", "FileChanged", .unknown),
        ]
        for (session, event, _) in cases {
            _ = try await engine.ingestHook(try payload(session: session, event: event), provider: .claude)
        }
        let staleEngine = SessionEngine(
            configuration: EngineConfiguration(staleAfter: 1),
            clock: FixedClock(Date(timeIntervalSince1970: 8000)),
            snapshot: await engine.snapshot()
        )
        await staleEngine.refreshStale()
        let states = Set(await staleEngine.orderedSessions().map(\.state))
        #expect(states.contains(.needsApproval))
        #expect(states.contains(.needsInput))
        #expect(states.contains(.finished))
        #expect(states.contains(.failed))
        #expect(states.contains(.unknown))
        #expect(states.contains(.stale))
    }

    @Test func notificationBodyHidesTaskTextAndNames() {
        let session = SessionRecord(
            provider: .claude,
            sessionID: "sess-a",
            projectPath: "/tmp/orchard",
            projectName: "orchard",
            state: .needsApproval,
            startedAt: Date(),
            lastEventAt: Date(),
            lastEventID: "e1",
            lastSourceEvent: "PermissionRequest",
            lastDetail: "SECRET_COMMAND_SHOULD_NEVER_BE_STORED"
        )
        let hidden = NotificationPolicy.notificationBody(session: session, hideNames: true, hideDetails: true)
        #expect(!hidden.body.contains("orchard"))
        #expect(!hidden.body.contains("SECRET"))
        let named = NotificationPolicy.notificationBody(session: session, hideNames: false, hideDetails: false)
        #expect(named.body.contains("orchard"))
        #expect(!named.body.contains("SECRET"))
    }

    private func payload(
        session: String,
        event: String,
        cwd: String = "/tmp/orchard",
        timestamp: String? = nil,
        extra: [String: String] = [:]
    ) throws -> Data {
        var object: [String: Any] = [
            "session_id": session,
            "cwd": cwd,
            "hook_event_name": event,
            "transcript_path": "/tmp/secret-transcript.jsonl",
            "tool_input": ["command": "SECRET_COMMAND_SHOULD_NEVER_BE_STORED"],
        ]
        if let timestamp {
            object["timestamp"] = timestamp
        }
        for (key, value) in extra {
            object[key] = value
        }
        return try JSONSerialization.data(withJSONObject: object)
    }

    private func iso(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }
}
