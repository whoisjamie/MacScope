import Foundation

protocol ProcessDiscovering: Sendable {
    func topCPUProcesses(limit: Int) async throws -> [ProcessStats]
    func topMemoryProcesses(limit: Int) async throws -> [ProcessStats]
}

