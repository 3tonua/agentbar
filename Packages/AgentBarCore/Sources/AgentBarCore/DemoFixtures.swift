import Foundation

public enum DemoFixtures {
    public static let now = Date(timeIntervalSince1970: 1_788_000_000)

    public static func snapshot() -> HistorySnapshot {
        let sessions = [
            SessionRecord(
                provider: .claude,
                sessionID: "demo-claude-alpha",
                projectPath: "/tmp/agentbar-demo/orchard",
                projectName: "orchard",
                state: .needsApproval,
                startedAt: now.addingTimeInterval(-420),
                lastEventAt: now.addingTimeInterval(-20),
                lastEventID: "demo-1",
                lastSourceEvent: "PermissionRequest",
                lastDetail: nil,
                seen: false
            ),
            SessionRecord(
                provider: .claude,
                sessionID: "demo-claude-beta",
                projectPath: "/tmp/agentbar-demo/orchard",
                projectName: "orchard",
                state: .running,
                startedAt: now.addingTimeInterval(-180),
                lastEventAt: now.addingTimeInterval(-8),
                lastEventID: "demo-2",
                lastSourceEvent: "PreToolUse",
                lastDetail: nil,
                seen: false
            ),
            SessionRecord(
                provider: .grok,
                sessionID: "demo-grok-gamma",
                projectPath: "/tmp/agentbar-demo/harbor",
                projectName: "harbor",
                state: .needsInput,
                startedAt: now.addingTimeInterval(-900),
                lastEventAt: now.addingTimeInterval(-70),
                lastEventID: "demo-3",
                lastSourceEvent: "Stop",
                lastDetail: "Turn complete",
                seen: false
            ),
            SessionRecord(
                provider: .runner,
                sessionID: "demo-runner-delta",
                projectPath: "/tmp/agentbar-demo/mill",
                projectName: "mill",
                state: .failed,
                startedAt: now.addingTimeInterval(-60),
                lastEventAt: now.addingTimeInterval(-12),
                lastEventID: "demo-4",
                lastSourceEvent: "RunnerFail",
                lastDetail: "Exit 1",
                seen: false,
                observationMode: true
            ),
            SessionRecord(
                provider: .codex,
                sessionID: "demo-codex-epsilon",
                projectPath: "/tmp/agentbar-demo/cedar",
                projectName: "cedar",
                state: .finished,
                startedAt: now.addingTimeInterval(-1200),
                lastEventAt: now.addingTimeInterval(-300),
                lastEventID: "demo-5",
                lastSourceEvent: "SessionEnd",
                seen: false
            ),
            SessionRecord(
                provider: .claude,
                sessionID: "demo-claude-zeta",
                projectPath: "/tmp/agentbar-demo/willow",
                projectName: "willow",
                state: .stale,
                startedAt: now.addingTimeInterval(-2400),
                lastEventAt: now.addingTimeInterval(-1800),
                lastEventID: "demo-6",
                lastSourceEvent: "PreToolUse",
                lastDetail: "No events recently",
                seen: false
            ),
        ]
        return HistorySnapshot(sessions: sessions, events: [], seenEventIDs: sessions.map(\.lastEventID))
    }
}
