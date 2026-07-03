import Foundation

enum MemoryPressure: String, Equatable, Sendable, CaseIterable {
    case normal
    case warning
    case critical
    case unknown

    var displayName: String {
        switch self {
        case .normal: "Normal"
        case .warning: "Warning"
        case .critical: "Critical"
        case .unknown: "Unknown"
        }
    }
}

struct MemoryStats: Equatable, Sendable {
    let totalBytes: UInt64
    let availableBytes: UInt64
    let compressedBytes: UInt64
    let wiredBytes: UInt64
    let freeBytes: UInt64
    let pressure: MemoryPressure

    init(
        totalBytes: UInt64,
        availableBytes: UInt64,
        compressedBytes: UInt64,
        wiredBytes: UInt64,
        freeBytes: UInt64 = 0,
        pressure: MemoryPressure
    ) {
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.compressedBytes = compressedBytes
        self.wiredBytes = wiredBytes
        self.freeBytes = freeBytes
        self.pressure = pressure
    }

    var usedBytes: UInt64 {
        totalBytes > availableBytes ? totalBytes - availableBytes : 0
    }

    var usageRatio: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    /// Memory used by apps: everything that is neither wired, compressed, nor reclaimable.
    var appMemoryBytes: UInt64 {
        usedBytes.saturatingSubtract(wiredBytes).saturatingSubtract(compressedBytes)
    }
}

enum MemoryStatsCalculator {
    static func pressure(forUsageRatio ratio: Double) -> MemoryPressure {
        switch ratio {
        case 0.85...: .critical
        case 0.70...: .warning
        default: .normal
        }
    }

    /// Maps `kern.memorystatus_vm_pressure_level` sysctl values to a pressure state.
    /// The kernel reports 1 (normal), 2 (warning), 4 (critical).
    static func pressure(fromSysctlLevel level: Int32) -> MemoryPressure {
        switch level {
        case 1: .normal
        case 2: .warning
        case 4: .critical
        default: .unknown
        }
    }
}
