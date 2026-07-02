import Foundation

struct SystemSnapshot: Equatable, Sendable {
    let capturedAt: Date
    let cpu: CPUStats
    let memory: MemoryStats
    let swap: SwapStats
    let disk: DiskStats
    let network: NetworkStats
    let battery: BatteryStats
    let topCPUProcesses: [ProcessStats]
    let topMemoryProcesses: [ProcessStats]
    let historySamples: [MetricSample]

    static func placeholder(capturedAt: Date = .now) -> SystemSnapshot {
        SystemSnapshot(
            capturedAt: capturedAt,
            cpu: CPUStats(totalUsageRatio: 0.18, perCoreUsageRatios: [0.12, 0.22, 0.17, 0.21]),
            memory: MemoryStats(
                totalBytes: 16 * 1_024 * 1_024 * 1_024,
                availableBytes: 7 * 1_024 * 1_024 * 1_024,
                compressedBytes: 512 * 1_024 * 1_024,
                wiredBytes: 2 * 1_024 * 1_024 * 1_024,
                pressure: .normal
            ),
            swap: SwapStats(totalBytes: 2 * 1_024 * 1_024 * 1_024, usedBytes: 256 * 1_024 * 1_024),
            disk: DiskStats(
                totalCapacityBytes: 512 * 1_024 * 1_024 * 1_024,
                availableBytes: 210 * 1_024 * 1_024 * 1_024,
                readBytesPerSecond: 1_500_000,
                writeBytesPerSecond: 760_000
            ),
            network: NetworkStats(downloadBytesPerSecond: 1_200_000, uploadBytesPerSecond: 90_000),
            battery: BatteryStats(percentage: 0.82, isCharging: true, powerSource: .powerAdapter),
            topCPUProcesses: [
                ProcessStats(
                    pid: 101,
                    name: "Android Studio",
                    bundleIdentifier: "com.google.android.studio",
                    path: "/Applications/Android Studio.app",
                    cpuUsageRatio: 0.31,
                    residentMemoryBytes: 3_500_000_000,
                    developerTool: .androidStudio
                ),
                ProcessStats(
                    pid: 202,
                    name: "GradleDaemon",
                    bundleIdentifier: nil,
                    path: nil,
                    cpuUsageRatio: 0.18,
                    residentMemoryBytes: 900_000_000,
                    developerTool: .gradle
                )
            ],
            topMemoryProcesses: [],
            historySamples: []
        )
    }

    var chartHistory: [MetricSample] {
        historySamples.filter { $0.metric == .cpuUsage }
    }
}
