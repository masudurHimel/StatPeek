import SwiftUI

/// Rows of one or two tiles. Hold Command and drag a tile to move it.
struct TileGrid: View {
    @ObservedObject var store: StatsStore
    @ObservedObject var settings: AppSettings

    private struct Drag: Equatable {
        var kind: StatKind
        var offset: CGSize
        var target: StatKind?
        var zone: DropZone?
    }

    @State private var drag: Drag?
    @State private var frames: [StatKind: CGRect] = [:]

    private static let space = "tiles"
    private static let gap: CGFloat = 10

    var body: some View {
        let rows = settings.layout.visibleRows(store.shown)
        VStack(spacing: Self.gap) {
            if rows.isEmpty {
                Text("Nothing selected. Turn on a stat in Settings.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 34)
            }
            ForEach(rows, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(row) { kind in
                        tile(kind, isWide: row.count == 1)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .zIndex(drag.map { row.contains($0.kind) } == true ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity)
        .coordinateSpace(name: Self.space)
    }

    private func tile(_ kind: StatKind, isWide: Bool) -> some View {
        let isDragged = drag?.kind == kind
        return TileView(kind: kind, isWide: isWide, readings: store.readings, history: store.cpuHistory, mac: store.mac)
            .overlay { if let drag, drag.target == kind, let zone = drag.zone { DropMark(zone: zone, gap: Self.gap) } }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frames[kind] = $0 }
            .shadow(color: .black.opacity(isDragged ? 0.3 : 0), radius: 12, y: 6)
            .opacity(isDragged ? 0.94 : 1)
            .offset(isDragged ? drag?.offset ?? .zero : .zero)
            .zIndex(isDragged ? 1 : 0)
            .gesture(
                DragGesture(minimumDistance: 3, coordinateSpace: .named(Self.space))
                    .modifiers(.command)
                    .onChanged { value in update(kind, value) }
                    .onEnded { _ in drop() }
            )
    }

    private func update(_ kind: StatKind, _ value: DragGesture.Value) {
        var next = Drag(kind: kind, offset: value.translation)
        let shown = store.shown
        if let (target, frame) = frames.first(where: { $0.key != kind && shown.contains($0.key) && $0.value.contains(value.location) }) {
            next.target = target
            next.zone = .at(
                x: (value.location.x - frame.minX) / frame.width,
                y: (value.location.y - frame.minY) / frame.height,
                rowIsFull: settings.layout.rowIsFull(around: target, moving: kind, shown: shown)
            )
        }
        drag = next
    }

    private func drop() {
        defer { drag = nil }
        guard let drag, let target = drag.target, let zone = drag.zone else { return }
        settings.layout.move(drag.kind, to: target, zone: zone)
    }
}

/// Shows where the tile will land: a line at an edge, or a ring for a swap.
private struct DropMark: View {
    var zone: DropZone
    var gap: CGFloat

    var body: some View {
        let inset = -(gap / 2 + 2)
        switch zone {
        case .swap:
            RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.blue, lineWidth: 3)
        case .above: line(.top).padding(.top, inset)
        case .below: line(.bottom).padding(.bottom, inset)
        case .leading: line(.leading).padding(.leading, inset)
        case .trailing: line(.trailing).padding(.trailing, inset)
        }
    }

    private func line(_ edge: Alignment) -> some View {
        let isHorizontal = edge == .top || edge == .bottom
        return Capsule().fill(.blue)
            .frame(width: isHorizontal ? nil : 4, height: isHorizontal ? 4 : nil)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
    }
}
