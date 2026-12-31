import Foundation

struct LaunchOptions: Sendable {
    var demo: Bool
    var supportDirectory: URL?
    var scenarioCheck: Bool

    static func parse(_ arguments: [String] = CommandLine.arguments) -> LaunchOptions {
        let demo = arguments.contains("--demo")
        var support: URL?
        if let index = arguments.firstIndex(of: "--support-dir"), arguments.indices.contains(index + 1) {
            support = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        }
        return LaunchOptions(
            demo: demo,
            supportDirectory: support,
            scenarioCheck: arguments.contains("--scenario-check")
        )
    }
}
