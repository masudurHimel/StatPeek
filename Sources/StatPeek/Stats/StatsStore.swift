import Foundation

/// Reads the stats that are switched on while the panel is open.
///
/// CPU load and network speed compare two moments. So that both have a value as
/// soon as the panel opens, their counters are noted once at launch and once
/// when the panel closes. Nothing runs in between.
///
/// The CPU graph carries on from where it was when the panel last closed, also
/// after a restart.
@MainActor
final class StatsStore: ObservableObject {
    static let historyLength = 40

    @Published private(set) var readings: Readings
    @Published private(set) var cpuHistory: [Double]

    let mac: MacInfo
    /// Stats this Mac cannot report, such as the battery on a Mac mini.
    let unavailable: Set<StatKind>

    private let settings: AppSettings
    private var cpu = CPUReader()
    private var cores = CoreReader()
    private var network = NetworkReader()
    private var timer: Timer?

    var isRunning: Bool { timer != nil }

    init(settings: AppSettings) {
        self.settings = settings
        readings = Readings()
        cpuHistory = settings.cpuHistory.suffix(Self.historyLength)
        mac = .current
        unavailable = Set([
            BatteryReader.read() == nil ? StatKind.battery : nil,
            GPUReader.read() == nil ? .gpu : nil,
        ].compactMap { $0 })
        noteCounters()
        settings.onRefreshIntervalChange = { [weak self] in
            guard let self, self.isRunning else { return }
            self.schedule()
        }
    }

    /// Fixed values, for screenshots and tests.
    init(settings: AppSettings, mac: MacInfo, readings: Readings, cpuHistory: [Double]) {
        self.settings = settings
        self.mac = mac
        self.readings = readings
        self.cpuHistory = cpuHistory
        unavailable = []
    }

    var shown: Set<StatKind> { settings.enabled.subtracting(unavailable) }

    func start() {
        guard !isRunning else { return }
        // The first values cover the time since the counters were noted. A
        // second reading follows quickly, so the panel shows this moment.
        read()
        schedule()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, self.isRunning else { return }
            self.read()
        }
    }

    func stop() {
        guard isRunning else { return }
        timer?.invalidate()
        timer = nil
        noteCounters()
        settings.cpuHistory = cpuHistory
    }

    private func noteCounters() {
        _ = cpu.read()
        _ = cores.read()
        _ = network.read()
    }

    private func schedule() {
        timer?.invalidate()
        let interval = TimeInterval(settings.refreshInterval)
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.read() }
        }
        timer.tolerance = interval * 0.1
        // .common keeps the numbers moving during a drag.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func read() {
        let shown = self.shown
        var next = Readings()
        if shown.contains(.cpu) {
            next.cpu = cpu.read() ?? readings.cpu
            next.cores = cores.read() ?? readings.cores
            if let load = next.cpu { cpuHistory = (cpuHistory + [load]).suffix(Self.historyLength) }
        }
        if shown.contains(.memory) { next.memory = MemoryReader.read() }
        if shown.contains(.gpu) { next.gpu = GPUReader.read() }
        if shown.contains(.storage) { next.storage = StorageReader.read() }
        if shown.contains(.battery) { next.battery = BatteryReader.read() }
        if shown.contains(.network) { next.network = network.read() ?? readings.network }
        readings = next
    }
}
