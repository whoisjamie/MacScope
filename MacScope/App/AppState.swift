import Foundation
import Observation

@MainActor
@Observable
final class AppState {
    var snapshot: SystemSnapshot
    var preferences: MonitoringPreferences
    var isMonitoring = false
    var recentAlertEvents: [AlertEvent] = []

    private let monitoringService: any MonitoringService
    private let notificationScheduler: any NotificationScheduling
    private var monitoringTask: Task<Void, Never>?
    private var alertCooldowns: [MetricKind: Date] = [:]

    init(
        monitoringService: any MonitoringService,
        notificationScheduler: any NotificationScheduling = UserNotificationScheduler(),
        preferences: MonitoringPreferences = .load(),
        initialSnapshot: SystemSnapshot = .placeholder(),
        startsMonitoring: Bool = true
    ) {
        self.monitoringService = monitoringService
        self.notificationScheduler = notificationScheduler
        self.preferences = preferences
        self.snapshot = initialSnapshot

        if startsMonitoring {
            startMonitoring()
        }
    }

    func startMonitoring() {
        guard monitoringTask == nil else { return }
        isMonitoring = true

        monitoringTask = Task {
            for await nextSnapshot in monitoringService.snapshots(interval: Duration.seconds(preferences.refreshIntervalSeconds)) {
                guard !Task.isCancelled else { break }
                snapshot = nextSnapshot
                evaluateAlerts(for: nextSnapshot)
            }
        }
    }

    func stopMonitoring() {
        monitoringTask?.cancel()
        monitoringTask = nil
        isMonitoring = false
    }

    func toggleMonitoring() {
        isMonitoring ? stopMonitoring() : startMonitoring()
    }

    func preferencesChanged() {
        preferences.save()

        if preferences.alertsEnabled {
            Task {
                _ = try? await notificationScheduler.requestAuthorization()
            }
        }

        if isMonitoring {
            stopMonitoring()
            startMonitoring()
        }
    }

    private func evaluateAlerts(for snapshot: SystemSnapshot) {
        guard preferences.alertsEnabled else { return }

        let evaluator = AlertEvaluator(rules: [
            AlertRule(metric: .cpuUsage, threshold: preferences.cpuAlertThreshold, comparison: .greaterThanOrEqual),
            AlertRule(metric: .memoryUsage, threshold: preferences.memoryAlertThreshold, comparison: .greaterThanOrEqual),
            AlertRule(metric: .swapUsage, threshold: preferences.swapAlertThreshold, comparison: .greaterThanOrEqual)
        ])

        let events = evaluator.events(for: snapshot.metricSamples, at: snapshot.capturedAt)
        let deliverableEvents = events.filter { event in
            guard let previous = alertCooldowns[event.metric] else { return true }
            return event.triggeredAt.timeIntervalSince(previous) >= 300
        }

        guard !deliverableEvents.isEmpty else { return }

        for event in deliverableEvents {
            alertCooldowns[event.metric] = event.triggeredAt

            Task {
                try? await notificationScheduler.scheduleAlertNotification(for: event)
            }
        }

        recentAlertEvents = Array((deliverableEvents + recentAlertEvents).prefix(20))
    }
}
