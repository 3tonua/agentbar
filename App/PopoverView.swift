import AgentBarCore
import SwiftUI

struct PopoverView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var settings: AppSettings
    var onOpenSettings: () -> Void
    var onOpenAbout: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if model.visibleSessions.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        section("Needs attention", sessions: model.attentionSessions)
                        section("Running", sessions: model.runningSessions)
                        section("Recent", sessions: model.recentSessions)
                    }
                }
            }
            Divider()
            footer
        }
        .padding(12)
        .frame(width: 380, height: 460)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("AgentBar")
                        .font(.headline)
                    if model.isDemo {
                        Text("Demo")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(.quaternary, in: Capsule())
                    }
                }
                Text("\(model.totals.running) running · \(model.totals.attention) need attention")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Filter", selection: $model.filter) {
                ForEach(SessionFilter.allCases) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 190)
            .labelsHidden()
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("No sessions yet")
                .font(.subheadline.weight(.medium))
            Text(model.isDemo
                 ? "Demo data failed to load."
                 : "Connect a documented hook or start an observed CLI task. AgentBar does not scan your home folder.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.sourceStatus)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 12)
    }

    @ViewBuilder
    private func section(_ title: String, sessions: [SessionRecord]) -> some View {
        if !sessions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(sessions) { session in
                    SessionRow(session: session, model: model)
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Button("Settings", action: onOpenSettings)
            Button("About", action: onOpenAbout)
            Spacer()
            Button("Quit", action: onQuit)
        }
        .buttonStyle(.borderless)
        .font(.caption)
    }
}

private struct SessionRow: View {
    let session: SessionRecord
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(marker)
                .font(.caption.monospaced())
                .frame(width: 14, alignment: .center)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(session.provider.shortName)
                        .font(.subheadline.weight(.medium))
                    Text(model.displayName(for: session))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if session.observationMode {
                        Text("Observation")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(model.durationText(for: session))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text(statusLine)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Text(model.freshnessText(for: session))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            VStack(alignment: .trailing, spacing: 4) {
                Button(model.destinationLabel(for: session)) {
                    model.openDestination(for: session)
                }
                .disabled(model.isDemo)
                if session.state == .finished && !session.seen {
                    Button("Mark seen") {
                        Task { await model.markSeen(session) }
                    }
                }
            }
            .buttonStyle(.borderless)
            .font(.caption)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(session.provider.displayName), \(model.displayName(for: session)), \(session.state.shortLabel)")
    }

    private var marker: String {
        switch session.state {
        case .running: "▶"
        case .needsApproval, .needsInput: "!"
        case .failed: "×"
        case .finished: "✓"
        case .stale: "…"
        case .unknown: "?"
        }
    }

    private var statusLine: String {
        if let detail = session.lastDetail, !detail.isEmpty {
            return "\(session.state.shortLabel) · \(detail)"
        }
        return session.state.shortLabel
    }
}
