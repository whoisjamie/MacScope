import Foundation

enum PowerSource: String, Equatable, Sendable {
    case battery
    case powerAdapter
    case ups
    case unknown
}

struct BatteryStats: Equatable, Sendable {
    let percentage: Double?
    let isCharging: Bool
    let powerSource: PowerSource

    init(percentage: Double?, isCharging: Bool, powerSource: PowerSource) {
        self.percentage = percentage?.clampedToUnitInterval
        self.isCharging = isCharging
        self.powerSource = powerSource
    }
}

