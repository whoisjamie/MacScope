import Foundation

enum MetricKind: String, Codable, Equatable, Sendable, CaseIterable {
    case cpuUsage
    case memoryUsage
    case swapUsage
    case diskRead
    case diskWrite
    case networkDownload
    case networkUpload
}

struct MetricSample: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let capturedAt: Date
    let metric: MetricKind
    let value: Double

    init(id: UUID = UUID(), capturedAt: Date, metric: MetricKind, value: Double) {
        self.id = id
        self.capturedAt = capturedAt
        self.metric = metric
        self.value = value
    }
}
