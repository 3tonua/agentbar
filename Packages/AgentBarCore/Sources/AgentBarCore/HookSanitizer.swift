import Foundation

public struct SanitizedHook: Sendable, Hashable {
    public var provider: ProviderID
    public var sessionID: String
    public var projectPath: String
    public var sourceEvent: String
    public var notificationType: String?
    public var reason: String?
    public var errorType: String?
    public var timestamp: Date
    public var agentID: String?

    public init(
        provider: ProviderID,
        sessionID: String,
        projectPath: String,
        sourceEvent: String,
        notificationType: String? = nil,
        reason: String? = nil,
        errorType: String? = nil,
        timestamp: Date,
        agentID: String? = nil
    ) {
        self.provider = provider
        self.sessionID = sessionID
        self.projectPath = projectPath
        self.sourceEvent = sourceEvent
        self.notificationType = notificationType
        self.reason = reason
        self.errorType = errorType
        self.timestamp = timestamp
        self.agentID = agentID
    }
}

public enum HookSanitizer {
    public static let maxPayloadBytes = 16 * 1024

    private static let allowedKeys: Set<String> = [
        "session_id", "sessionId",
        "cwd", "workspaceRoot", "workspace_root",
        "hook_event_name", "hookEventName",
        "notification_type", "notificationType",
        "reason",
        "error",
        "timestamp",
        "agent_id", "agentId",
        "provider",
    ]

    public static func sanitize(
        data: Data,
        provider: ProviderID,
        now: Date
    ) throws -> SanitizedHook {
        if data.count > maxPayloadBytes {
            throw AgentBarCoreError.payloadTooLarge(data.count)
        }
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw AgentBarCoreError.invalidJSON
        }
        guard let dictionary = object as? [String: Any] else {
            throw AgentBarCoreError.schemaRejected("Hook payload must be a JSON object")
        }

        let sessionID = string(dictionary, keys: ["session_id", "sessionId"])
        guard let sessionID, isSafeIdentifier(sessionID) else {
            throw AgentBarCoreError.schemaRejected("Missing or unsafe session identifier")
        }

        let sourceEvent = string(dictionary, keys: ["hook_event_name", "hookEventName"])
        guard let sourceEvent, isSafeEventName(sourceEvent) else {
            throw AgentBarCoreError.schemaRejected("Missing or unsafe hook event name")
        }

        let rawProject = string(dictionary, keys: ["cwd", "workspaceRoot", "workspace_root"]) ?? ""
        let projectPath = sanitizePath(rawProject)

        let notificationType = string(dictionary, keys: ["notification_type", "notificationType"])
            .flatMap { isSafeEventName($0) ? $0 : nil }
        let reason = string(dictionary, keys: ["reason"]).flatMap { isSafeEventName($0) ? $0 : nil }
        let errorType = string(dictionary, keys: ["error"]).flatMap { isSafeEventName($0) ? $0 : nil }
        let agentID = string(dictionary, keys: ["agent_id", "agentId"]).flatMap {
            isSafeIdentifier($0) ? $0 : nil
        }

        let timestamp = parseTimestamp(dictionary["timestamp"]) ?? now

        return SanitizedHook(
            provider: provider,
            sessionID: sessionID,
            projectPath: projectPath,
            sourceEvent: normalizeEventName(sourceEvent),
            notificationType: notificationType,
            reason: reason,
            errorType: errorType,
            timestamp: timestamp,
            agentID: agentID
        )
    }

    public static func droppedSensitiveKeys(in data: Data) -> [String] {
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let dictionary = object as? [String: Any]
        else { return [] }
        return dictionary.keys.filter { !allowedKeys.contains($0) }.sorted()
    }

    public static func envelopeData(from hook: SanitizedHook) throws -> Data {
        var payload: [String: Any] = [
            "provider": hook.provider.rawValue,
            "session_id": hook.sessionID,
            "cwd": hook.projectPath,
            "hook_event_name": hook.sourceEvent,
            "timestamp": ISO8601DateFormatter().string(from: hook.timestamp),
        ]
        if let notificationType = hook.notificationType {
            payload["notification_type"] = notificationType
        }
        if let reason = hook.reason {
            payload["reason"] = reason
        }
        if let errorType = hook.errorType {
            payload["error"] = errorType
        }
        if let agentID = hook.agentID {
            payload["agent_id"] = agentID
        }
        return try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }

    private static func string(_ dictionary: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = dictionary[key] as? String {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return nil
    }

    private static func isSafeIdentifier(_ value: String) -> Bool {
        guard value.count <= 128 else { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_.:"))
        return value.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func isSafeEventName(_ value: String) -> Bool {
        guard value.count <= 64 else { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return value.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func sanitizePath(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 1024 else { return "" }
        if trimmed.contains("\0") { return "" }
        return trimmed
    }

    private static func parseTimestamp(_ value: Any?) -> Date? {
        if let string = value as? String {
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso.date(from: string) { return date }
            iso.formatOptions = [.withInternetDateTime]
            return iso.date(from: string)
        }
        if let number = value as? Double {
            if number > 1_000_000_000_000 {
                return Date(timeIntervalSince1970: number / 1000)
            }
            return Date(timeIntervalSince1970: number)
        }
        if let number = value as? Int {
            return parseTimestamp(Double(number))
        }
        return nil
    }

    private static func normalizeEventName(_ value: String) -> String {
        let lowered = value.lowercased()
        switch lowered {
        case "sessionstart", "session_start": return "SessionStart"
        case "sessionend", "session_end": return "SessionEnd"
        case "userpromptsubmit", "user_prompt_submit": return "UserPromptSubmit"
        case "pretooluse", "pre_tool_use": return "PreToolUse"
        case "posttooluse", "post_tool_use": return "PostToolUse"
        case "posttoolusefailure", "post_tool_use_failure": return "PostToolUseFailure"
        case "permissionrequest", "permission_request": return "PermissionRequest"
        case "permissiondenied", "permission_denied": return "PermissionDenied"
        case "notification": return "Notification"
        case "stop": return "Stop"
        case "stopfailure", "stop_failure": return "StopFailure"
        case "stopcancelled", "stop_cancelled": return "StopCancelled"
        case "interrupt": return "Interrupt"
        case "elicitation": return "Elicitation"
        case "subagentstart", "subagent_start": return "SubagentStart"
        case "subagentstop", "subagent_stop": return "SubagentStop"
        default: return value
        }
    }
}
