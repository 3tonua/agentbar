import Foundation

public enum EventMapping {
    public static func event(from hook: SanitizedHook) -> AgentEvent {
        let kind = kind(for: hook)
        let sessionID = composedSessionID(hook)
        let projectName = projectName(from: hook.projectPath)
        let eventID = makeEventID(hook: hook, sessionID: sessionID, kind: kind)
        let safeLink = safeFileLink(hook.projectPath)
        return AgentEvent(
            provider: hook.provider,
            sessionID: sessionID,
            project: projectName,
            kind: kind,
            eventID: eventID,
            timestamp: hook.timestamp,
            safeLink: safeLink,
            sourceEvent: hook.sourceEvent,
            detail: detail(for: hook, kind: kind)
        )
    }

    public static func kind(for hook: SanitizedHook) -> EventKind {
        switch hook.provider {
        case .claude, .codex:
            return claudeLikeKind(hook)
        case .grok:
            return grokKind(hook)
        case .runner:
            return runnerKind(hook.sourceEvent)
        }
    }

    public static func state(for kind: EventKind) -> SessionState {
        switch kind {
        case .sessionStarted, .running, .turnCompleted:
            .running
        case .needsApproval:
            .needsApproval
        case .needsInput:
            .needsInput
        case .sessionEnded:
            .finished
        case .failed:
            .failed
        case .unknown:
            .unknown
        }
    }

    public static func projectName(from path: String) -> String {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Unknown project" }
        return URL(fileURLWithPath: trimmed).lastPathComponent
    }

    public static func safeFileLink(_ path: String) -> String? {
        guard path.hasPrefix("/"), !path.contains("\0") else { return nil }
        return URL(fileURLWithPath: path).absoluteString
    }

    private static func composedSessionID(_ hook: SanitizedHook) -> String {
        if let agentID = hook.agentID, !agentID.isEmpty {
            return "\(hook.sessionID).\(agentID)"
        }
        return hook.sessionID
    }

    private static func makeEventID(hook: SanitizedHook, sessionID: String, kind: EventKind) -> String {
        let stamp = Int(hook.timestamp.timeIntervalSince1970 * 1000)
        let extra = hook.notificationType ?? hook.reason ?? hook.errorType ?? ""
        return "\(hook.provider.rawValue)|\(sessionID)|\(hook.sourceEvent)|\(kind.rawValue)|\(extra)|\(stamp)"
    }

    private static func claudeLikeKind(_ hook: SanitizedHook) -> EventKind {
        switch hook.sourceEvent {
        case "SessionStart":
            return .sessionStarted
        case "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
             "SubagentStart", "SubagentStop":
            return .running
        case "PermissionRequest":
            return .needsApproval
        case "Notification":
            return notificationKind(hook.notificationType)
        case "Elicitation":
            return .needsInput
        case "Stop":
            return .needsInput
        case "Interrupt", "StopCancelled":
            return .needsInput
        case "StopFailure":
            return .failed
        case "SessionEnd":
            return .sessionEnded
        case "PermissionDenied":
            return .running
        default:
            return .unknown
        }
    }

    private static func grokKind(_ hook: SanitizedHook) -> EventKind {
        switch hook.sourceEvent {
        case "SessionStart":
            return .sessionStarted
        case "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
             "SubagentStart", "SubagentStop", "PermissionDenied":
            return .running
        case "Notification":
            return notificationKind(hook.notificationType)
        case "Stop":
            return .needsInput
        case "StopCancelled", "Interrupt":
            return .needsInput
        case "StopFailure":
            return .failed
        case "SessionEnd":
            return .sessionEnded
        default:
            return .unknown
        }
    }

    private static func notificationKind(_ type: String?) -> EventKind {
        switch type {
        case "permission_prompt":
            return .needsApproval
        case "idle_prompt", "agent_needs_input", "elicitation_dialog", "elicitation_url_dialog":
            return .needsInput
        case "agent_completed", "task_complete":
            return .unknown
        case .none:
            return .unknown
        default:
            return .unknown
        }
    }

    private static func runnerKind(_ sourceEvent: String) -> EventKind {
        switch sourceEvent {
        case "RunnerStart":
            return .sessionStarted
        case "RunnerFinish":
            return .sessionEnded
        case "RunnerFail":
            return .failed
        default:
            return .unknown
        }
    }

    private static func detail(for hook: SanitizedHook, kind: EventKind) -> String? {
        if hook.sourceEvent == "PostToolUse" || hook.sourceEvent == "PostToolUseFailure" {
            return "Tool call ended"
        }
        if hook.sourceEvent == "Stop" {
            return "Turn complete"
        }
        if hook.sourceEvent == "StopFailure" {
            return hook.errorType.map { "Error: \($0)" } ?? "Turn failed"
        }
        if kind == .unknown {
            return "Unsupported status"
        }
        return nil
    }
}
