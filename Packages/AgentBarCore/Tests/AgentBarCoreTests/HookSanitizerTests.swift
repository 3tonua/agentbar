import Foundation
import Testing
@testable import AgentBarCore

struct HookSanitizerTests {
    @Test func dropsTranscriptAndToolInput() throws {
        let data = try fixture("claude-permission.json")
        let dropped = HookSanitizer.droppedSensitiveKeys(in: data)
        #expect(dropped.contains("transcript_path"))
        #expect(dropped.contains("tool_input"))
        #expect(dropped.contains("tool_name"))

        let hook = try HookSanitizer.sanitize(data: data, provider: .claude, now: Date())
        let envelope = try HookSanitizer.envelopeData(from: hook)
        let text = String(decoding: envelope, as: UTF8.self)
        #expect(!text.contains("SECRET_COMMAND_SHOULD_NEVER_BE_STORED"))
        #expect(!text.contains("transcript"))
        #expect(!text.contains("tool_input"))
        #expect(hook.sessionID == "sess-orchard-a")
        #expect(hook.sourceEvent == "PermissionRequest")
    }

    @Test func rejectsOversizedPayload() {
        let data = Data(repeating: 0x61, count: HookSanitizer.maxPayloadBytes + 1)
        #expect(throws: AgentBarCoreError.payloadTooLarge(data.count)) {
            try HookSanitizer.sanitize(data: data, provider: .claude, now: Date())
        }
    }

    @Test func rejectsMissingSession() {
        let data = Data(#"{"hook_event_name":"Stop","cwd":"/tmp/x"}"#.utf8)
        #expect(throws: AgentBarCoreError.self) {
            try HookSanitizer.sanitize(data: data, provider: .claude, now: Date())
        }
    }

    @Test func acceptsGrokCamelCase() throws {
        let data = Data(#"{"sessionId":"grok-1","cwd":"/tmp/harbor","hookEventName":"session_start"}"#.utf8)
        let hook = try HookSanitizer.sanitize(data: data, provider: .grok, now: Date())
        #expect(hook.sessionID == "grok-1")
        #expect(hook.sourceEvent == "SessionStart")
    }

    private func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")
            ?? Bundle.module.url(forResource: name.replacingOccurrences(of: ".json", with: ""), withExtension: "json", subdirectory: "Fixtures")
        guard let url else {
            throw AgentBarCoreError.schemaRejected("missing fixture \(name)")
        }
        return try Data(contentsOf: url)
    }
}
