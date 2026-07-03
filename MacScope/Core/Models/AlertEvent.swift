import Foundation

struct AlertEvent: Identifiable, Equatable, Sendable, Codable {
    let id: UUID
    let ruleID: UUID
    let triggeredAt: Date
    let metric: MetricKind
    let observedValue: Double

    init(id: UUID = UUID(), ruleID: UUID, triggeredAt: Date, metric: MetricKind, observedValue: Double) {
        self.id = id
        self.ruleID = ruleID
        self.triggeredAt = triggeredAt
        self.metric = metric
        self.observedValue = observedValue
    }
}

