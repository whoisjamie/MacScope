import Foundation
import OSLog

extension Logger {
    static let macScope = Logger(subsystem: "dev.macscope.MacScope", category: "Metrics")
}

protocol MonitoringService: Sendable {
    func snapshots(interval: Duration, historyRetention: TimeInterval) -> AsyncStream<SystemSnapshot>
}

final class SystemMonitoringService: MonitoringService, @unchecked Sendable {
    private let collector: any SystemSnapshotCollecting
    private let historyStore: MetricHistoryStore

    init(
        collector: any SystemSnapshotCollecting = MacOSSystemSnapshotCollector(),
        historyStore: MetricHistoryStore = MetricHistoryStore(policy: HistoryRetentionPolicy(retentionInterval: 60 * 60))
    ) {
        self.collector = collector
        self.historyStore = historyStore
    }

    func snapshots(interval: Duration, historyRetention: TimeInterval) -> AsyncStream<SystemSnapshot> {
        AsyncStream(SystemSnapshot.self, bufferingPolicy: .unbounded) { continuation in
            let task = Task {
                while !Task.isCancelled {
                    do {
                        var snapshot = try await collector.collectSnapshot()
                        let samples = await historyStore.append(snapshot.metricSamples, now: snapshot.capturedAt, retentionInterval: historyRetention)
                        snapshot = snapshot.withHistory(samples)
                        continuation.yield(snapshot)
                    } catch {
                        Logger.macScope.error("Snapshot collection failed: \(error.localizedDescription)")
                        continuation.yield(.placeholder())
                    }

                    do {
                        try await Task.sleep(for: interval)
                    } catch {
                        break
                    }
                }

                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}

extension SystemSnapshot {
    func withHistory(_ samples: [MetricSample]) -> SystemSnapshot {
        SystemSnapshot(
            capturedAt: capturedAt,
            cpu: cpu,
            memory: memory,
            swap: swap,
            disk: disk,
            network: network,
            battery: battery,
            thermalState: thermalState,
            processSample: processSample,
            historySamples: samples
        )
    }
}
