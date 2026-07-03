import Foundation

enum PowerSource: String, Equatable, Sendable {
    case battery
    case powerAdapter
    case ups
    case unknown
}

enum BatteryCondition: String, Equatable, Sendable {
    case normal
    case serviceRecommended
    case unknown
}

struct BatteryStats: Equatable, Sendable {
    let percentage: Double?
    let isCharging: Bool
    let powerSource: PowerSource
    let cycleCount: Int?
    let condition: BatteryCondition
    let timeToEmpty: Int?

    init(percentage: Double?, isCharging: Bool, powerSource: PowerSource, cycleCount: Int? = nil, condition: BatteryCondition = .unknown, timeToEmpty: Int? = nil) {
        self.percentage = percentage?.clampedToUnitInterval
        self.isCharging = isCharging
        self.powerSource = powerSource
        self.cycleCount = cycleCount
        self.condition = condition
        self.timeToEmpty = timeToEmpty
    }
}

