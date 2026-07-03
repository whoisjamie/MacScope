import AppKit
import SwiftUI

/// Resolves and caches Dock/Finder icons for listed processes. Lives in the UI
/// layer because NSImage is not Sendable and the cache is only for rendering.
@MainActor
final class ProcessIconCache {
    static let shared = ProcessIconCache()

    private var icons: [String: NSImage] = [:]
    private let maxEntries = 300

    func icon(for process: ProcessStats) -> NSImage? {
        let key = process.path ?? "pid:\(process.pid)"
        if let cached = icons[key] { return cached }

        var resolved: NSImage?
        if let app = NSRunningApplication(processIdentifier: process.pid), let icon = app.icon {
            resolved = icon
        } else if let path = process.path, let appBundlePath = Self.appBundlePath(from: path) {
            resolved = NSWorkspace.shared.icon(forFile: appBundlePath)
        }

        if let resolved {
            if icons.count >= maxEntries { icons.removeAll() }
            icons[key] = resolved
        }
        return resolved
    }

    private static func appBundlePath(from executablePath: String) -> String? {
        guard let range = executablePath.range(of: ".app/") else {
            return executablePath.hasSuffix(".app") ? executablePath : nil
        }
        return String(executablePath[..<range.lowerBound]) + ".app"
    }
}

struct ProcessListView: View {
    let processes: [ProcessStats]
    var metric: DisplayMetric = .cpu
    var maxCount: Int = 5
    @State private var showAll = false

    enum DisplayMetric { case cpu; case memory }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if processes.isEmpty {
                Text("Sampling…")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                    .padding(.vertical, 2)
            } else {
                let shown = showAll ? processes : Array(processes.prefix(maxCount))
                ForEach(shown) { process in
                    HStack(spacing: 6) {
                        processIcon(for: process)

                        Text(process.displayName)
                            .lineLimit(1)
                            .font(.caption)

                        Spacer()

                        Text(valueText(for: process))
                            .monospacedDigit()
                            .font(.caption)
                    }
                    .help(processDetail(for: process))
                }

                if processes.count > maxCount {
                    Button(showAll ? "Less" : "Show \(processes.count)") {
                        withAnimation { showAll.toggle() }
                    }
                    .buttonStyle(.plain)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func processIcon(for process: ProcessStats) -> some View {
        if let icon = ProcessIconCache.shared.icon(for: process) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 16, height: 16)
        } else {
            Image(systemName: process.developerTool?.symbolName ?? "app.dashed")
                .foregroundStyle(.secondary)
                .frame(width: 16)
        }
    }

    private func valueText(for process: ProcessStats) -> String {
        switch metric {
        case .cpu: process.cpuUsageRatio.formatted(.percent.precision(.fractionLength(0)))
        case .memory: ByteCountFormatter.macScope.string(fromByteCount: Int64(process.residentMemoryBytes))
        }
    }

    private func processDetail(for process: ProcessStats) -> String {
        var parts = ["PID: \(process.pid)"]
        if let p = process.path { parts.append("Path: \(p)") }
        if let b = process.bundleIdentifier { parts.append("Bundle: \(b)") }
        if let t = process.developerTool { parts.append("Type: \(t.displayName)") }
        return parts.joined(separator: "\n")
    }
}

/// Rolled-up view of developer tools: Gradle daemons, Chrome helpers, Docker
/// processes and friends aggregated into one row per tool.
struct DeveloperToolGroupListView: View {
    let groups: [DeveloperToolGroup]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if groups.isEmpty {
                Text("No developer tools detected")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                    .padding(.vertical, 2)
            } else {
                ForEach(groups) { group in
                    HStack(spacing: 6) {
                        Image(systemName: group.tool.symbolName)
                            .foregroundStyle(.secondary)
                            .frame(width: 16)

                        Text(group.tool.displayName)
                            .lineLimit(1)
                            .font(.caption)

                        Text("×\(group.processCount)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        Spacer()

                        Text(group.totalCPUUsageRatio.formatted(.percent.precision(.fractionLength(0))))
                            .monospacedDigit()
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text(ByteCountFormatter.macScope.string(fromByteCount: Int64(group.totalMemoryBytes)))
                            .monospacedDigit()
                            .font(.caption)
                    }
                    .help("\(group.tool.displayName): \(group.processCount) process(es)")
                }
            }
        }
    }
}
