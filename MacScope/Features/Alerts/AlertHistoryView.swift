import SwiftUI

struct AlertHistoryView: View {
    let events: [AlertEvent]
    var maxCount: Int = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(events.prefix(maxCount)) { event in
                HStack(spacing: 6) {
                    Image(systemName: "bell.badge")
                        .foregroundStyle(.orange)
                        .frame(width: 14)

                    Text(event.metric.displayName)
                        .font(.caption)
                        .lineLimit(1)

                    Spacer()

                    Text(formattedValue(for: event))
                        .monospacedDigit()
                        .font(.caption)

                    Text(event.triggeredAt, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
    }

    private func formattedValue(for event: AlertEvent) -> String {
        switch event.metric {
        case .cpuUsage, .memoryUsage, .swapUsage:
            event.observedValue.formatted(.percent.precision(.fractionLength(0)))
        case .diskRead, .diskWrite, .networkDownload, .networkUpload:
            "\(ByteCountFormatter.macScope.string(fromByteCount: Int64(event.observedValue)))/s"
        }
    }
}
