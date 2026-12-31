import AgentBarCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("Sources") {
                Toggle("Claude Code hooks", isOn: $settings.claudeEnabled)
                Toggle("Grok Build hooks", isOn: $settings.grokEnabled)
                Toggle("Codex hooks", isOn: $settings.codexEnabled)
                Toggle("CLI runner observation", isOn: $settings.runnerEnabled)
                LabeledContent("Receiver", value: model.sourceStatus)
            }
            Section("Last event") {
                if let diagnostic = model.lastDiagnostic {
                    LabeledContent("Provider", value: diagnostic.provider.displayName)
                    LabeledContent("Event", value: diagnostic.sourceEvent)
                    LabeledContent("Accepted", value: diagnostic.accepted ? "Yes" : "No")
                    if let reason = diagnostic.reason {
                        LabeledContent("Note", value: reason)
                    }
                    LabeledContent("Received", value: diagnostic.receivedAt.formatted(date: .omitted, time: .standard))
                } else {
                    Text("No events received yet.")
                        .foregroundStyle(.secondary)
                }
            }
            Section("Privacy") {
                Toggle("Hide project names on screen", isOn: $settings.hideNames)
                Toggle("Notifications", isOn: $settings.notificationsEnabled)
                    .disabled(model.isDemo)
                Toggle("Hide details in notifications", isOn: $settings.hideNotificationDetails)
                Toggle("Expanded menu bar counts", isOn: $settings.expandedMenuBar)
            }
            Section("History") {
                Stepper("Keep events for \(settings.retentionDays) days", value: $settings.retentionDays, in: 1...30)
                Button("Clear history") {
                    Task { await model.clearHistory() }
                }
                .disabled(model.isDemo)
            }
            Section("Connect") {
                Text("AgentBar never edits Claude, Codex or Grok settings. Copy the hook command from the README, then remove it to disconnect.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 520)
        .padding()
    }
}
