import Foundation
import SwiftData

@Model
final class MetricSampleRecord {
    var capturedAt: Date
    var metricRawValue: String
    var value: Double

    init(capturedAt: Date, metric: MetricKind, value: Double) {
        self.capturedAt = capturedAt
        self.metricRawValue = metric.rawValue
        self.value = value
    }

    var metric: MetricKind? {
        MetricKind(rawValue: metricRawValue)
    }
}

