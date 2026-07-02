import SwiftUI

struct SettingsView: View {
    @Bindable var appState: AppState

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
            }

            Section("Alert Thresholds") {
                thresholdSlider(title: "CPU", value: doubleBinding(\.cpuAlertThreshold))
                thresholdSlider(title: "Memory", value: doubleBinding(\.memoryAlertThreshold))
                thresholdSlider(title: "Swap", value: doubleBinding(\.swapAlertThreshold))
            }

            Section("History") {
                Text("High-frequency samples are retained for \(preferences.historyRetentionSeconds / 60) minutes by default.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 420)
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
