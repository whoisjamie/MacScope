import AppKit
import SwiftUI

struct MenuBarRootView: View {
    @Bindable var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacScope")
                        .font(.headline)
                    Text(appState.snapshot.capturedAt, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    appState.toggleMonitoring()
                } label: {
                    Image(systemName: appState.isMonitoring ? "pause.fill" : "play.fill")
                }
                .buttonStyle(.borderless)
                .help(appState.isMonitoring ? "Pause monitoring" : "Start monitoring")
            }

            DashboardSummaryView(snapshot: appState.snapshot)

            Divider()

            ProcessListView(processes: appState.snapshot.topCPUProcesses)
            ProcessListView(title: "Top Memory", processes: appState.snapshot.topMemoryProcesses, metric: .memory)

            if let latestAlert = appState.recentAlertEvents.first {
                Divider()

                Label(
                    "\(latestAlert.metric.rawValue): \(latestAlert.observedValue.formatted(.number.precision(.fractionLength(2))))",
                    systemImage: "bell.badge"
                )
                .font(.caption)
                .foregroundStyle(.orange)
            }

            Divider()

            HStack {
                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }

                Spacer()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Label("Quit", systemImage: "power")
                }
            }
        }
        .padding(16)
        .frame(width: 380)
    }
}

#Preview {
    MenuBarRootView(
        appState: AppState(monitoringService: SystemMonitoringService(), startsMonitoring: false)
    )
}
