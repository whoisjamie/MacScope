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
    var maxVisibleProcesses: Int
    var showCPU: Bool
    var showMemory: Bool
    var showDisk: Bool
    var showNetwork: Bool
    var showBattery: Bool

    init(
        refreshIntervalSeconds: Int,
        alertsEnabled: Bool,
        historyRetentionSeconds: Int,
        cpuAlertThreshold: Double,
        memoryAlertThreshold: Double,
        swapAlertThreshold: Double,
        maxVisibleProcesses: Int = 5,
        showCPU: Bool = true,
        showMemory: Bool = true,
        showDisk: Bool = true,
        showNetwork: Bool = true,
        showBattery: Bool = true
    ) {
        self.refreshIntervalSeconds = refreshIntervalSeconds
        self.alertsEnabled = alertsEnabled
        self.historyRetentionSeconds = historyRetentionSeconds
        self.cpuAlertThreshold = cpuAlertThreshold
        self.memoryAlertThreshold = memoryAlertThreshold
        self.swapAlertThreshold = swapAlertThreshold
        self.maxVisibleProcesses = maxVisibleProcesses
        self.showCPU = showCPU
        self.showMemory = showMemory
        self.showDisk = showDisk
        self.showNetwork = showNetwork
        self.showBattery = showBattery
    }

    static var defaults: MonitoringPreferences {
        MonitoringPreferences(
            refreshIntervalSeconds: 2,
            alertsEnabled: false,
            historyRetentionSeconds: 60 * 60,
            cpuAlertThreshold: 0.85,
            memoryAlertThreshold: 0.85,
            swapAlertThreshold: 0.75,
            maxVisibleProcesses: 5,
            showCPU: true,
            showMemory: true,
            showDisk: true,
            showNetwork: true,
            showBattery: true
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
            swapAlertThreshold: defaults.object(forKey: Keys.swapAlertThreshold) as? Double ?? fallback.swapAlertThreshold,
            maxVisibleProcesses: defaults.object(forKey: Keys.maxVisibleProcesses) as? Int ?? fallback.maxVisibleProcesses,
            showCPU: defaults.object(forKey: Keys.showCPU) as? Bool ?? fallback.showCPU,
            showMemory: defaults.object(forKey: Keys.showMemory) as? Bool ?? fallback.showMemory,
            showDisk: defaults.object(forKey: Keys.showDisk) as? Bool ?? fallback.showDisk,
            showNetwork: defaults.object(forKey: Keys.showNetwork) as? Bool ?? fallback.showNetwork,
            showBattery: defaults.object(forKey: Keys.showBattery) as? Bool ?? fallback.showBattery
        )
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(refreshIntervalSeconds, forKey: Keys.refreshIntervalSeconds)
        defaults.set(alertsEnabled, forKey: Keys.alertsEnabled)
        defaults.set(historyRetentionSeconds, forKey: Keys.historyRetentionSeconds)
        defaults.set(cpuAlertThreshold, forKey: Keys.cpuAlertThreshold)
        defaults.set(memoryAlertThreshold, forKey: Keys.memoryAlertThreshold)
        defaults.set(swapAlertThreshold, forKey: Keys.swapAlertThreshold)
        defaults.set(maxVisibleProcesses, forKey: Keys.maxVisibleProcesses)
        defaults.set(showCPU, forKey: Keys.showCPU)
        defaults.set(showMemory, forKey: Keys.showMemory)
        defaults.set(showDisk, forKey: Keys.showDisk)
        defaults.set(showNetwork, forKey: Keys.showNetwork)
        defaults.set(showBattery, forKey: Keys.showBattery)
    }

    private enum Keys {
        static let refreshIntervalSeconds = "monitoring.refreshIntervalSeconds"
        static let alertsEnabled = "monitoring.alertsEnabled"
        static let historyRetentionSeconds = "monitoring.historyRetentionSeconds"
        static let cpuAlertThreshold = "alerts.cpuThreshold"
        static let memoryAlertThreshold = "alerts.memoryThreshold"
        static let swapAlertThreshold = "alerts.swapThreshold"
        static let maxVisibleProcesses = "processes.maxVisible"
        static let showCPU = "dashboard.showCPU"
        static let showMemory = "dashboard.showMemory"
        static let showDisk = "dashboard.showDisk"
        static let showNetwork = "dashboard.showNetwork"
        static let showBattery = "dashboard.showBattery"
    }
}
