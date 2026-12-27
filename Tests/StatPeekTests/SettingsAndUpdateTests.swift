import Foundation
import Testing
import UpdateProtocol

@testable import StatPeek

@MainActor @Test func firstLaunchDefaults() {
    let settings = AppSettings(defaults: MemoryDefaults())
    #expect(settings.enabled == [.cpu, .memory, .gpu, .storage])
    #expect(settings.layout == .standard)
    #expect(settings.refreshInterval == 2)
    #expect(!settings.checksForUpdates)
}

@MainActor @Test func settingsAreRemembered() {
    let defaults = MemoryDefaults()
    let settings = AppSettings(defaults: defaults)
    settings.setShown(.network, true)
    settings.setShown(.gpu, false)
    settings.layout.move(.network, to: .cpu, zone: .trailing)
    settings.refreshInterval = 5

    let next = AppSettings(defaults: defaults)
    #expect(next.enabled == [.cpu, .memory, .storage, .network])
    #expect(next.layout == settings.layout)
    #expect(next.refreshInterval == 5)
}

@MainActor @Test func statsAreReadOnlyBetweenStartAndStop() {
    let store = StatsStore(settings: AppSettings(defaults: MemoryDefaults()))
    #expect(!store.isRunning && store.readings == Readings())
    store.start()
    #expect(store.isRunning && store.readings.memory != nil)
    #expect(store.readings.battery == nil && store.readings.network == nil)
    store.stop()
    #expect(!store.isRunning)
}

@MainActor @Test func everyValueIsThereAsSoonAsThePanelOpens() async throws {
    let settings = AppSettings(defaults: MemoryDefaults())
    settings.setShown(.network, true)
    let store = StatsStore(settings: settings)
    try await Task.sleep(for: .milliseconds(200))
    store.start()
    #expect(store.readings.cpu != nil && store.readings.network != nil)

    // Also when it is closed and opened again at once.
    store.stop()
    store.start()
    #expect(store.readings.cpu != nil && store.readings.network != nil)
    store.stop()
}

@MainActor @Test func theGraphKeepsItsTrend() async throws {
    let settings = AppSettings(defaults: MemoryDefaults())
    settings.cpuHistory = [0.1, 0.2, 0.3]  // from before a restart
    let store = StatsStore(settings: settings)
    #expect(store.cpuHistory == [0.1, 0.2, 0.3])

    try await Task.sleep(for: .milliseconds(200))
    store.start()
    store.stop()
    let closed = store.cpuHistory
    #expect(closed.count == 4 && closed.starts(with: [0.1, 0.2, 0.3]))
    #expect(settings.cpuHistory == closed)

    store.start()
    #expect(store.cpuHistory.starts(with: closed))
    store.stop()
}

@MainActor @Test func noUpdateCheckHappensUnlessAskedFor() async throws {
    let settings = AppSettings(defaults: MemoryDefaults())
    var checks = 0
    let updates = UpdateModel(settings: settings) {
        checks += 1
        return .available("9.0.0")
    }
    try await Task.sleep(for: .milliseconds(50))
    #expect(checks == 0)

    await updates.checkNow()
    #expect(checks == 1)
    #expect(updates.availableVersion == "9.0.0")

    // Turning on automatic checks right after one does not run another.
    settings.checksForUpdates = true
    try await Task.sleep(for: .milliseconds(50))
    #expect(checks == 1)
}

@MainActor @Test func turningOnAutomaticChecksRunsTheFirstOne() async throws {
    let settings = AppSettings(defaults: MemoryDefaults())
    var checks = 0
    let updates = UpdateModel(settings: settings) {
        checks += 1
        return .upToDate
    }
    settings.checksForUpdates = true
    try await Task.sleep(for: .milliseconds(100))
    #expect(checks == 1)
    #expect(updates.result == .upToDate)
}

@Test func versionsCompareByNumber() {
    #expect(UpdateChecker.isNewer("v0.10.0", than: "0.9.0"))
    #expect(!UpdateChecker.isNewer("v1.0", than: "1.0.0"))
    #expect(!UpdateChecker.isNewer("v0.1.0", than: "0.2.0"))
    #expect(UpdateChecker.result(tag: "v1.2.0", current: "1.1.0") == .available("1.2.0"))
    #expect(UpdateChecker.result(tag: "v1.1.0", current: "1.1.0") == .upToDate)
    #expect(UpdateChecker.result(tag: "nightly", current: "1.0") == .failed("The latest release has an unreadable version."))
}

@Test func automaticChecksRunOnceADay() {
    let now = Date()
    #expect(UpdateChecker.isDue(last: nil, now: now))
    #expect(!UpdateChecker.isDue(last: now.addingTimeInterval(-3600), now: now))
    #expect(UpdateChecker.isDue(last: now.addingTimeInterval(-86_400), now: now))
}

@Test func theReleaseTagComesFromTheRedirect() {
    let base = "https://github.com/masudurHimel/StatPeek/releases"
    #expect(ReleaseLink.tag(from: base + "/tag/v1.2.0") == "v1.2.0")
    // Where GitHub points when nothing has been released.
    #expect(ReleaseLink.tag(from: base) == nil)
    #expect(ReleaseLink.tag(from: nil) == nil)
}
