import SwiftUI

struct MenuBarRootView: View {
    @Bindable var appState: AppState
    @State private var processFilter: ProcessFilter = .cpu

    enum ProcessFilter: String, CaseIterable {
        case cpu
        case memory
        case tools
    }

    private var isStale: Bool {
        abs(appState.snapshot.capturedAt.timeIntervalSinceNow) > Double(appState.preferences.refreshIntervalSeconds * 2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            Divider()
            DashboardSummaryView(
                snapshot: appState.snapshot,
                showCPU: appState.preferences.showCPU,
                showMemory: appState.preferences.showMemory,
                showDisk: appState.preferences.showDisk,
                showNetwork: appState.preferences.showNetwork,
                showBattery: appState.preferences.showBattery
            )
            Divider()
            processSection
            if !appState.recentAlertEvents.isEmpty {
                Divider()
                alertSection
            }
            Divider()
            bottomBar
        }
        .padding(12)
        .frame(width: 360)
        .frame(maxHeight: 560)
    }

    private var header: some View {
        HStack {
            Text("MacScope")
                .font(.headline)
            if isStale {
                Circle()
                    .fill(.orange)
                    .frame(width: 6, height: 6)
                    .help("Data may be stale")
            }
            let thermal = appState.snapshot.thermalState
            if thermal == .serious || thermal == .critical {
                Label(thermal.displayName, systemImage: thermal.symbolName)
                    .font(.caption)
                    .foregroundStyle(thermal == .critical ? .red : .orange)
                    .help("Thermal pressure: \(thermal.displayName)")
            }
            Spacer()
            Button {
                appState.toggleMonitoring()
            } label: {
                Image(systemName: appState.isMonitoring ? "pause.fill" : "play.fill")
            }
            .buttonStyle(.borderless)
            .help(appState.isMonitoring ? "Pause" : "Start")
        }
    }

    @ViewBuilder
    private var processSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("", selection: $processFilter) {
                Text("CPU").tag(ProcessFilter.cpu)
                Text("Memory").tag(ProcessFilter.memory)
                Text("Dev Tools").tag(ProcessFilter.tools)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch processFilter {
            case .cpu:
                ProcessListView(
                    processes: appState.snapshot.topCPUProcesses,
                    metric: .cpu,
                    maxCount: appState.preferences.maxVisibleProcesses
                )
            case .memory:
                ProcessListView(
                    processes: appState.snapshot.topMemoryProcesses,
                    metric: .memory,
                    maxCount: appState.preferences.maxVisibleProcesses
                )
            case .tools:
                DeveloperToolGroupListView(groups: appState.snapshot.developerToolGroups)
            }
        }
    }

    private var alertSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Recent Alerts")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            AlertHistoryView(events: appState.recentAlertEvents)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            Button("", systemImage: "arrow.clockwise") {
                if appState.isMonitoring {
                    appState.stopMonitoring()
                }
                appState.startMonitoring()
            }
            .help("Refresh")

            Spacer()

            SettingsLink {
                Label("", systemImage: "gearshape")
                    .labelStyle(.iconOnly)
            }
            .help("Settings")

            Button("", systemImage: "power") {
                NSApp.terminate(nil)
            }
            .help("Quit")
        }
        .buttonStyle(.borderless)
    }
}

#Preview {
    MenuBarRootView(
        appState: AppState(monitoringService: SystemMonitoringService(), startsMonitoring: false)
    )
}
