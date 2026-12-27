import AppKit
import SwiftUI

/// Drives the card's open and close animation.
final class PanelState: ObservableObject {
    @Published var isPresented = false
}

/// Shows, hides and places the panel. Stats are read only between show and hide.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    var onOpenSettings: (() -> Void)?

    private let store: StatsStore
    private let settings: AppSettings
    private let updates: UpdateModel
    private let state = PanelState()
    private(set) var panel: PeekPanel?
    private var lastAutoClose: TimeInterval = 0
    private var isClosing = false

    /// Length of the spring in PanelRootView.
    private let animationDuration: TimeInterval = 0.3

    init(store: StatsStore, settings: AppSettings, updates: UpdateModel) {
        self.store = store
        self.settings = settings
        self.updates = updates
        super.init()
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    /// Builds the panel ahead of the first click, so that click opens it at once.
    func prepare() { _ = ensurePanel() }

    func toggle(relativeTo statusItem: NSStatusItem) {
        if isVisible && !isClosing {
            hide()
        } else {
            // Clicking the icon first closes the panel through
            // windowDidResignKey. Without this, that same click would reopen it.
            if ProcessInfo.processInfo.systemUptime - lastAutoClose < 0.25 { return }
            show(relativeTo: statusItem)
        }
    }

    func show(relativeTo statusItem: NSStatusItem) {
        let panel = ensurePanel()
        isClosing = false
        store.start()
        position(panel, relativeTo: statusItem)
        // The shadow is redrawn on every frame while the card scales, which
        // makes the animation stutter. Bring it back once the card settles.
        panel.hasShadow = false
        panel.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak self] in self?.state.isPresented = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + animationDuration + 0.05) { [weak self] in
            guard let self, !self.isClosing, panel.isVisible else { return }
            panel.hasShadow = true
            panel.invalidateShadow()
        }
    }

    func hide() {
        guard let panel, panel.isVisible, !isClosing else { return }
        isClosing = true
        panel.hasShadow = false
        state.isPresented = false
        store.stop()
        DispatchQueue.main.asyncAfter(deadline: .now() + animationDuration - 0.04) { [weak self] in
            guard let self, self.isClosing else { return }
            self.isClosing = false
            panel.orderOut(nil)
        }
    }

    private func ensurePanel() -> PeekPanel {
        if let panel { return panel }
        let root = PanelRootView(
            store: store, settings: settings, updates: updates, state: state,
            onOpenSettings: { [weak self] in
                self?.hide()
                self?.onOpenSettings?()
            },
            onHeightChange: { [weak self] in self?.resize(toHeight: $0) }
        )
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        let newPanel = PeekPanel(contentRect: NSRect(x: 0, y: 0, width: PanelRootView.width, height: 420))
        newPanel.delegate = self
        newPanel.onEscape = { [weak self] in self?.hide() }
        newPanel.contentView = hosting
        panel = newPanel
        hosting.layoutSubtreeIfNeeded()
        return newPanel
    }

    /// Follows the content's height, keeping the top edge under the menu bar.
    private func resize(toHeight height: CGFloat) {
        // Not during SwiftUI's own layout pass. The frame is read inside the
        // block, because the panel may be placed under the icon before it runs.
        DispatchQueue.main.async { [weak self] in
            guard let panel = self?.panel, height > 0, abs(panel.frame.height - height) > 0.5 else { return }
            var frame = panel.frame
            frame.origin.y = frame.maxY - height
            frame.size.height = height
            panel.setFrame(frame, display: true)
            if panel.hasShadow { panel.invalidateShadow() }
        }
    }

    private func position(_ panel: NSPanel, relativeTo statusItem: NSStatusItem) {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let size = panel.frame.size
        var x = anchor.midX - size.width / 2
        if let screen = buttonWindow.screen {
            x = min(max(x, screen.frame.minX + 8), screen.frame.maxX - size.width - 8)
        }
        panel.setFrameOrigin(NSPoint(x: x, y: anchor.minY - size.height - 6))
    }

    func windowDidResignKey(_ notification: Notification) {
        guard isVisible, !isClosing else { return }
        lastAutoClose = ProcessInfo.processInfo.systemUptime
        hide()
    }
}
