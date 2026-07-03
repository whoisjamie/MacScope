import Foundation

/// Result of a single process-enumeration pass. Rankings and tool groups are
/// produced together so each monitoring tick walks the process table only once.
struct ProcessSample: Equatable, Sendable {
    let topCPU: [ProcessStats]
    let topMemory: [ProcessStats]
    let toolGroups: [DeveloperToolGroup]

    static let empty = ProcessSample(topCPU: [], topMemory: [], toolGroups: [])
}

protocol ProcessDiscovering: Sendable {
    func sampleProcesses(limit: Int) async throws -> ProcessSample
}
