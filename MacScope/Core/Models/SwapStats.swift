import Foundation

struct SwapStats: Equatable, Sendable {
    let totalBytes: UInt64
    let usedBytes: UInt64

    var usageRatio: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }
}

