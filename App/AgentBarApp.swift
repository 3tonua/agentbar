import AgentBarCore
import AppKit
import SwiftUI

@main
struct AgentBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(settings: AppSettings.shared, model: appDelegate.model)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let options = LaunchOptions.parse()
    let model: AppModel
    private var statusBar: StatusBarController?
    private var refreshTimer: Timer?
    private var demoWindow: NSWindow?

    override init() {
        model = AppModel(options: LaunchOptions.parse())
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        applyAppearance()
        if options.scenarioCheck {
            Task { await runScenarioCheck() }
            return
        }
        Task {
            await model.start()
            startStatusBar()
            if options.captureDirectory != nil {
                applyAppearance()
                demoWindow?.appearance = NSApp.appearance
                try? await Task.sleep(for: .milliseconds(900))
                captureScreenshots()
                NSApp.terminate(nil)
            }
        }
    }

    private func applyAppearance() {
        switch options.appearance {
        case "light":
            NSApp.appearance = NSAppearance(named: .aqua)
        case "dark":
            NSApp.appearance = NSAppearance(named: .darkAqua)
        default:
            break
        }
    }

    private func captureScreenshots() {
        guard let directory = options.captureDirectory else { return }
        let suffix = options.appearance ?? "system"
        if let window = demoWindow {
            do {
                try WindowCapture.writePNG(
                    of: window,
                    to: directory.appendingPathComponent("demo-\(suffix).png")
                )
            } catch {
                fputs("demo capture failed: \(error)\n", stderr)
            }
        }
        do {
            try statusBar?.capturePopover(
                to: directory.appendingPathComponent("popover-\(suffix).png")
            )
        } catch {
            fputs("popover capture failed: \(error)\n", stderr)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if statusBar == nil {
            startStatusBar()
        }
        statusBar?.showPopover()
        if options.demo {
            showDemoWindow()
        }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        model.stop()
    }

    private func startStatusBar() {
        guard statusBar == nil else { return }
        let controller = StatusBarController(model: model, settings: .shared)
        statusBar = controller
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.statusBar?.refresh()
            }
        }
        if options.demo {
            controller.showPopover()
            showDemoWindow()
        }
    }

    private func showDemoWindow() {
        if demoWindow == nil {
            let window = NSWindow(
                contentViewController: NSHostingController(
                    rootView: PopoverView(
                        model: model,
                        settings: .shared,
                        onOpenSettings: { [weak self] in self?.statusBar?.showSettings() },
                        onOpenAbout: { [weak self] in self?.statusBar?.showAbout() },
                        onQuit: { NSApp.terminate(nil) }
                    )
                )
            )
            window.title = "AgentBar Demo"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            window.appearance = NSApp.appearance
            demoWindow = window
        }
        demoWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func runScenarioCheck() async {
        await model.start()
        let support = model.supportDirectory
        do {
            try sendHook(session: "live-a", event: "SessionStart", cwd: support.appendingPathComponent("orchard").path, support: support)
            try sendHook(session: "live-b", event: "SessionStart", cwd: support.appendingPathComponent("orchard").path, support: support)
            try await Task.sleep(for: .milliseconds(600))
            try sendHook(session: "live-a", event: "PermissionRequest", cwd: support.appendingPathComponent("orchard").path, support: support)
            try await Task.sleep(for: .milliseconds(600))
            try sendHook(session: "live-a", event: "SessionEnd", cwd: support.appendingPathComponent("orchard").path, support: support)
            try await Task.sleep(for: .milliseconds(600))
            if let finished = model.sessions.first(where: { $0.sessionID == "live-a" }) {
                await model.markSeen(finished)
            }
            let ids = Set(model.sessions.map(\.sessionID))
            let first = model.sessions.first(where: { $0.sessionID == "live-a" })
            let second = model.sessions.first(where: { $0.sessionID == "live-b" })
            let ok = ids.contains("live-a") && ids.contains("live-b")
                && first?.state == .finished && first?.seen == true
                && second?.state == .running
            let report = """
            scenario-check \(ok ? "PASS" : "FAIL")
            sessions=\(model.sessions.count)
            live-a=\(first?.state.rawValue ?? "missing") seen=\(first?.seen ?? false)
            live-b=\(second?.state.rawValue ?? "missing")
            source=\(model.sourceStatus)
            """
            FileHandle.standardOutput.write(Data(report.utf8))
            FileHandle.standardOutput.write(Data("\n".utf8))
            model.stop()
            exit(ok ? 0 : 1)
        } catch {
            fputs("scenario-check FAIL \(error)\n", stderr)
            exit(1)
        }
    }

    private func sendHook(session: String, event: String, cwd: String, support: URL) throws {
        try FileManager.default.createDirectory(atPath: cwd, withIntermediateDirectories: true)
        let payload: [String: Any] = [
            "session_id": session,
            "cwd": cwd,
            "hook_event_name": event,
            "transcript_path": "/tmp/should-not-be-read.jsonl",
            "tool_input": ["command": "SECRET_COMMAND_SHOULD_NEVER_BE_STORED"],
        ]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let sanitized = try HookSanitizer.sanitize(data: data, provider: .claude, now: Date())
        let envelope = try HookSanitizer.envelopeData(from: sanitized)
        try EventTransport.send(data: envelope, provider: .claude, supportDirectory: support)
        model.drainInbox()
    }
}
