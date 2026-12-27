import AppKit

/// Owns the single menu bar item. Left-click toggles the panel; right-click (or
/// ctrl-click) shows a short menu. The menu is assigned only for the duration
/// of the click, because a permanent one would take over left-click as well.
@MainActor
final class StatusItemController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let settings = AppSettings()
    private let updates: UpdateModel
    private let panelController: PanelController
    private let settingsWindow: SettingsWindowController

    override init() {
        let store = StatsStore(settings: settings)
        updates = UpdateModel(settings: settings)
        settingsWindow = SettingsWindowController(settings: settings, store: store, updates: updates)
        panelController = PanelController(store: store, settings: settings, updates: updates)
        super.init()
        panelController.onOpenSettings = { [weak self] in self?.settingsWindow.show() }
        panelController.prepare()

        if let button = statusItem.button {
            button.image = Logo.menuBarImage()
            button.imagePosition = .imageOnly
            button.toolTip = "StatPeek"
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp
            || (event?.modifierFlags.contains(.control) ?? false)
        if isRightClick {
            showContextMenu()
        } else {
            panelController.toggle(relativeTo: statusItem)
        }
    }

    private func showContextMenu() {
        panelController.hide()

        let menu = NSMenu()
        if let version = updates.availableVersion {
            menu.addItem(item("Update to \(version)…", #selector(openReleasePage)))
            menu.addItem(.separator())
        }
        menu.addItem(item("Settings…", #selector(openSettings), key: ","))
        menu.addItem(item("Quit StatPeek", #selector(quitApp), key: "q"))

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func openReleasePage() { updates.openReleasePage() }
    @objc private func openSettings() { settingsWindow.show() }
    @objc private func quitApp() { NSApp.terminate(nil) }
}
