import Charts
import SwiftUI

struct DashboardSummaryView: View {
    let snapshot: SystemSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            metricRow(
                title: "CPU",
                value: snapshot.cpu.totalUsageRatio.formatted(.percent.precision(.fractionLength(0))),
                symbol: "cpu"
            )

            metricRow(
                title: "Memory",
                value: snapshot.memory.usageRatio.formatted(.percent.precision(.fractionLength(0))),
                symbol: "memorychip"
            )

            metricRow(
                title: "Swap",
                value: ByteCountFormatter.macScope.string(fromByteCount: Int64(snapshot.swap.usedBytes)),
                symbol: "arrow.triangle.2.circlepath"
            )

            metricRow(
                title: "Disk Free",
                value: ByteCountFormatter.macScope.string(fromByteCount: Int64(snapshot.disk.availableBytes)),
                symbol: "internaldrive"
            )

            metricRow(
                title: "Network",
                value: "\(ByteCountFormatter.macScope.string(fromByteCount: Int64(snapshot.network.downloadBytesPerSecond)))/s ↓",
                symbol: "network"
            )

            if let batteryPercentage = snapshot.battery.percentage {
                metricRow(
                    title: "Battery",
                    value: batteryPercentage.formatted(.percent.precision(.fractionLength(0))),
                    symbol: snapshot.battery.isCharging ? "battery.100.bolt" : "battery.75"
                )
            }

            HistorySparkline(samples: snapshot.chartHistory)
                .frame(height: 56)
        }
    }

    private func metricRow(title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: 18)

            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .monospacedDigit()
        }
        .font(.callout)
    }
}

private struct HistorySparkline: View {
    let samples: [MetricSample]

    var body: some View {
        Chart(samples) { sample in
            LineMark(
                x: .value("Time", sample.capturedAt),
                y: .value("CPU", sample.value)
            )
            .interpolationMethod(.catmullRom)
        }
        .chartYAxis(.hidden)
        .chartXAxis(.hidden)
        .foregroundStyle(.blue)
        .accessibilityLabel("Placeholder one hour history chart")
    }
}
