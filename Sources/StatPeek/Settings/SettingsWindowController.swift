import AppKit
import SwiftUI

/// A standard settings window, created on first use and kept for the next.
@MainActor
final class SettingsWindowController {
    private let settings: AppSettings
    private let store: StatsStore
    private let updates: UpdateModel
    private var window: NSWindow?

    init(settings: AppSettings, store: StatsStore, updates: UpdateModel) {
        self.settings = settings
        self.store = store
        self.updates = updates
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: SettingsView(settings: settings, store: store, updates: updates))
        let window = NSWindow(contentViewController: hosting)
        window.title = "StatPeek Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("StatPeekSettings")
        return window
    }
}
