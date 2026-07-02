import XCTest
@testable import MacScope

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
}
