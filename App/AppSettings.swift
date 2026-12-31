import AgentBarCore
import Foundation

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    @Published var hideNames: Bool {
        didSet { defaults.set(hideNames, forKey: Keys.hideNames) }
    }
    @Published var notificationsEnabled: Bool {
        didSet { defaults.set(notificationsEnabled, forKey: Keys.notificationsEnabled) }
    }
    @Published var hideNotificationDetails: Bool {
        didSet { defaults.set(hideNotificationDetails, forKey: Keys.hideNotificationDetails) }
    }
    @Published var expandedMenuBar: Bool {
        didSet { defaults.set(expandedMenuBar, forKey: Keys.expandedMenuBar) }
    }
    @Published var retentionDays: Int {
        didSet { defaults.set(retentionDays, forKey: Keys.retentionDays) }
    }
    @Published var claudeEnabled: Bool {
        didSet { defaults.set(claudeEnabled, forKey: Keys.claudeEnabled) }
    }
    @Published var grokEnabled: Bool {
        didSet { defaults.set(grokEnabled, forKey: Keys.grokEnabled) }
    }
    @Published var codexEnabled: Bool {
        didSet { defaults.set(codexEnabled, forKey: Keys.codexEnabled) }
    }
    @Published var runnerEnabled: Bool {
        didSet { defaults.set(runnerEnabled, forKey: Keys.runnerEnabled) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let hideNames = "hideNames"
        static let notificationsEnabled = "notificationsEnabled"
        static let hideNotificationDetails = "hideNotificationDetails"
        static let expandedMenuBar = "expandedMenuBar"
        static let retentionDays = "retentionDays"
        static let claudeEnabled = "claudeEnabled"
        static let grokEnabled = "grokEnabled"
        static let codexEnabled = "codexEnabled"
        static let runnerEnabled = "runnerEnabled"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hideNames = defaults.bool(forKey: Keys.hideNames)
        notificationsEnabled = defaults.object(forKey: Keys.notificationsEnabled) as? Bool ?? true
        hideNotificationDetails = defaults.object(forKey: Keys.hideNotificationDetails) as? Bool ?? true
        expandedMenuBar = defaults.bool(forKey: Keys.expandedMenuBar)
        retentionDays = defaults.object(forKey: Keys.retentionDays) as? Int ?? 7
        claudeEnabled = defaults.object(forKey: Keys.claudeEnabled) as? Bool ?? true
        grokEnabled = defaults.object(forKey: Keys.grokEnabled) as? Bool ?? true
        codexEnabled = defaults.object(forKey: Keys.codexEnabled) as? Bool ?? true
        runnerEnabled = defaults.object(forKey: Keys.runnerEnabled) as? Bool ?? true
    }

    func isEnabled(_ provider: ProviderID) -> Bool {
        switch provider {
        case .claude: claudeEnabled
        case .grok: grokEnabled
        case .codex: codexEnabled
        case .runner: runnerEnabled
        }
    }
}
