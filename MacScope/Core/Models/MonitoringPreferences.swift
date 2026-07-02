import Foundation
import Observation

@Observable
@MainActor
final class MonitoringPreferences {
    var refreshIntervalSeconds: Int
    var alertsEnabled: Bool
    var historyRetentionSeconds: Int
    var cpuAlertThreshold: Double
    var memoryAlertThreshold: Double
    var swapAlertThreshold: Double

    init(
        refreshIntervalSeconds: Int,
        alertsEnabled: Bool,
        historyRetentionSeconds: Int,
        cpuAlertThreshold: Double,
        memoryAlertThreshold: Double,
        swapAlertThreshold: Double
    ) {
        self.refreshIntervalSeconds = refreshIntervalSeconds
        self.alertsEnabled = alertsEnabled
        self.historyRetentionSeconds = historyRetentionSeconds
        self.cpuAlertThreshold = cpuAlertThreshold
        self.memoryAlertThreshold = memoryAlertThreshold
        self.swapAlertThreshold = swapAlertThreshold
    }

    static var defaults: MonitoringPreferences {
        MonitoringPreferences(
            refreshIntervalSeconds: 2,
            alertsEnabled: false,
            historyRetentionSeconds: 60 * 60,
            cpuAlertThreshold: 0.85,
            memoryAlertThreshold: 0.85,
            swapAlertThreshold: 0.75
        )
    }

    static func load(from defaults: UserDefaults = .standard) -> MonitoringPreferences {
        let fallback = MonitoringPreferences.defaults
        let interval = defaults.object(forKey: Keys.refreshIntervalSeconds) as? Int ?? fallback.refreshIntervalSeconds

        return MonitoringPreferences(
            refreshIntervalSeconds: min(max(interval, 1), 60),
            alertsEnabled: defaults.object(forKey: Keys.alertsEnabled) as? Bool ?? fallback.alertsEnabled,
            historyRetentionSeconds: defaults.object(forKey: Keys.historyRetentionSeconds) as? Int ?? fallback.historyRetentionSeconds,
            cpuAlertThreshold: defaults.object(forKey: Keys.cpuAlertThreshold) as? Double ?? fallback.cpuAlertThreshold,
            memoryAlertThreshold: defaults.object(forKey: Keys.memoryAlertThreshold) as? Double ?? fallback.memoryAlertThreshold,
            swapAlertThreshold: defaults.object(forKey: Keys.swapAlertThreshold) as? Double ?? fallback.swapAlertThreshold
        )
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(refreshIntervalSeconds, forKey: Keys.refreshIntervalSeconds)
        defaults.set(alertsEnabled, forKey: Keys.alertsEnabled)
        defaults.set(historyRetentionSeconds, forKey: Keys.historyRetentionSeconds)
        defaults.set(cpuAlertThreshold, forKey: Keys.cpuAlertThreshold)
        defaults.set(memoryAlertThreshold, forKey: Keys.memoryAlertThreshold)
        defaults.set(swapAlertThreshold, forKey: Keys.swapAlertThreshold)
    }

    private enum Keys {
        static let refreshIntervalSeconds = "monitoring.refreshIntervalSeconds"
        static let alertsEnabled = "monitoring.alertsEnabled"
        static let historyRetentionSeconds = "monitoring.historyRetentionSeconds"
        static let cpuAlertThreshold = "alerts.cpuThreshold"
        static let memoryAlertThreshold = "alerts.memoryThreshold"
        static let swapAlertThreshold = "alerts.swapThreshold"
    }
}
