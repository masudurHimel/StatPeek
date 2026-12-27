import AppKit
import SwiftUI
import Testing

@testable import StatPeek

/// These open the real panel and send it real mouse events.
@MainActor @Suite(.serialized)
struct PanelTests {
    private let settings: AppSettings
    private let store: StatsStore
    private let updates: UpdateModel

    init() {
        _ = NSApplication.shared
        settings = AppSettings(defaults: MemoryDefaults())
        store = StatsStore(settings: settings)
        updates = UpdateModel(settings: settings) { .upToDate }
    }

    /// Suspends instead of spinning the run loop, so the main queue keeps working.
    private func wait(_ seconds: TimeInterval) async throws {
        try await Task.sleep(for: .seconds(seconds))
    }

    @Test func theFirstOpenIsUnderTheIcon() async throws {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        defer { NSStatusBar.system.removeStatusItem(item) }
        try await wait(0.3)
        let controller = PanelController(store: store, settings: settings, updates: updates)
        controller.show(relativeTo: item)
        defer { controller.hide() }
        try await wait(0.6)

        let panel = try #require(controller.panel)
        let button = try #require(item.button)
        let icon = try #require(button.window).convertToScreen(button.convert(button.bounds, to: nil))
        #expect(abs(panel.frame.maxY - (icon.minY - 6)) < 2)
        #expect(panel.frame.minX <= icon.midX && icon.midX <= panel.frame.maxX)
    }

    @Test func openingStartsReadingAndClosingStopsIt() async throws {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        defer { NSStatusBar.system.removeStatusItem(item) }
        let controller = PanelController(store: store, settings: settings, updates: updates)

        controller.show(relativeTo: item)
        try await wait(0.6)
        let panel = try #require(controller.panel)
        #expect(controller.isVisible && store.isRunning)
        #expect(panel.frame.width == PanelRootView.width)

        // The panel follows its content when a tile is hidden.
        let height = panel.frame.height
        let top = panel.frame.maxY
        settings.setShown(.storage, false)
        try await wait(0.3)
        #expect(panel.frame.height < height)
        #expect(abs(panel.frame.maxY - top) < 1)

        controller.hide()
        try await wait(0.5)
        #expect(!controller.isVisible && !store.isRunning)
    }

    @Test func commandDragMovesATileAndAPlainDragDoesNot() async throws {
        // CPU, then Memory and GPU, then Storage. Drop Storage on CPU's right half.
        let window = PeekPanel(contentRect: .init(x: 0, y: 0, width: 320, height: 420))
        window.isReleasedWhenClosed = false
        let hosting = NSHostingView(rootView: TileGrid(store: store, settings: settings).frame(width: 320))
        window.contentView = hosting
        window.setContentSize(hosting.fittingSize)
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        try await wait(0.3)

        #expect(window.isKeyWindow)
        let height = hosting.bounds.height
        let from = NSPoint(x: 100, y: 30)
        let to = NSPoint(x: 240, y: height - 60)

        try await drag(in: window, from: from, to: to, flags: [])
        #expect(settings.layout == .standard)

        try await drag(in: window, from: from, to: to, flags: .command)
        #expect(settings.layout.rows.first == [.cpu, .storage])
    }

    private func drag(in window: NSWindow, from: NSPoint, to: NSPoint, flags: NSEvent.ModifierFlags) async throws {
        func send(_ type: NSEvent.EventType, _ point: NSPoint) async throws {
            let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: flags,
                                           timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            window.sendEvent(event)
            try await wait(0.03)
        }
        try await send(.leftMouseDown, from)
        for step in 1...8 {
            let t = CGFloat(step) / 8
            try await send(.leftMouseDragged, NSPoint(x: from.x + (to.x - from.x) * t, y: from.y + (to.y - from.y) * t))
        }
        try await send(.leftMouseUp, to)
        try await wait(0.1)
    }
}
