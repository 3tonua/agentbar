import AgentBarCore
import AppKit
import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var sessions: [SessionRecord] = []
    @Published private(set) var totals = StatusTotals(running: 0, attention: 0, waiting: 0)
    @Published private(set) var lastDiagnostic: LastEventDiagnostic?
    @Published private(set) var sourceStatus: String = "Starting"
    @Published var filter: SessionFilter = .all
    @Published var showSettings = false

    let options: LaunchOptions
    let settings: AppSettings
    let supportDirectory: URL
    let isDemo: Bool

    private let engine: SessionEngine
    private let store: HistoryStore
    private var lastSnapshot = HistorySnapshot()
    private var receiver: EventReceiver?
    private var staleTimer: Timer?
    private let notifications = NotificationController()

    init(options: LaunchOptions, settings: AppSettings = .shared) {
        self.options = options
        self.settings = settings
        self.isDemo = options.demo
        if options.demo {
            supportDirectory = SupportPaths.demoSupportDirectory()
        } else if let custom = options.supportDirectory {
            supportDirectory = custom
        } else {
            supportDirectory = SupportPaths.realSupportDirectory()
        }
        engine = SessionEngine(
            configuration: EngineConfiguration(
                retention: TimeInterval(settings.retentionDays) * 24 * 60 * 60
            )
        )
        store = HistoryStore(fileURL: SupportPaths.historyURL(in: supportDirectory))
    }

    var visibleSessions: [SessionRecord] {
        sessions.filter { session in
            guard settings.isEnabled(session.provider) else { return false }
            switch filter {
            case .all: return true
            case .attention: return session.needsAttention
            case .running: return session.state == .running
            }
        }
    }

    var attentionSessions: [SessionRecord] {
        visibleSessions.filter(\.needsAttention)
    }

    var runningSessions: [SessionRecord] {
        visibleSessions.filter { $0.state == .running }
    }

    var recentSessions: [SessionRecord] {
        visibleSessions.filter { !$0.needsAttention && $0.state != .running }
    }

    func start() async {
        do {
            try SupportPaths.prepare(supportDirectory)
        } catch {
            sourceStatus = "Support folder unavailable"
            return
        }

        if isDemo {
            await engine.restore(DemoFixtures.snapshot())
            sourceStatus = "Demo fixtures"
            await publish()
            return
        }

        if let snapshot = try? store.load() {
            await engine.restore(snapshot)
        }

        let receiver = EventReceiver(supportDirectory: supportDirectory)
        self.receiver = receiver
        do {
            try receiver.start { [weak self] payload in
                Task { await self?.handle(payload) }
            }
            sourceStatus = "Listening"
        } catch {
            sourceStatus = "Event source unavailable"
        }

        await engine.refreshStale()
        await publish()
        startTimers()
        observeWake()
        if !isDemo {
            notifications.prepare(enabled: settings.notificationsEnabled)
        }
    }

    func stop() {
        receiver?.stop()
        staleTimer?.invalidate()
        if !isDemo {
            try? store.save(lastSnapshot)
        }
        if isDemo {
            try? FileManager.default.removeItem(at: supportDirectory)
        }
    }

    func markSeen(_ session: SessionRecord) async {
        await engine.markSeen(sessionID: session.id)
        await publish()
        await persist()
    }

    func drainInbox() {
        receiver?.drainInbox()
    }

    func clearHistory() async {
        guard !isDemo else { return }
        await engine.clearHistory()
        try? store.clear()
        await publish()
    }

    func openDestination(for session: SessionRecord) {
        if isDemo {
            return
        }
        let path = session.projectPath
        if !path.isEmpty, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            return
        }
        openApp(for: session.provider)
    }

    func destinationLabel(for session: SessionRecord) -> String {
        if isDemo { return "Reveal Project" }
        let path = session.projectPath
        if !path.isEmpty, FileManager.default.fileExists(atPath: path) {
            return "Reveal Project"
        }
        return "Open App"
    }

    func openApp(for provider: ProviderID) {
        guard !isDemo else { return }
        let bundleIDs: [String]
        switch provider {
        case .claude:
            bundleIDs = ["com.anthropic.claudefordesktop", "com.googlecode.iterm2", "com.apple.Terminal"]
        case .grok:
            bundleIDs = ["com.apple.Terminal"]
        case .codex:
            bundleIDs = ["com.openai.codex", "com.apple.Terminal"]
        case .runner:
            bundleIDs = ["com.apple.Terminal"]
        }
        for identifier in bundleIDs {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
                return
            }
        }
    }

    func displayName(for session: SessionRecord) -> String {
        settings.hideNames ? "Hidden project" : session.projectName
    }

    func durationText(for session: SessionRecord, now: Date = Date()) -> String {
        let interval = max(0, now.timeIntervalSince(session.startedAt))
        if interval < 60 { return "\(Int(interval))s" }
        if interval < 3600 { return "\(Int(interval / 60))m" }
        return "\(Int(interval / 3600))h"
    }

    func freshnessText(for session: SessionRecord, now: Date = Date()) -> String {
        let interval = max(0, now.timeIntervalSince(session.lastEventAt))
        if interval < 10 { return "just now" }
        if interval < 60 { return "\(Int(interval))s ago" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        return "\(Int(interval / 3600))h ago"
    }

    private func handle(_ payload: IncomingPayload) async {
        guard settings.isEnabled(payload.provider) else { return }
        do {
            let result = try await engine.ingestHook(payload.data, provider: payload.provider)
            if result.shouldNotify, let session = result.session, settings.notificationsEnabled, !isDemo {
                notifications.post(
                    session: session,
                    hideNames: settings.hideNames,
                    hideDetails: settings.hideNotificationDetails
                )
            }
            await publish()
            await persist()
        } catch {
            lastDiagnostic = LastEventDiagnostic(
                receivedAt: Date(),
                provider: payload.provider,
                sourceEvent: "invalid",
                accepted: false,
                reason: "Rejected payload"
            )
        }
    }

    private func publish() async {
        sessions = await engine.orderedSessions()
        totals = await engine.totals()
        lastDiagnostic = await engine.lastDiagnostic
        lastSnapshot = await engine.snapshot()
    }

    private func persist() async {
        guard !isDemo else { return }
        lastSnapshot = await engine.snapshot()
        try? store.save(lastSnapshot)
    }

    private func startTimers() {
        staleTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.engine.refreshStale()
                await self?.publish()
            }
        }
    }

    private func observeWake() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.engine.handleWake()
                await self?.publish()
            }
        }
    }
}

enum SessionFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case attention = "Attention"
    case running = "Running"

    var id: String { rawValue }
}
