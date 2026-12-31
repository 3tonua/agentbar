import SwiftUI

struct AboutView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AgentBar")
                .font(.title2.weight(.semibold))
            Text("Version \(version) (\(build))")
                .foregroundStyle(.secondary)
            Text("Shows which local coding agents need attention.")
            Link("github.com/3tonua/agentbar", destination: URL(string: "https://github.com/3tonua/agentbar")!)
            Text("MIT License. No accounts, telemetry or content upload.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 320)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
}
