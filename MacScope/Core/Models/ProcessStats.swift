import Foundation

struct ProcessStats: Identifiable, Equatable, Sendable {
    let pid: Int32
    let name: String
    let bundleIdentifier: String?
    let path: String?
    let cpuUsageRatio: Double
    let residentMemoryBytes: UInt64
    let developerTool: DeveloperTool?
    let isTerminatedSample: Bool

    var id: Int32 { pid }

    var displayName: String {
        name.isEmpty ? "PID \(pid)" : name
    }

    init(
        pid: Int32,
        name: String,
        bundleIdentifier: String?,
        path: String?,
        cpuUsageRatio: Double,
        residentMemoryBytes: UInt64,
        developerTool: DeveloperTool?,
        isTerminatedSample: Bool = false
    ) {
        self.pid = pid
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.path = path
        self.cpuUsageRatio = cpuUsageRatio
        self.residentMemoryBytes = residentMemoryBytes
        self.developerTool = developerTool
        self.isTerminatedSample = isTerminatedSample
    }
}
