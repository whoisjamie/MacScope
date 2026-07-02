import AppKit
import SwiftData
import SwiftUI

@main
struct MacScopeApp: App {
    @State private var appState: AppState

    init() {
        let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let state = AppState(
            monitoringService: SystemMonitoringService(),
            startsMonitoring: false
        )
        _appState = State(initialValue: state)

        Task { @MainActor in
            if isRunningUnitTests {
                try? await Task.sleep(for: .seconds(5))
                NSApp.terminate(nil)
                return
            }

            state.startMonitoring()
        }
    }

    var body: some Scene {
        MenuBarExtra("MacScope", systemImage: "gauge.with.dots.needle.67percent") {
            MenuBarRootView(appState: appState)
                .modelContainer(for: [
                    MetricSampleRecord.self,
                    AlertEventRecord.self
                ])
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(appState: appState)
        }
    }
}
