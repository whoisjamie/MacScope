import Foundation

enum AlertComparison: String, Codable, Equatable, Sendable {
    case greaterThanOrEqual
    case lessThanOrEqual
}

struct AlertRule: Identifiable, Equatable, Sendable {
    let id: UUID
    var metric: MetricKind
    var threshold: Double
    var comparison: AlertComparison
    var isEnabled: Bool

    init(
        id: UUID = UUID(),
        metric: MetricKind,
        threshold: Double,
        comparison: AlertComparison,
        isEnabled: Bool = true
    ) {
        self.id = id
        self.metric = metric
        self.threshold = threshold
        self.comparison = comparison
        self.isEnabled = isEnabled
    }

    func isTriggered(by sample: MetricSample) -> Bool {
        guard isEnabled, sample.metric == metric else { return false }

        switch comparison {
        case .greaterThanOrEqual:
            return sample.value >= threshold
        case .lessThanOrEqual:
            return sample.value <= threshold
        }
    }
}

struct AlertEvaluator: Sendable {
    var rules: [AlertRule]

    func events(for samples: [MetricSample], at date: Date = .now) -> [AlertEvent] {
        rules.flatMap { rule in
            samples.compactMap { sample in
                guard rule.isTriggered(by: sample) else { return nil }
                return AlertEvent(
                    ruleID: rule.id,
                    triggeredAt: date,
                    metric: sample.metric,
                    observedValue: sample.value
                )
            }
        }
    }
}
