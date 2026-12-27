import AppKit
import SwiftUI
import Testing

@testable import StatPeek

/// Draws the README images from the real views, with sample values. Runs only
/// through `bash Scripts/make-screenshots.sh`.
private let outputFolder = ProcessInfo.processInfo.environment["STATPEEK_SCREENSHOTS"]

@MainActor @Test(.enabled(if: outputFolder != nil))
func drawScreenshots() throws {
    _ = NSApplication.shared
    let history = [0.18, 0.22, 0.19, 0.31, 0.27, 0.24, 0.38, 0.33, 0.26, 0.29, 0.41, 0.35, 0.28, 0.24, 0.30, 0.26, 0.22,
                   0.27, 0.34, 0.29, 0.23, 0.21, 0.26, 0.44, 0.52, 0.39, 0.31, 0.27, 0.25, 0.22, 0.28, 0.33, 0.30, 0.24,
                   0.21, 0.19, 0.25, 0.29, 0.26, 0.23]
    let readings = Readings(
        cpu: 0.23, cores: [0.48, 0.41, 0.36, 0.29, 0.34, 0.26, 0.15, 0.09, 0.06, 0.03], memory: .init(used: 11_166_914_970, total: 17_179_869_184), gpu: 0.14,
        storage: .init(free: 188_000_000_000, total: 494_000_000_000),
        battery: .init(fraction: 0.82, status: "On battery"),
        network: .init(down: 2_400_000, up: 340_000)
    )
    let mac = MacInfo(title: "MacBook Pro, M2 Pro", cpuCores: "6 performance and 4 efficiency cores",
                      cpuCoresShort: "10 cores", gpuCores: "16 cores", efficiencyCores: [0, 1, 2, 3], coreCount: 10)

    for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        for (layoutName, hidden, moved) in [("panel", StatKind.battery, false), ("custom", .storage, true)] {
            let settings = AppSettings(defaults: MemoryDefaults())
            StatKind.allCases.forEach { settings.setShown($0, $0 != hidden) }
            if moved {
                settings.layout.move(.network, to: .cpu, zone: .above)
                settings.layout.move(.battery, to: .cpu, zone: .trailing)
            }
            let store = StatsStore(settings: settings, mac: mac, readings: readings, cpuHistory: history)
            let updates = UpdateModel(settings: settings, version: "0.1.0") { .upToDate }
            let state = PanelState()
            state.isPresented = true
            let panel = PanelRootView(store: store, settings: settings, updates: updates, state: state)
            try draw(panel, appearance, to: "\(layoutName)-\(name).png")
            if !moved {
                try draw(SettingsView(settings: settings, store: store, updates: updates)
                    .background(Color(nsColor: .windowBackgroundColor)), appearance, to: "settings-\(name).png")
            }
        }
    }
}

@MainActor private func draw(_ view: some View, _ appearance: NSAppearance.Name, to file: String) throws {
    let hosting = NSHostingView(rootView: view)
    let window = NSWindow(contentRect: .init(x: 0, y: 0, width: 430, height: 400), styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.appearance = NSAppearance(named: appearance)
    window.backgroundColor = .clear
    window.contentView = hosting
    window.setContentSize(hosting.fittingSize)
    RunLoop.main.run(until: Date().addingTimeInterval(0.6))
    hosting.layoutSubtreeIfNeeded()

    let size = hosting.bounds.size
    let image = try #require(NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    image.size = size
    hosting.cacheDisplay(in: hosting.bounds, to: image)
    let folder = URL(fileURLWithPath: try #require(outputFolder), isDirectory: true)
    try #require(image.representation(using: .png, properties: [:])).write(to: folder.appendingPathComponent(file))
}
