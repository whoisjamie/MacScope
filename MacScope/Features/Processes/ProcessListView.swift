import SwiftUI

struct ProcessListView: View {
    enum DisplayMetric {
        case cpu
        case memory
    }

    var title = "Top CPU"
    let processes: [ProcessStats]
    var metric: DisplayMetric = .cpu

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))

            if processes.isEmpty {
                Text("No process samples yet")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            } else {
                ForEach(processes.prefix(5)) { process in
                    HStack(spacing: 8) {
                        Image(systemName: process.developerTool?.symbolName ?? "app.dashed")
                            .foregroundStyle(.secondary)
                            .frame(width: 18)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(process.displayName)
                                .lineLimit(1)
                            Text(process.developerTool?.displayName ?? "Process")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Text(valueText(for: process))
                            .monospacedDigit()
                    }
                    .font(.callout)
                }
            }
        }
    }

    private func valueText(for process: ProcessStats) -> String {
        switch metric {
        case .cpu:
            process.cpuUsageRatio.formatted(.percent.precision(.fractionLength(0)))
        case .memory:
            ByteCountFormatter.macScope.string(fromByteCount: Int64(process.residentMemoryBytes))
        }
    }
}
