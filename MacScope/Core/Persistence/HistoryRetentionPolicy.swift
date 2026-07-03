import Foundation
import OSLog

struct HistoryRetentionPolicy: Equatable, Sendable {
    let retentionInterval: TimeInterval

    func cutoffDate(now: Date = .now) -> Date {
        now.addingTimeInterval(-retentionInterval)
    }

    func retainedSamples(from samples: [MetricSample], now: Date = .now) -> [MetricSample] {
        let cutoff = cutoffDate(now: now)
        return samples.filter { $0.capturedAt >= cutoff }
    }
}

actor MetricHistoryStore {
    /// Re-encoding the full history JSON on every tick is wasteful; batching
    /// bounds the loss window to this interval if the app exits uncleanly.
    private static let persistInterval: TimeInterval = 30

    private let policy: HistoryRetentionPolicy
    private let storageURL: URL?
    private var samples: [MetricSample] = []
    private var lastPersistedAt: Date = .distantPast

    init(policy: HistoryRetentionPolicy, storageURL: URL? = MetricHistoryStore.defaultStorageURL()) {
        self.policy = policy
        self.storageURL = storageURL
        self.samples = storageURL.flatMap { url in
            guard let data = try? Data(contentsOf: url) else {
                Logger.macScope.notice("No existing metric history at \(url.path)")
                return nil
            }
            guard let decoded = try? JSONDecoder().decode([MetricSample].self, from: data) else {
                Logger.macScope.error("Failed to decode metric history at \(url.path)")
                return nil
            }
            return decoded
        } ?? []
    }

    func append(_ newSamples: [MetricSample], now: Date = .now, retentionInterval: TimeInterval? = nil) -> [MetricSample] {
        let effectivePolicy = retentionInterval.map(HistoryRetentionPolicy.init(retentionInterval:)) ?? policy
        samples.append(contentsOf: newSamples)
        samples = effectivePolicy.retainedSamples(from: samples, now: now)

        if now.timeIntervalSince(lastPersistedAt) >= Self.persistInterval {
            persist()
            lastPersistedAt = now
        }

        return samples
    }

    private func persist() {
        guard let storageURL, let data = try? JSONEncoder().encode(samples) else {
            Logger.macScope.error("Failed to encode metric history")
            return
        }
        do {
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            Logger.macScope.error("Failed to write metric history: \(error.localizedDescription)")
        }
    }

    private static func defaultStorageURL() -> URL? {
        guard let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }

        let appDirectory = directory.appendingPathComponent("MacScope", isDirectory: true)
        try? FileManager.default.createDirectory(at: appDirectory, withIntermediateDirectories: true)
        return appDirectory.appendingPathComponent("MetricSamples.json")
    }
}

extension SystemSnapshot {
    var metricSamples: [MetricSample] {
        [
            MetricSample(capturedAt: capturedAt, metric: .cpuUsage, value: cpu.totalUsageRatio),
            MetricSample(capturedAt: capturedAt, metric: .memoryUsage, value: memory.usageRatio),
            MetricSample(capturedAt: capturedAt, metric: .swapUsage, value: swap.usageRatio),
            MetricSample(capturedAt: capturedAt, metric: .diskRead, value: Double(disk.readBytesPerSecond)),
            MetricSample(capturedAt: capturedAt, metric: .diskWrite, value: Double(disk.writeBytesPerSecond)),
            MetricSample(capturedAt: capturedAt, metric: .networkDownload, value: Double(network.downloadBytesPerSecond)),
            MetricSample(capturedAt: capturedAt, metric: .networkUpload, value: Double(network.uploadBytesPerSecond))
        ]
    }
}
