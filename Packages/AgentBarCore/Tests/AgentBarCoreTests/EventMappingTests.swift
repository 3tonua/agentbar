import Foundation
import Testing
@testable import AgentBarCore

struct EventMappingTests {
    @Test func postToolUseIsNotTaskEnd() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "PostToolUse",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .running)
        #expect(EventMapping.state(for: .running) == .running)
    }

    @Test func stopIsNeedsInputNotFinished() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "Stop",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .needsInput)
    }

    @Test func sessionEndIsFinished() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "SessionEnd",
            timestamp: Date()
        )
        #expect(EventMapping.state(for: EventMapping.kind(for: hook)) == .finished)
    }

    @Test func permissionRequestNeedsApproval() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "PermissionRequest",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .needsApproval)
    }

    @Test func idlePromptNeedsInput() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "Notification",
            notificationType: "idle_prompt",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .needsInput)
    }

    @Test func unknownNotificationIsUnknown() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "Notification",
            notificationType: "auth_success",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .unknown)
    }

    @Test func unsupportedEventIsUnknown() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "FileChanged",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .unknown)
        #expect(EventMapping.state(for: .unknown) == .unknown)
    }

    @Test func stopFailureIsFailed() {
        let hook = SanitizedHook(
            provider: .claude,
            sessionID: "s1",
            projectPath: "/tmp/orchard",
            sourceEvent: "StopFailure",
            errorType: "rate_limit",
            timestamp: Date()
        )
        #expect(EventMapping.kind(for: hook) == .failed)
    }
}
