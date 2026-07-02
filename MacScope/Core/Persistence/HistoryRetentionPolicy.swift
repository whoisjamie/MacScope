import Foundation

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
    private let policy: HistoryRetentionPolicy
    private let storageURL: URL?
    private var samples: [MetricSample] = []

    init(policy: HistoryRetentionPolicy, storageURL: URL? = MetricHistoryStore.defaultStorageURL()) {
        self.policy = policy
        self.storageURL = storageURL
        self.samples = storageURL.flatMap { url in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode([MetricSample].self, from: data)
        } ?? []
    }

    func append(_ newSamples: [MetricSample], now: Date = .now) -> [MetricSample] {
        samples.append(contentsOf: newSamples)
        samples = policy.retainedSamples(from: samples, now: now)
        persist()
        return samples
    }

    private func persist() {
        guard let storageURL, let data = try? JSONEncoder().encode(samples) else { return }
        try? data.write(to: storageURL, options: [.atomic])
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
