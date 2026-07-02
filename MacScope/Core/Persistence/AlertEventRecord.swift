import Foundation
import SwiftData

@Model
final class AlertEventRecord {
    var ruleID: UUID
    var triggeredAt: Date
    var metricRawValue: String
    var observedValue: Double

    init(event: AlertEvent) {
        self.ruleID = event.ruleID
        self.triggeredAt = event.triggeredAt
        self.metricRawValue = event.metric.rawValue
        self.observedValue = event.observedValue
    }
}

