import Foundation

protocol CPUStatsCollecting: Sendable {
    func collectCPUStats() async throws -> CPUStats
}

protocol MemoryStatsCollecting: Sendable {
    func collectMemoryStats() async throws -> MemoryStats
}

protocol SwapStatsCollecting: Sendable {
    func collectSwapStats() async throws -> SwapStats
}

protocol DiskStatsCollecting: Sendable {
    func collectDiskStats() async throws -> DiskStats
}

protocol NetworkStatsCollecting: Sendable {
    func collectNetworkStats() async throws -> NetworkStats
}

protocol BatteryStatsCollecting: Sendable {
    func collectBatteryStats() async throws -> BatteryStats
}

protocol ThermalStateCollecting: Sendable {
    func collectThermalState() async throws -> SystemThermalState
}

protocol SystemSnapshotCollecting: Sendable {
    func collectSnapshot() async throws -> SystemSnapshot
}

