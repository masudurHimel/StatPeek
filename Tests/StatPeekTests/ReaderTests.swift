import Foundation
import Testing

@testable import StatPeek

@Test func cpuLoadIsTheBusyShareBetweenReadings() {
    let old = CPUReader.Ticks(busy: 100, idle: 100)
    #expect(CPUReader.load(from: old, to: .init(busy: 125, idle: 175)) == 0.25)
    #expect(CPUReader.load(from: old, to: old) == nil)
    #expect(CPUReader.load(from: old, to: .init(busy: 5, idle: 175)) == nil)
}

@Test func networkRateDividesByTime() {
    let old = NetworkReader.Counters(received: 1000, sent: 500)
    let new = NetworkReader.Counters(received: 5000, sent: 1500)
    #expect(NetworkReader.rate(from: old, to: new, seconds: 2) == NetworkRate(down: 2000, up: 500))
    #expect(NetworkReader.rate(from: old, to: new, seconds: 0) == nil)
    // An adapter that was reset counts from zero again.
    #expect(NetworkReader.rate(from: new, to: old, seconds: 1) == NetworkRate(down: 0, up: 0))
}

@Test func batteryStatusIsReadable() {
    #expect(BatteryReader.status(charging: true, charged: false, onPower: true) == "Charging")
    #expect(BatteryReader.status(charging: false, charged: true, onPower: true) == "Charged")
    #expect(BatteryReader.status(charging: false, charged: false, onPower: true) == "Plugged in")
    #expect(BatteryReader.status(charging: false, charged: false, onPower: false) == "On battery")
}

@Test func valuesAreFormattedForPeople() {
    #expect(Format.percent(0.236) == "24%")
    #expect(Format.percent(1.4) == "100%")
    #expect(Format.memory(11_811_160_064) == "11.0")
    #expect(Format.wholeMemory(17_179_869_184) == "16 GB")
    #expect(Format.storage(188_400_000_000) == "188 GB")
    #expect(Format.storage(1_990_000_000_000) == "1.99 TB")
    #expect(Format.rate(0) == "0 KB/s")
    #expect(Format.rate(340_000) == "340 KB/s")
    #expect(Format.rate(2_400_000) == "2.4 MB/s")
}

@Test func thisMacReportsSensibleValues() throws {
    let memory = try #require(MemoryReader.read())
    #expect(memory.used > 0 && memory.used < memory.total)
    let storage = try #require(StorageReader.read())
    #expect(storage.free > 0 && storage.free < storage.total)
    #expect(NetworkReader.counters() != nil)

    var cpu = CPUReader()
    let first = cpu.read()
    #expect(first == nil)
    Thread.sleep(forTimeInterval: 0.3)
    let second = cpu.read()
    let load = try #require(second)
    #expect((0...1).contains(load))

    var cores = CoreReader()
    _ = cores.read()
    Thread.sleep(forTimeInterval: 0.3)
    let reading = cores.read()
    let loads = try #require(reading)
    #expect(loads.count == ProcessInfo.processInfo.processorCount)
    #expect(loads.allSatisfy { (0...1).contains($0) })
    #expect(CoreReader.efficiencyCores().allSatisfy { $0 < loads.count })
}
