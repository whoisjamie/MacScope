import XCTest
@testable import MacScope

private final class MockMonitoringService: MonitoringService, @unchecked Sendable {
    private let snapshotsToYield: [SystemSnapshot]
    private let yieldDelay: Duration

    init(snapshots: [SystemSnapshot] = [.placeholder()], yieldDelay: Duration = .milliseconds(10)) {
        self.snapshotsToYield = snapshots
        self.yieldDelay = yieldDelay
    }

    func snapshots(interval: Duration, historyRetention: TimeInterval) -> AsyncStream<SystemSnapshot> {
        AsyncStream(SystemSnapshot.self, bufferingPolicy: .unbounded) { continuation in
            Task {
                for snapshot in snapshotsToYield {
                    try? await Task.sleep(for: yieldDelay)
                    continuation.yield(snapshot)
                }
                try? await Task.sleep(for: .milliseconds(50))
                continuation.finish()
            }
        }
    }
}

private final class MockNotificationScheduler: NotificationScheduling, @unchecked Sendable {
    var authorized = false
    var scheduledEvents: [AlertEvent] = []

    func requestAuthorization() async throws -> Bool { authorized }
    func scheduleAlertNotification(for event: AlertEvent) async throws {
        scheduledEvents.append(event)
    }
}

final class MetricModelTests: XCTestCase {
    func testCPUAndBatteryRatiosAreClamped() {
        let cpu = CPUStats(totalUsageRatio: 1.4, perCoreUsageRatios: [-0.2, 0.5, 2.0])
        XCTAssertEqual(cpu.totalUsageRatio, 1.0)
        XCTAssertEqual(cpu.perCoreUsageRatios, [0.0, 0.5, 1.0])

        let battery = BatteryStats(percentage: 1.8, isCharging: false, powerSource: .battery)
        XCTAssertEqual(battery.percentage, 1.0)
    }

    func testCPUTickDeltaCalculation() {
        let previous = CPUTickSample(perCoreTicks: [
            CPUTicks(user: 100, system: 100, nice: 0, idle: 800),
            CPUTicks(user: 50, system: 50, nice: 0, idle: 900)
        ])
        let current = CPUTickSample(perCoreTicks: [
            CPUTicks(user: 150, system: 150, nice: 0, idle: 900),
            CPUTicks(user: 70, system: 80, nice: 0, idle: 950)
        ])

        let stats = CPUStatsCalculator.calculate(current: current, previous: previous)

        XCTAssertEqual(stats.perCoreUsageRatios[0], 0.5, accuracy: 0.001)
        XCTAssertEqual(stats.perCoreUsageRatios[1], 0.5, accuracy: 0.001)
        XCTAssertEqual(stats.totalUsageRatio, 0.5, accuracy: 0.001)
    }

    func testMemoryUsageUsesTotalMinusAvailable() {
        let memory = MemoryStats(
            totalBytes: 1_000,
            availableBytes: 250,
            compressedBytes: 100,
            wiredBytes: 200,
            pressure: .normal
        )

        XCTAssertEqual(memory.usedBytes, 750)
        XCTAssertEqual(memory.usageRatio, 0.75)
    }

    func testAlertRuleEvaluation() {
        let rule = AlertRule(metric: .cpuUsage, threshold: 0.8, comparison: .greaterThanOrEqual)
        XCTAssertTrue(rule.isTriggered(by: MetricSample(capturedAt: .now, metric: .cpuUsage, value: 0.9)))
        XCTAssertFalse(rule.isTriggered(by: MetricSample(capturedAt: .now, metric: .memoryUsage, value: 0.9)))
        XCTAssertFalse(rule.isTriggered(by: MetricSample(capturedAt: .now, metric: .cpuUsage, value: 0.7)))
    }

    func testAlertEvaluatorProducesEventsForTriggeredSamples() {
        let rule = AlertRule(metric: .memoryUsage, threshold: 0.8, comparison: .greaterThanOrEqual)
        let evaluator = AlertEvaluator(rules: [rule])
        let sample = MetricSample(capturedAt: .now, metric: .memoryUsage, value: 0.9)

        let events = evaluator.events(for: [sample])

        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.metric, .memoryUsage)
        XCTAssertEqual(events.first?.observedValue, 0.9)
    }

    func testHistoryRetentionPolicy() {
        let now = Date(timeIntervalSince1970: 10_000)
        let policy = HistoryRetentionPolicy(retentionInterval: 60)
        let old = MetricSample(capturedAt: now.addingTimeInterval(-61), metric: .cpuUsage, value: 0.1)
        let recent = MetricSample(capturedAt: now.addingTimeInterval(-60), metric: .cpuUsage, value: 0.2)

        XCTAssertEqual(policy.retainedSamples(from: [old, recent], now: now), [recent])
    }

    func testKernelPressureLevelMapping() {
        XCTAssertEqual(MemoryStatsCalculator.pressure(fromSysctlLevel: 1), .normal)
        XCTAssertEqual(MemoryStatsCalculator.pressure(fromSysctlLevel: 2), .warning)
        XCTAssertEqual(MemoryStatsCalculator.pressure(fromSysctlLevel: 4), .critical)
        XCTAssertEqual(MemoryStatsCalculator.pressure(fromSysctlLevel: 0), .unknown)
        XCTAssertEqual(MemoryStatsCalculator.pressure(fromSysctlLevel: 3), .unknown)
    }

    func testAppMemoryExcludesWiredAndCompressed() {
        let memory = MemoryStats(
            totalBytes: 16_000,
            availableBytes: 6_000,
            compressedBytes: 2_000,
            wiredBytes: 3_000,
            pressure: .normal
        )

        XCTAssertEqual(memory.usedBytes, 10_000)
        XCTAssertEqual(memory.appMemoryBytes, 5_000)
    }

    func testDeveloperToolGroupAggregation() {
        let processes = [
            ProcessStats(pid: 1, name: "chrome-helper", bundleIdentifier: "com.google.Chrome.helper", path: nil, cpuUsageRatio: 0.10, residentMemoryBytes: 500, developerTool: .chrome),
            ProcessStats(pid: 2, name: "chrome-gpu", bundleIdentifier: "com.google.Chrome.helper", path: nil, cpuUsageRatio: 0.05, residentMemoryBytes: 300, developerTool: .chrome),
            ProcessStats(pid: 3, name: "GradleDaemon", bundleIdentifier: nil, path: nil, cpuUsageRatio: 0.20, residentMemoryBytes: 900, developerTool: .gradle),
            ProcessStats(pid: 4, name: "randomapp", bundleIdentifier: nil, path: nil, cpuUsageRatio: 0.50, residentMemoryBytes: 9_999, developerTool: nil)
        ]

        let groups = DeveloperToolGroup.aggregate(from: processes)

        XCTAssertEqual(groups.count, 2, "Unclassified processes should not form a group")
        XCTAssertEqual(groups.first?.tool, .gradle, "Groups should be sorted by total memory")
        XCTAssertEqual(groups.first?.processCount, 1)

        let chrome = groups.first { $0.tool == .chrome }
        XCTAssertEqual(chrome?.processCount, 2)
        XCTAssertEqual(chrome?.totalMemoryBytes, 800)
        XCTAssertEqual(chrome?.totalCPUUsageRatio ?? 0, 0.15, accuracy: 0.0001)
    }

    func testMetricHistoryStoreHonorsRetentionOverride() async {
        let store = MetricHistoryStore(
            policy: HistoryRetentionPolicy(retentionInterval: 60 * 60),
            storageURL: nil
        )
        let now = Date()
        let old = MetricSample(capturedAt: now.addingTimeInterval(-900), metric: .cpuUsage, value: 0.5)
        let recent = MetricSample(capturedAt: now.addingTimeInterval(-60), metric: .cpuUsage, value: 0.6)

        _ = await store.append([old], now: now)
        let retained = await store.append([recent], now: now, retentionInterval: 600)

        XCTAssertEqual(retained, [recent], "Override retention should trim samples older than 10 minutes")
    }

    func testAlertHistoryStoreReturnsNewestFirst() async {
        let store = AlertHistoryStore(storageURL: nil)
        let ruleID = UUID()
        let older = AlertEvent(ruleID: ruleID, triggeredAt: Date(timeIntervalSince1970: 1_000), metric: .cpuUsage, observedValue: 0.9)
        let newer = AlertEvent(ruleID: ruleID, triggeredAt: Date(timeIntervalSince1970: 2_000), metric: .memoryUsage, observedValue: 0.95)

        _ = await store.append([older])
        let afterAppend = await store.append([newer])

        XCTAssertEqual(afterAppend, [newer, older], "append should return events newest-first")

        let recent = await store.recent()
        XCTAssertEqual(recent, [newer, older], "recent should return events newest-first")
    }

    // MARK: - AppState tests

    func testAppStateStartsMonitoring() async {
        let state = await AppState(
            monitoringService: MockMonitoringService(),
            notificationScheduler: MockNotificationScheduler(),
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: true
        )
        let isMonitoring = await state.isMonitoring
        XCTAssertTrue(isMonitoring)
    }

    func testAppStateStopsMonitoring() async {
        let state = await AppState(
            monitoringService: MockMonitoringService(),
            notificationScheduler: MockNotificationScheduler(),
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: false
        )
        var isMonitoring = await state.isMonitoring
        XCTAssertFalse(isMonitoring)

        await state.startMonitoring()
        isMonitoring = await state.isMonitoring
        XCTAssertTrue(isMonitoring)

        await state.stopMonitoring()
        isMonitoring = await state.isMonitoring
        XCTAssertFalse(isMonitoring)
    }

    func testAppStateTogglesMonitoring() async {
        let state = await AppState(
            monitoringService: MockMonitoringService(),
            notificationScheduler: MockNotificationScheduler(),
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: false
        )

        await state.toggleMonitoring()
        var isMonitoring = await state.isMonitoring
        XCTAssertTrue(isMonitoring)

        await state.toggleMonitoring()
        isMonitoring = await state.isMonitoring
        XCTAssertFalse(isMonitoring)
    }

    func testAppStateUpdatesSnapshotFromMonitoring() async {
        let expected = SystemSnapshot.placeholder()
        let state = await AppState(
            monitoringService: MockMonitoringService(snapshots: [expected]),
            notificationScheduler: MockNotificationScheduler(),
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: true
        )

        try? await Task.sleep(for: .milliseconds(100))
        let snapshot = await state.snapshot
        XCTAssertEqual(snapshot.capturedAt, expected.capturedAt)
    }

    func testAppStateEvaluatesAlertsWhenEnabled() async {
        let mockNotification = MockNotificationScheduler()
        let prefs: MonitoringPreferences = await MainActor.run {
            MonitoringPreferences(
                refreshIntervalSeconds: 1,
                alertsEnabled: true,
                historyRetentionSeconds: 3600,
                cpuAlertThreshold: 0.1,
                memoryAlertThreshold: 0.9,
                swapAlertThreshold: 0.9
            )
        }
        let snapshot = SystemSnapshot.placeholder()
        let state = await AppState(
            monitoringService: MockMonitoringService(snapshots: [snapshot]),
            notificationScheduler: mockNotification,
            preferences: prefs,
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: true
        )

        let deadline = Date(timeIntervalSinceNow: 2)
        var events: [AlertEvent] = []
        while Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
            let current = await state.recentAlertEvents
            if !current.isEmpty { events = current; break }
        }

        XCTAssertGreaterThan(events.count, 0, "Should have CPU alert events from high placeholder CPU")
    }

    func testAppStateDoesNotEvaluateAlertsWhenDisabled() async {
        let mockNotification = MockNotificationScheduler()
        let prefs: MonitoringPreferences = await MainActor.run {
            MonitoringPreferences(
                refreshIntervalSeconds: 1,
                alertsEnabled: false,
                historyRetentionSeconds: 3600,
                cpuAlertThreshold: 0.1,
                memoryAlertThreshold: 0.9,
                swapAlertThreshold: 0.9
            )
        }
        let snapshot = SystemSnapshot.placeholder()
        let state = await AppState(
            monitoringService: MockMonitoringService(snapshots: [snapshot]),
            notificationScheduler: mockNotification,
            preferences: prefs,
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: true
        )

        try? await Task.sleep(for: .milliseconds(300))

        let events = await state.recentAlertEvents
        XCTAssertTrue(events.isEmpty, "Should have no alert events when alerts are disabled")
    }

    func testAppStateRestartsMonitoringOnPreferencesChange() async {
        let state = await AppState(
            monitoringService: MockMonitoringService(),
            notificationScheduler: MockNotificationScheduler(),
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: true
        )

        var isMonitoring = await state.isMonitoring
        XCTAssertTrue(isMonitoring)

        await MainActor.run {
            state.preferences.refreshIntervalSeconds = 5
        }
        await state.preferencesChanged()

        try? await Task.sleep(for: .milliseconds(50))
        isMonitoring = await state.isMonitoring
        XCTAssertTrue(isMonitoring, "Should still be monitoring after preferences change")
    }

    func testAppStateAlertCooldown() async {
        let mockNotification = MockNotificationScheduler()
        let prefs: MonitoringPreferences = await MainActor.run {
            MonitoringPreferences(
                refreshIntervalSeconds: 1,
                alertsEnabled: true,
                historyRetentionSeconds: 3600,
                cpuAlertThreshold: 0.1,
                memoryAlertThreshold: 0.9,
                swapAlertThreshold: 0.9
            )
        }
        let snapshot = SystemSnapshot.placeholder()
        let state = await AppState(
            monitoringService: MockMonitoringService(snapshots: [snapshot, snapshot]),
            notificationScheduler: mockNotification,
            preferences: prefs,
            alertHistoryStore: AlertHistoryStore(storageURL: nil),
            startsMonitoring: true
        )

        try? await Task.sleep(for: .milliseconds(200))

        await MainActor.run {
            XCTAssertGreaterThan(mockNotification.scheduledEvents.count, 0)
        }
    }
}
