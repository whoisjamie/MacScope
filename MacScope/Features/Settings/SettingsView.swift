import OSLog
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Bindable var appState: AppState
    @State private var launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
    @State private var showLaunchError = false
    @State private var launchErrorMessage = ""

    private var preferences: MonitoringPreferences {
        appState.preferences
    }

    var body: some View {
        Form {
            Section("Monitoring") {
                Stepper(
                    "Refresh every \(preferences.refreshIntervalSeconds) seconds",
                    value: intBinding(\.refreshIntervalSeconds),
                    in: 1...60
                )

                Toggle("Enable alerts", isOn: boolBinding(\.alertsEnabled))

                Toggle("Launch at Login", isOn: $launchAtLoginEnabled)
                    .onChange(of: launchAtLoginEnabled) { _, enabled in
                        do {
                            if enabled {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            Logger.macScope.error("Failed to update launch at login: \(error.localizedDescription)")
                            launchErrorMessage = error.localizedDescription
                            showLaunchError = true
                            launchAtLoginEnabled = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Section("Alert Thresholds") {
                thresholdSlider(title: "CPU", value: doubleBinding(\.cpuAlertThreshold))
                thresholdSlider(title: "Memory", value: doubleBinding(\.memoryAlertThreshold))
                thresholdSlider(title: "Swap", value: doubleBinding(\.swapAlertThreshold))
            }

            Section("Display") {
                Stepper(
                    "Show \(preferences.maxVisibleProcesses) processes",
                    value: intBinding(\.maxVisibleProcesses),
                    in: 3...20
                )
            }

            Section("Dashboard Sections") {
                Toggle("CPU", isOn: boolBinding(\.showCPU))
                Toggle("Memory", isOn: boolBinding(\.showMemory))
                Toggle("Disk", isOn: boolBinding(\.showDisk))
                Toggle("Network", isOn: boolBinding(\.showNetwork))
                Toggle("Battery", isOn: boolBinding(\.showBattery))
            }

            Section("History") {
                VStack(alignment: .leading) {
                    HStack {
                        Text("Retention")
                        Spacer()
                        Text("\(preferences.historyRetentionSeconds / 60) min")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(
                        value: Binding {
                            Double(preferences.historyRetentionSeconds)
                        } set: { newValue in
                            preferences.historyRetentionSeconds = Int(newValue)
                            appState.preferencesChanged()
                        },
                        in: 300...7200,
                        step: 60
                    )
                    Text("Samples older than \(preferences.historyRetentionSeconds / 60) minutes are trimmed automatically.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 420)
        .alert("Launch at Login", isPresented: $showLaunchError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(launchErrorMessage)
        }
    }

    private func thresholdSlider(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading) {
            HStack {
                Text(title)
                Spacer()
                Text(value.wrappedValue.formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Slider(value: value, in: 0.1...1.0, step: 0.05)
        }
    }

    private func intBinding(_ keyPath: ReferenceWritableKeyPath<MonitoringPreferences, Int>) -> Binding<Int> {
        Binding {
            preferences[keyPath: keyPath]
        } set: { newValue in
            preferences[keyPath: keyPath] = newValue
            appState.preferencesChanged()
        }
    }

    private func boolBinding(_ keyPath: ReferenceWritableKeyPath<MonitoringPreferences, Bool>) -> Binding<Bool> {
        Binding {
            preferences[keyPath: keyPath]
        } set: { newValue in
            preferences[keyPath: keyPath] = newValue
            appState.preferencesChanged()
        }
    }

    private func doubleBinding(_ keyPath: ReferenceWritableKeyPath<MonitoringPreferences, Double>) -> Binding<Double> {
        Binding {
            preferences[keyPath: keyPath]
        } set: { newValue in
            preferences[keyPath: keyPath] = newValue
            appState.preferencesChanged()
        }
    }
}
