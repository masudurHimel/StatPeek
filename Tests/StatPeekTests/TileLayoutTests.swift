import Testing

@testable import StatPeek

private let all = Set(StatKind.allCases)

@Test func aLoneTileIsAloneInItsRow() {
    let rows = TileLayout.standard.visibleRows(all.subtracting([.battery]))
    #expect(rows == [[.cpu], [.memory, .gpu], [.storage], [.network]])
}

@Test func rowsWithNothingToShowDisappear() {
    #expect(TileLayout.standard.visibleRows([.gpu]) == [[.gpu]])
    #expect(TileLayout.standard.visibleRows([]).isEmpty)
}

@Test func droppingBesideALoneTileMakesAPair() {
    var layout = TileLayout.standard
    layout.move(.network, to: .storage, zone: .trailing)
    #expect(layout.rows == [[.cpu], [.memory, .gpu], [.storage, .network], [.battery]])
    layout.move(.battery, to: .cpu, zone: .leading)
    #expect(layout.rows == [[.battery, .cpu], [.memory, .gpu], [.storage, .network]])
}

@Test func droppingOnAFullRowSwaps() {
    var layout = TileLayout.standard
    #expect(layout.rowIsFull(around: .gpu, moving: .cpu, shown: all))
    layout.move(.cpu, to: .gpu, zone: .swap)
    #expect(layout.rows == [[.gpu], [.memory, .cpu], [.storage], [.battery, .network]])
}

@Test func aTileCanChangeSidesInItsOwnRow() {
    var layout = TileLayout.standard
    #expect(!layout.rowIsFull(around: .memory, moving: .gpu, shown: all))
    layout.move(.gpu, to: .memory, zone: .leading)
    #expect(layout.rows[1] == [.gpu, .memory])
}

@Test func droppingAboveOrBelowMakesANewRow() {
    var layout = TileLayout.standard
    layout.move(.memory, to: .cpu, zone: .above)
    #expect(layout.rows == [[.memory], [.cpu], [.gpu], [.storage], [.battery, .network]])
    layout.move(.memory, to: .storage, zone: .below)
    #expect(layout.rows == [[.cpu], [.gpu], [.storage], [.memory], [.battery, .network]])
}

@Test func pairingNeverHidesAThirdTileInTheRow() {
    // Battery is off, so its row shows only Network and takes a partner.
    var layout = TileLayout.standard
    let shown = all.subtracting([.battery])
    #expect(!layout.rowIsFull(around: .network, moving: .cpu, shown: shown))
    layout.move(.cpu, to: .network, zone: .leading)
    #expect(layout.rows == [[.memory, .gpu], [.storage], [.cpu, .network], [.battery]])
    #expect(layout.visibleRows(all).allSatisfy { $0.count <= TileLayout.maxPerRow })
}

@Test func droppingATileOnItselfChangesNothing() {
    var layout = TileLayout.standard
    layout.move(.cpu, to: .cpu, zone: .above)
    #expect(layout == .standard)
}

@Test func dropZonesFollowThePointer() {
    #expect(DropZone.at(x: 0.5, y: 0.1, rowIsFull: false) == .above)
    #expect(DropZone.at(x: 0.5, y: 0.9, rowIsFull: true) == .below)
    #expect(DropZone.at(x: 0.2, y: 0.5, rowIsFull: false) == .leading)
    #expect(DropZone.at(x: 0.8, y: 0.5, rowIsFull: false) == .trailing)
    #expect(DropZone.at(x: 0.8, y: 0.5, rowIsFull: true) == .swap)
}

@Test func layoutSurvivesSaving() {
    var layout = TileLayout.standard
    layout.move(.network, to: .cpu, zone: .trailing)
    #expect(TileLayout(encoded: layout.encoded) == layout)
}

@Test func damagedLayoutsAreRepaired() {
    let layout = TileLayout(encoded: "cpu,cpu,nonsense|gpu,memory,storage||")
    #expect(layout.rows == [[.cpu], [.gpu, .memory], [.storage], [.battery], [.network]])
    #expect(TileLayout(encoded: "").rows.flatMap { $0 }.count == StatKind.allCases.count)
}
