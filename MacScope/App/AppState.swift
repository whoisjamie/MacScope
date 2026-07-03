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
    private let alertHistoryStore: AlertHistoryStore
    private var monitoringTask: Task<Void, Never>?
    private var alertCooldowns: [MetricKind: Date] = [:]

    init(
        monitoringService: any MonitoringService,
        notificationScheduler: any NotificationScheduling = UserNotificationScheduler(),
        preferences: MonitoringPreferences = .load(),
        initialSnapshot: SystemSnapshot = .placeholder(),
        alertHistoryStore: AlertHistoryStore = AlertHistoryStore(),
        startsMonitoring: Bool = true
    ) {
        self.monitoringService = monitoringService
        self.notificationScheduler = notificationScheduler
        self.preferences = preferences
        self.snapshot = initialSnapshot
        self.alertHistoryStore = alertHistoryStore

        Task { @MainActor in
            self.recentAlertEvents = await self.alertHistoryStore.recent()
        }

        if startsMonitoring {
            startMonitoring()
        }
    }

    func startMonitoring() {
        guard monitoringTask == nil else { return }
        isMonitoring = true

        monitoringTask = Task {
            let stream = monitoringService.snapshots(
                interval: Duration.seconds(preferences.refreshIntervalSeconds),
                historyRetention: TimeInterval(preferences.historyRetentionSeconds)
            )
            for await nextSnapshot in stream {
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

        Task {
            let allEvents = await alertHistoryStore.append(deliverableEvents)
            await MainActor.run {
                recentAlertEvents = Array(allEvents.prefix(20))
            }
        }
    }
}

actor AlertHistoryStore {
    private let storageURL: URL?
    private var events: [AlertEvent] = []

    init(storageURL: URL? = AlertHistoryStore.defaultStorageURL()) {
        self.storageURL = storageURL
        self.events = storageURL.flatMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode([AlertEvent].self, from: data)
        } ?? []
    }

    func append(_ newEvents: [AlertEvent]) -> [AlertEvent] {
        events.append(contentsOf: newEvents)
        events = Array(events.suffix(100))
        persist()
        return newestFirst()
    }

    func recent() -> [AlertEvent] {
        Array(newestFirst().prefix(20))
    }

    private func newestFirst() -> [AlertEvent] {
        events.sorted(by: { $0.triggeredAt > $1.triggeredAt })
    }

    private func persist() {
        guard let storageURL, let data = try? JSONEncoder().encode(events) else { return }
        try? data.write(to: storageURL, options: [.atomic])
    }

    private static func defaultStorageURL() -> URL? {
        guard let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let appDirectory = directory.appendingPathComponent("MacScope", isDirectory: true)
        try? FileManager.default.createDirectory(at: appDirectory, withIntermediateDirectories: true)
        return appDirectory.appendingPathComponent("AlertEvents.json")
    }
}
