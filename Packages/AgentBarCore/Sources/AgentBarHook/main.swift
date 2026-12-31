import AgentBarCore
import Foundation

@main
enum AgentBarHookMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let provider = parseProvider(args) ?? .claude
        let support = parseSupportDirectory(args) ?? SupportPaths.realSupportDirectory()

        let stdin = FileHandle.standardInput.readDataToEndOfFile()
        do {
            let sanitized = try HookSanitizer.sanitize(data: stdin, provider: provider, now: Date())
            let envelope = try HookSanitizer.envelopeData(from: sanitized)
            try EventTransport.send(data: envelope, provider: provider, supportDirectory: support)
        } catch {
            // Hooks must never block the agent. Drop invalid payloads.
        }
        exit(0)
    }

    private static func parseProvider(_ args: [String]) -> ProviderID? {
        guard let index = args.firstIndex(of: "--provider"), args.indices.contains(index + 1) else {
            return nil
        }
        return ProviderID(rawValue: args[index + 1])
    }

    private static func parseSupportDirectory(_ args: [String]) -> URL? {
        if let index = args.firstIndex(of: "--support-dir"), args.indices.contains(index + 1) {
            return URL(fileURLWithPath: args[index + 1], isDirectory: true)
        }
        if let env = ProcessInfo.processInfo.environment["AGENTBAR_SUPPORT_DIR"], !env.isEmpty {
            return URL(fileURLWithPath: env, isDirectory: true)
        }
        return nil
    }
}
