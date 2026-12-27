import AppKit
import SwiftUI

/// The card: header, tiles and three buttons.
struct PanelRootView: View {
    static let width: CGFloat = 348

    @ObservedObject var store: StatsStore
    @ObservedObject var settings: AppSettings
    @ObservedObject var updates: UpdateModel
    @ObservedObject var state: PanelState
    var onOpenSettings: () -> Void = {}
    var onHeightChange: (CGFloat) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        card
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeightChange($0) }
            .compositingGroup()
            .scaleEffect(state.isPresented || reduceMotion ? 1 : 0.88, anchor: .top)
            .offset(y: state.isPresented || reduceMotion ? 0 : -12)
            .opacity(state.isPresented ? 1 : 0)
            .animation(.spring(response: 0.3, dampingFraction: 0.84), value: state.isPresented)
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
    }

    private var card: some View {
        VStack(spacing: 12) {
            header
            TileGrid(store: store, settings: settings)
            footer
        }
        .padding(14)
        .frame(width: Self.width)
        .background(Palette.panel)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.primary.opacity(0.1)))
    }

    private var header: some View {
        HStack(spacing: 11) {
            LogoBadge()
            VStack(alignment: .leading, spacing: 1) {
                Text("StatPeek").font(.system(size: 15, weight: .semibold))
                Text(store.mac.title).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            if let version = updates.availableVersion {
                Button("Update to \(version)") { updates.openReleasePage() }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button("Settings", action: onOpenSettings)
            Spacer()
            Button("Activity Monitor") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .buttonStyle(FooterButtonStyle())
    }
}

private struct FooterButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(.primary.opacity(configuration.isPressed ? 0.14 : isHovered ? 0.08 : 0),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

enum Palette {
    static let panel = dynamic(light: NSColor(srgbRed: 0.953, green: 0.961, blue: 0.976, alpha: 1),
                               dark: NSColor(srgbRed: 0.141, green: 0.153, blue: 0.180, alpha: 1))
    static let tile = dynamic(light: .white,
                              dark: NSColor(srgbRed: 0.196, green: 0.212, blue: 0.247, alpha: 1))
    static let track = dynamic(light: NSColor(srgbRed: 0.882, green: 0.898, blue: 0.922, alpha: 1),
                               dark: NSColor(srgbRed: 0.278, green: 0.298, blue: 0.341, alpha: 1))

    /// Blue when calm, orange above 70%, red above 85%.
    static func load(_ fraction: Double) -> Color {
        fraction > 0.85 ? .red : fraction > 0.7 ? .orange : .blue
    }

    private static func dynamic(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light })
    }
}
