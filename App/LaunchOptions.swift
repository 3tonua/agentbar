import Foundation

struct LaunchOptions: Sendable {
    var demo: Bool
    var supportDirectory: URL?
    var scenarioCheck: Bool
    var appearance: String?
    var captureDirectory: URL?

    static func parse(_ arguments: [String] = CommandLine.arguments) -> LaunchOptions {
        let demo = arguments.contains("--demo")
        var support: URL?
        if let index = arguments.firstIndex(of: "--support-dir"), arguments.indices.contains(index + 1) {
            support = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        }
        var appearance: String?
        if let index = arguments.firstIndex(of: "--appearance"), arguments.indices.contains(index + 1) {
            appearance = arguments[index + 1]
        }
        var capture: URL?
        if let index = arguments.firstIndex(of: "--capture-screenshots"), arguments.indices.contains(index + 1) {
            capture = URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        }
        return LaunchOptions(
            demo: demo,
            supportDirectory: support,
            scenarioCheck: arguments.contains("--scenario-check"),
            appearance: appearance,
            captureDirectory: capture
        )
    }
}
