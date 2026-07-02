import Foundation

struct DiskStats: Equatable, Sendable {
    let totalCapacityBytes: UInt64
    let availableBytes: UInt64
    let readBytesPerSecond: UInt64
    let writeBytesPerSecond: UInt64

    var usedBytes: UInt64 {
        totalCapacityBytes > availableBytes ? totalCapacityBytes - availableBytes : 0
    }
}

