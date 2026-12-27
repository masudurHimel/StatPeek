import Foundation

/// One pass over the stats that are switched on. A nil value has not been
/// measured yet, or is not available on this Mac.
struct Readings: Equatable {
    var cpu: Double?
    /// The load of each core, in the order macOS numbers them.
    var cores: [Double]?
    var memory: MemoryReading?
    var gpu: Double?
    var storage: StorageReading?
    var battery: BatteryReading?
    var network: NetworkRate?
}

struct MemoryReading: Equatable {
    var used: UInt64
    var total: UInt64
    var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }
}

struct StorageReading: Equatable {
    var free: Int64
    var total: Int64
    var used: Int64 { max(0, total - free) }
    var fraction: Double { total == 0 ? 0 : Double(used) / Double(total) }
}

struct BatteryReading: Equatable {
    var fraction: Double
    var status: String
}

/// Bytes per second.
struct NetworkRate: Equatable {
    var down: Double
    var up: Double
}

enum Format {
    static func percent(_ fraction: Double) -> String {
        "\(Int((min(max(fraction, 0), 1) * 100).rounded()))%"
    }

    /// Memory, in the 1024-based units Apple uses for RAM.
    static func memory(_ bytes: UInt64) -> String {
        String(format: "%.1f", Double(bytes) / 1_073_741_824)
    }

    static func wholeMemory(_ bytes: UInt64) -> String {
        "\(Int((Double(bytes) / 1_073_741_824).rounded())) GB"
    }

    /// Storage, in the 1000-based units Finder uses.
    static func storage(_ bytes: Int64) -> String {
        let gigabytes = Double(bytes) / 1e9
        return gigabytes >= 1000 ? String(format: "%.2f TB", gigabytes / 1000) : "\(Int(gigabytes.rounded())) GB"
    }

    static func rate(_ bytesPerSecond: Double) -> String {
        let value = max(0, bytesPerSecond)
        if value >= 999_500_000 { return String(format: "%.1f GB/s", value / 1e9) }
        if value >= 999_500 { return String(format: "%.1f MB/s", value / 1e6) }
        return "\(Int((value / 1000).rounded())) KB/s"
    }
}
