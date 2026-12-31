import AgentBarCore
import Foundation

@main
enum AgentBarRunMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let separator = args.firstIndex(of: "--") else {
            fputs("usage: agentbar-run [--project PATH] [--support-dir PATH] -- executable [args...]\n", stderr)
            exit(2)
        }
        let options = Array(args[..<separator])
        let command = Array(args[args.index(after: separator)...])
        guard let executable = command.first else {
            fputs("missing executable\n", stderr)
            exit(2)
        }

        let project = option(options, "--project") ?? FileManager.default.currentDirectoryPath
        let support = option(options, "--support-dir").map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? SupportPaths.realSupportDirectory()
        let sessionID = UUID().uuidString
        let started = Date()

        do {
            try SupportPaths.prepare(support)
            let start = CLIRunner.startEvent(sessionID: sessionID, projectPath: project, at: started)
            try send(event: start, support: support)
        } catch {
            fputs("AgentBar is not receiving runner events.\n", stderr)
        }

        let report = CLIRunner.run(
            executable: URL(fileURLWithPath: executable),
            arguments: Array(command.dropFirst()),
            projectPath: project,
            sessionID: sessionID
        )
        let finish = CLIRunner.finishEvent(report: report)
        try? send(event: finish, support: support)

        if let duration = report.duration {
            let code = report.exitCode.map(String.init) ?? "launch-failed"
            fputs("agentbar-run session=\(sessionID) duration=\(String(format: "%.2f", duration))s exit=\(code)\n", stderr)
        }
        exit(report.exitCode ?? 1)
    }

    private static func option(_ args: [String], _ name: String) -> String? {
        guard let index = args.firstIndex(of: name), args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
    }

    private static func send(event: AgentEvent, support: URL) throws {
        var payload: [String: Any] = [
            "session_id": event.sessionID,
            "cwd": event.safeLink.flatMap { URL(string: $0)?.path } ?? "",
            "hook_event_name": event.sourceEvent,
            "timestamp": ISO8601DateFormatter().string(from: event.timestamp),
        ]
        if let detail = event.detail {
            payload["reason"] = detail.replacingOccurrences(of: " ", with: "_")
        }
        let data = try JSONSerialization.data(withJSONObject: payload)
        try EventTransport.send(data: data, provider: .runner, supportDirectory: support)
    }
}
