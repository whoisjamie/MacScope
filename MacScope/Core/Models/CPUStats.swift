import Foundation

struct CPUStats: Equatable, Sendable {
    let totalUsageRatio: Double
    let perCoreUsageRatios: [Double]

    init(totalUsageRatio: Double, perCoreUsageRatios: [Double]) {
        self.totalUsageRatio = totalUsageRatio.clampedToUnitInterval
        self.perCoreUsageRatios = perCoreUsageRatios.map(\.clampedToUnitInterval)
    }
}

struct CPUTickSample: Equatable, Sendable {
    let perCoreTicks: [CPUTicks]
}

struct CPUTicks: Equatable, Sendable {
    let user: UInt64
    let system: UInt64
    let nice: UInt64
    let idle: UInt64

    var total: UInt64 {
        user + system + nice + idle
    }

    func usageRatio(since previous: CPUTicks) -> Double {
        let idleDelta = idle.saturatingSubtract(previous.idle)
        let totalDelta = total.saturatingSubtract(previous.total)
        guard totalDelta > 0 else { return 0 }
        return 1.0 - (Double(idleDelta) / Double(totalDelta))
    }
}

enum CPUStatsCalculator {
    static func calculate(current: CPUTickSample, previous: CPUTickSample?) -> CPUStats {
        guard let previous, previous.perCoreTicks.count == current.perCoreTicks.count else {
            return CPUStats(totalUsageRatio: 0, perCoreUsageRatios: Array(repeating: 0, count: current.perCoreTicks.count))
        }

        let perCore = zip(current.perCoreTicks, previous.perCoreTicks).map { currentCore, previousCore in
            currentCore.usageRatio(since: previousCore)
        }

        let total = perCore.isEmpty ? 0 : perCore.reduce(0, +) / Double(perCore.count)
        return CPUStats(totalUsageRatio: total, perCoreUsageRatios: perCore)
    }
}
