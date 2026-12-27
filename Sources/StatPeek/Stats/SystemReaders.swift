import Darwin
import Foundation
import IOKit
import IOKit.ps

// Every value here is read from macOS on this Mac. Nothing in this file, or in
// this app, opens a network connection.

/// CPU load between two readings, across all cores.
struct CPUReader {
    struct Ticks: Equatable {
        var busy: UInt64
        var idle: UInt64
    }

    private static let host = mach_host_self()
    private var last: Ticks?

    mutating func read() -> Double? {
        guard let now = Self.ticks() else { return nil }
        defer { last = now }
        return last.flatMap { Self.load(from: $0, to: now) }
    }

    /// Nil when nothing has passed, or in the rare reading where one of the
    /// kernel's 32-bit counters has started again from zero.
    static func load(from old: Ticks, to new: Ticks) -> Double? {
        guard new.busy >= old.busy, new.idle >= old.idle else { return nil }
        let busy = new.busy - old.busy, idle = new.idle - old.idle
        guard busy + idle > 0 else { return nil }
        return Double(busy) / Double(busy + idle)
    }

    private static func ticks() -> Ticks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        // cpu_ticks: user, system, idle, nice
        let t = info.cpu_ticks
        return Ticks(busy: UInt64(t.0) + UInt64(t.1) + UInt64(t.3), idle: UInt64(t.2))
    }
}

/// The load of each core between two readings.
struct CoreReader {
    private static let host = mach_host_self()
    private var last: [CPUReader.Ticks]?

    mutating func read() -> [Double]? {
        guard let now = Self.ticks() else { return nil }
        defer { last = now }
        guard let last, last.count == now.count else { return nil }
        return zip(last, now).map { CPUReader.load(from: $0, to: $1) ?? 0 }
    }

    private static func ticks() -> [CPUReader.Ticks]? {
        var cores: natural_t = 0
        var info: processor_info_array_t?
        var count: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cores, &info, &count) == KERN_SUCCESS, let info
        else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)),
                          vm_size_t(Int(count) * MemoryLayout<integer_t>.stride))
        }
        return (0..<Int(cores)).map { core in
            func value(_ state: Int32) -> UInt64 {
                UInt64(UInt32(bitPattern: info[core * Int(CPU_STATE_MAX) + Int(state)]))
            }
            return CPUReader.Ticks(busy: value(CPU_STATE_USER) + value(CPU_STATE_SYSTEM) + value(CPU_STATE_NICE),
                                   idle: value(CPU_STATE_IDLE))
        }
    }

    /// The numbers of the efficiency cores. Empty on a Mac with one kind of core.
    static func efficiencyCores() -> Set<Int> {
        let cpus = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard cpus != 0 else { return [] }
        defer { IOObjectRelease(cpus) }
        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(cpus, "IODeviceTree", &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var found: Set<Int> = []
        while case let core = IOIteratorNext(iterator), core != 0 {
            defer { IOObjectRelease(core) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(core, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            guard let type = property("cluster-type") as? Data, type.first == UInt8(ascii: "E"),
                  let number = property("logical-cpu-id") as? NSNumber else { continue }
            found.insert(number.intValue)
        }
        return found
    }
}

enum MemoryReader {
    private static let host = mach_host_self()

    /// Matches "Memory Used" in Activity Monitor: app memory, wired memory and
    /// compressed memory.
    static func read() -> MemoryReading? {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let internalPages = UInt64(info.internal_page_count)
        let purgeable = UInt64(info.purgeable_count)
        let app = internalPages > purgeable ? internalPages - purgeable : 0
        let pages = app + UInt64(info.wire_count) + UInt64(info.compressor_page_count)
        return MemoryReading(used: pages * UInt64(getpagesize()), total: ProcessInfo.processInfo.physicalMemory)
    }
}

enum GPUReader {
    /// Apple does not document these keys. If they are missing, the GPU tile
    /// hides itself.
    static func read() -> Double? {
        accelerators().compactMap { entry -> Double? in
            guard let stats = entry["PerformanceStatistics"] as? [String: Any],
                  let value = (stats["Device Utilization %"] ?? stats["GPU Activity(%)"]) as? NSNumber
            else { return nil }
            return value.doubleValue / 100
        }.max()
    }

    static func coreCount() -> Int? {
        accelerators().compactMap { ($0["gpu-core-count"] as? NSNumber)?.intValue }.max()
    }

    private static func accelerators() -> [[String: Any]] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS
        else { return [] }
        defer { IOObjectRelease(iterator) }

        var found: [[String: Any]] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            var entry: [String: Any] = [:]
            for key in ["PerformanceStatistics", "gpu-core-count"] {
                entry[key] = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            found.append(entry)
        }
        return found
    }
}

enum StorageReader {
    static func read() -> StorageReading? {
        // A fresh URL each time: URL caches resource values.
        let url = URL(fileURLWithPath: "/")
        guard let values = try? url.resourceValues(forKeys: [
            .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
        ]), let total = values.volumeTotalCapacity else { return nil }
        // "Important usage" is what Finder shows: it counts space macOS can
        // clear on demand. It reads 0 when macOS cannot work it out.
        let important = values.volumeAvailableCapacityForImportantUsage ?? 0
        let free = important > 0 ? important : Int64(values.volumeAvailableCapacity ?? 0)
        return StorageReading(free: free, total: Int64(total))
    }
}

enum BatteryReader {
    /// Nil on a Mac without a battery.
    static func read() -> BatteryReading? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = details[kIOPSCurrentCapacityKey] as? Int,
                  let max = details[kIOPSMaxCapacityKey] as? Int, max > 0
            else { continue }
            return BatteryReading(
                fraction: Double(current) / Double(max),
                status: status(
                    charging: details[kIOPSIsChargingKey] as? Bool ?? false,
                    charged: details[kIOPSIsChargedKey] as? Bool ?? false,
                    onPower: details[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
                )
            )
        }
        return nil
    }

    static func status(charging: Bool, charged: Bool, onPower: Bool) -> String {
        if charged { return "Charged" }
        if charging { return "Charging" }
        return onPower ? "Plugged in" : "On battery"
    }
}

/// Network speed, from the byte counters macOS already keeps for Wi-Fi and
/// Ethernet. Reading them sends nothing.
struct NetworkReader {
    struct Counters: Equatable {
        var received: UInt64
        var sent: UInt64
    }

    private var last: (counters: Counters, time: TimeInterval)?

    mutating func read(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> NetworkRate? {
        guard let counters = Self.counters() else { return nil }
        defer { last = (counters, now) }
        return last.flatMap { Self.rate(from: $0.counters, to: counters, seconds: now - $0.time) }
    }

    static func rate(from old: Counters, to new: Counters, seconds: TimeInterval) -> NetworkRate? {
        guard seconds > 0 else { return nil }
        // Counters start again when an adapter is unplugged or reset.
        let down = new.received >= old.received ? new.received - old.received : 0
        let up = new.sent >= old.sent ? new.sent - old.sent : 0
        return NetworkRate(down: Double(down) / seconds, up: Double(up) / seconds)
    }

    static func counters() -> Counters? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, 6, nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, 6, &buffer, &length, nil, 0) == 0 else { return nil }

        var total = Counters(received: 0, sent: 0)
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { break }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= length {
                    let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    // "en" is Wi-Fi and Ethernet. VPN tunnels run over those,
                    // so counting them too would double the numbers.
                    if name(of: message.ifm_index).hasPrefix("en") {
                        total.received += message.ifm_data.ifi_ibytes
                        total.sent += message.ifm_data.ifi_obytes
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return total
    }

    private static func name(of index: UInt16) -> String {
        var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
        return if_indextoname(UInt32(index), &name) == nil ? "" : String(cString: name)
    }
}

/// Facts about this Mac that do not change while the app runs.
struct MacInfo {
    var title: String
    var cpuCores: String
    var cpuCoresShort: String
    var gpuCores: String?
    var efficiencyCores: Set<Int> = []
    var coreCount = ProcessInfo.processInfo.processorCount

    static let current = MacInfo(
        title: [model(), sysctlString("machdep.cpu.brand_string")?.replacingOccurrences(of: "Apple ", with: "")]
            .compactMap { $0 }.joined(separator: ", "),
        cpuCores: coreSummary(),
        cpuCoresShort: "\(ProcessInfo.processInfo.processorCount) cores",
        gpuCores: GPUReader.coreCount().map { "\($0) cores" },
        efficiencyCores: CoreReader.efficiencyCores()
    )

    private static func coreSummary() -> String {
        // Apple silicon has more than one kind of core, and names each kind.
        let kinds = (0..<(sysctlInt("hw.nperflevels") ?? 0)).compactMap { level -> String? in
            guard let count = sysctlInt("hw.perflevel\(level).physicalcpu"),
                  let name = sysctlString("hw.perflevel\(level).name") else { return nil }
            return "\(count) \(name.lowercased())"
        }
        return kinds.count > 1
            ? kinds.joined(separator: " and ") + " cores"
            : "\(ProcessInfo.processInfo.processorCount) cores"
    }

    /// "MacBook Pro", from "MacBook Pro (14-inch, 2023)".
    private static func model() -> String {
        let entry = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product")
        guard entry != 0 else { return "Mac" }
        defer { IOObjectRelease(entry) }
        guard let data = IORegistryEntryCreateCFProperty(entry, "product-name" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Data else { return "Mac" }
        let name = String(decoding: data.prefix { $0 != 0 }, as: UTF8.self)
        return name.components(separatedBy: " (").first.flatMap { $0.isEmpty ? nil : $0 } ?? "Mac"
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var value = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return String(cString: value)
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
    }
}
