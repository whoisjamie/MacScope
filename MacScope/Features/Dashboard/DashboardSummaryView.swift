import AppKit
import Charts
import SwiftUI

struct DashboardSummaryView: View {
    let snapshot: SystemSnapshot
    var showCPU: Bool = true
    var showMemory: Bool = true
    var showDisk: Bool = true
    var showNetwork: Bool = true
    var showBattery: Bool = true

    private let metricColumns = [
        GridItem(.flexible(), alignment: .leading),
        GridItem(.flexible(), alignment: .leading)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Two columns so values are never truncated by a cramped single row.
            LazyVGrid(columns: metricColumns, alignment: .leading, spacing: 6) {
                if showCPU {
                    cell("CPU", snapshot.cpu.totalUsageRatio.formatted(.percent.precision(.fractionLength(0))), "cpu", valueColor: usageColor(snapshot.cpu.totalUsageRatio))
                }
                if showDisk { cell("Disk Free", shortByteString(snapshot.disk.availableBytes), "internaldrive") }
                if showNetwork {
                    cell("Net", "↓\(shortByteString(snapshot.network.downloadBytesPerSecond)) ↑\(shortByteString(snapshot.network.uploadBytesPerSecond))", "network")
                }
                if showBattery, let pct = snapshot.battery.percentage {
                    cell(
                        "Battery",
                        pct.formatted(.percent.precision(.fractionLength(0))),
                        snapshot.battery.isCharging ? "battery.100.bolt" : "battery.75",
                        detail: batteryDetail
                    )
                }
            }

            if showMemory {
                MemoryDetailView(memory: snapshot.memory, swap: snapshot.swap)
            }

            if showCPU, cpuHistory.count >= 2 {
                CPUHistorySparkline(samples: cpuHistory)
                    .frame(height: 36)
            }
        }
    }

    private var cpuHistory: [MetricSample] {
        snapshot.historySamples.filter { $0.metric == .cpuUsage }
    }

    private var batteryDetail: String {
        var parts: [String] = []
        if snapshot.battery.isCharging { parts.append("Charging") }
        if let cycles = snapshot.battery.cycleCount { parts.append("Cycles: \(cycles)") }
        if snapshot.battery.condition != .unknown {
            parts.append("Condition: \(snapshot.battery.condition == .normal ? "Normal" : "Service Recommended")")
        }
        if let minutes = snapshot.battery.timeToEmpty, minutes > 0 {
            parts.append("Time remaining: \(minutes / 60)h \(minutes % 60)m")
        }
        return parts.isEmpty ? "Battery" : parts.joined(separator: "\n")
    }

    private func usageColor(_ ratio: Double) -> Color {
        switch ratio {
        case 0.85...: .red
        case 0.6...: .orange
        default: .primary
        }
    }

    private func shortByteString(_ bytes: UInt64) -> String {
        let abs = Double(bytes)
        if abs >= 1_000_000_000 { return "\(String(format: "%.1f", abs / 1_000_000_000))G" }
        if abs >= 1_000_000 { return "\(String(format: "%.0f", abs / 1_000_000))M" }
        if abs >= 1_000 { return "\(String(format: "%.0f", abs / 1_000))K" }
        return "\(bytes)B"
    }

    private func cell(_ label: String, _ value: String, _ icon: String, detail: String? = nil, valueColor: Color = .primary) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .frame(width: 16)
            Text(label)
                .foregroundStyle(.secondary)
                .font(.caption)
            Text(value)
                .monospacedDigit()
                .font(.body)
                .foregroundStyle(valueColor)
                .fixedSize()
                .help(detail ?? value)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString("\(label): \(value)", forType: .string)
            NSSound(named: "Pop")?.play()
        }
    }
}

/// Full RAM breakdown: usage bar colored by kernel pressure, plus the stats
/// that explain where memory went (app/wired/compressed) and what is left.
struct MemoryDetailView: View {
    let memory: MemoryStats
    let swap: SwapStats

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: "memorychip")
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                Text("RAM")
                    .font(.subheadline.weight(.semibold))
                Text(memory.usageRatio.formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .font(.body)
                    .foregroundStyle(pressureColor)
                Spacer()
                Text("Pressure: \(memory.pressure.displayName)")
                    .font(.caption)
                    .foregroundStyle(memory.pressure == .normal ? Color.secondary : pressureColor)
            }

            usageBar

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 2) {
                GridRow {
                    statText("Used", memory.usedBytes)
                    statText("App", memory.appMemoryBytes)
                }
                GridRow {
                    statText("Wired", memory.wiredBytes)
                    statText("Compressed", memory.compressedBytes)
                }
                GridRow {
                    statText("Free", memory.freeBytes)
                    statText("Available", memory.availableBytes)
                }
                GridRow {
                    statText("Swap", swap.usedBytes)
                    statText("Swap Total", swap.totalBytes)
                }
            }
        }
    }

    private var pressureColor: Color {
        switch memory.pressure {
        case .critical: .red
        case .warning: .orange
        case .normal, .unknown: .primary
        }
    }

    private var barColor: Color {
        switch memory.pressure {
        case .critical: .red
        case .warning: .orange
        case .normal, .unknown: .green
        }
    }

    private var usageBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.primary.opacity(0.1))

                RoundedRectangle(cornerRadius: 3)
                    .fill(barColor.opacity(0.8))
                    .frame(width: max(4, geometry.size.width * memory.usageRatio))
            }
        }
        .frame(height: 6)
        .accessibilityLabel("Memory usage \(memory.usageRatio.formatted(.percent.precision(.fractionLength(0))))")
    }

    private func statText(_ label: String, _ bytes: UInt64) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)
            Text(ByteCountFormatter.macScope.string(fromByteCount: Int64(bytes)))
                .font(.callout)
                .monospacedDigit()
                .fixedSize()
        }
    }
}

private struct CPUHistorySparkline: View {
    let samples: [MetricSample]

    var body: some View {
        Chart(samples) { sample in
            LineMark(
                x: .value("Time", sample.capturedAt),
                y: .value("CPU", sample.value)
            )
            .interpolationMethod(.catmullRom)
        }
        .chartYScale(domain: 0...1)
        .chartYAxis(.hidden)
        .chartXAxis(.hidden)
        .foregroundStyle(.blue)
        .accessibilityLabel("CPU usage history")
    }
}
