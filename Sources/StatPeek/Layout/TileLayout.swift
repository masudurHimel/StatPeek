import Foundation

/// A stat the panel can show as a tile.
enum StatKind: String, CaseIterable, Identifiable {
    case cpu, memory, gpu, storage, battery, network

    var id: String { rawValue }

    var label: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "Memory"
        case .gpu: return "GPU"
        case .storage: return "Storage"
        case .battery: return "Battery"
        case .network: return "Network speed"
        }
    }

    var isOnByDefault: Bool {
        switch self {
        case .cpu, .memory, .gpu, .storage: return true
        case .battery, .network: return false
        }
    }
}

/// Where a dragged tile lands relative to the tile under the pointer.
enum DropZone: Equatable {
    /// A new row above or below.
    case above, below
    /// Beside the target, sharing its row.
    case leading, trailing
    /// Trade places, because the target's row is already full.
    case swap

    /// - Parameters:
    ///   - x, y: pointer position inside the target tile, each from 0 to 1.
    ///   - rowIsFull: the target's row shows two tiles besides the dragged one.
    static func at(x: Double, y: Double, rowIsFull: Bool) -> DropZone {
        if y < 0.25 { return .above }
        if y > 0.75 { return .below }
        if rowIsFull { return .swap }
        return x < 0.5 ? .leading : .trailing
    }
}

/// The order of the tiles, as rows. A row shows at most two tiles, and a tile
/// alone in its row takes the full width. Hidden tiles keep their place, so
/// turning one back on puts it where it was.
struct TileLayout: Equatable {
    static let maxPerRow = 2
    static let standard = TileLayout(rows: [[.cpu], [.memory, .gpu], [.storage], [.battery, .network]])

    private(set) var rows: [[StatKind]]

    init(rows: [[StatKind]]) {
        // Saved data may be old or edited by hand: drop repeats, split long
        // rows, and add any stat that is missing.
        var seen = Set<StatKind>()
        var clean: [[StatKind]] = []
        for row in rows {
            let unique = row.filter { seen.insert($0).inserted }
            for start in stride(from: 0, to: unique.count, by: Self.maxPerRow) {
                clean.append(Array(unique[start..<min(start + Self.maxPerRow, unique.count)]))
            }
        }
        clean += StatKind.allCases.filter { !seen.contains($0) }.map { [$0] }
        self.rows = clean
    }

    func visibleRows(_ shown: Set<StatKind>) -> [[StatKind]] {
        rows.map { $0.filter(shown.contains) }.filter { !$0.isEmpty }
    }

    /// Whether the row holding `target` already shows two tiles besides `moving`.
    func rowIsFull(around target: StatKind, moving: StatKind, shown: Set<StatKind>) -> Bool {
        let row = rows.first { $0.contains(target) } ?? []
        return row.filter { shown.contains($0) && $0 != moving }.count >= Self.maxPerRow
    }

    mutating func move(_ moving: StatKind, to target: StatKind, zone: DropZone) {
        guard moving != target else { return }
        if zone == .swap {
            rows = rows.map { $0.map { $0 == moving ? target : $0 == target ? moving : $0 } }
            return
        }

        var next = rows.map { $0.filter { $0 != moving } }
        guard let index = next.firstIndex(where: { $0.contains(target) }) else { return }
        switch zone {
        case .above:
            next.insert([moving], at: index)
        case .below:
            next.insert([moving], at: index + 1)
        case .leading, .trailing:
            // Anything else in this row is a hidden tile. It moves to a row of
            // its own so the pair never becomes three when it is shown again.
            let displaced = next[index].filter { $0 != target }
            next[index] = zone == .leading ? [moving, target] : [target, moving]
            if !displaced.isEmpty { next.insert(displaced, at: index + 1) }
        case .swap:
            break
        }
        rows = next.filter { !$0.isEmpty }
    }

    // MARK: - Storage

    /// "cpu|memory,gpu|storage"
    var encoded: String {
        rows.map { $0.map(\.rawValue).joined(separator: ",") }.joined(separator: "|")
    }

    init(encoded: String) {
        self.init(rows: encoded.split(separator: "|").map { row in
            row.split(separator: ",").compactMap { StatKind(rawValue: String($0)) }
        }.filter { !$0.isEmpty })
    }
}
