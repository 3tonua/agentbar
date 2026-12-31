import AppKit
import SwiftUI

@MainActor
final class StatusBarController: NSObject {
    private let item: NSStatusItem
    private let popover = NSPopover()
    private let model: AppModel
    private let settings: AppSettings
    private var settingsWindow: NSWindow?
    private var aboutWindow: NSWindow?

    init(model: AppModel, settings: AppSettings) {
        self.model = model
        self.settings = settings
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        popover.behavior = .transient
        popover.animates = false
        popover.contentSize = NSSize(width: 380, height: 460)
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(
                model: model,
                settings: settings,
                onOpenSettings: { [weak self] in self?.showSettings() },
                onOpenAbout: { [weak self] in self?.showAbout() },
                onQuit: { NSApp.terminate(nil) }
            )
        )
        if let button = item.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.imagePosition = .imageOnly
        }
        refresh()
    }

    func refresh() {
        guard let button = item.button else { return }
        let image = StatusIcon.image(
            attention: model.totals.attention,
            running: model.totals.running,
            expanded: settings.expandedMenuBar,
            demo: model.isDemo
        )
        button.image = image
        button.toolTip = tooltip
        button.setAccessibilityLabel(tooltip)
    }

    func showPopover() {
        guard let button = item.button else { return }
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        NSApp.activate(ignoringOtherApps: true)
    }

    func capturePopover(to url: URL) throws {
        guard let window = popover.contentViewController?.view.window else {
            throw WindowCapture.CaptureError.emptyView
        }
        try WindowCapture.writePNG(of: window, to: url)
    }

    func showSettings() {
        popover.performClose(nil)
        if settingsWindow == nil {
            let window = NSWindow(
                contentViewController: NSHostingController(rootView: SettingsView(settings: settings, model: model))
            )
            window.title = "AgentBar Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showAbout() {
        popover.performClose(nil)
        if aboutWindow == nil {
            let window = NSWindow(
                contentViewController: NSHostingController(rootView: AboutView())
            )
            window.title = "About AgentBar"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            aboutWindow = window
        }
        aboutWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    private var tooltip: String {
        if model.isDemo {
            return "AgentBar Demo · \(model.totals.attention) need attention"
        }
        return "AgentBar · \(model.totals.attention) need attention"
    }
}
