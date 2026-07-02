import Foundation

enum MemoryPressure: String, Equatable, Sendable, CaseIterable {
    case normal
    case warning
    case critical
    case unknown
}

struct MemoryStats: Equatable, Sendable {
    let totalBytes: UInt64
    let availableBytes: UInt64
    let compressedBytes: UInt64
    let wiredBytes: UInt64
    let pressure: MemoryPressure

    var usedBytes: UInt64 {
        totalBytes > availableBytes ? totalBytes - availableBytes : 0
    }

    var usageRatio: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }
}

enum MemoryStatsCalculator {
    static func pressure(forUsageRatio ratio: Double) -> MemoryPressure {
        if ratio >= 0.90 {
            return .critical
        }

        if ratio >= 0.80 {
            return .warning
        }

        return .normal
    }
}
