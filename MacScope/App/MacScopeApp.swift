import AppKit
import SwiftUI

@main
struct MacScopeApp: App {
    @State private var appState: AppState

    init() {
        let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.environment["XCTestSessionIdentifier"] != nil
            || ProcessInfo.processInfo.arguments.contains("-XCTest")
        let state = AppState(
            monitoringService: SystemMonitoringService(),
            startsMonitoring: false
        )
        _appState = State(initialValue: state)

        if !isRunningUnitTests {
            Task { @MainActor in
                state.startMonitoring()
            }
        }
    }

    var iconName: String {
        let cpu = appState.snapshot.cpu.totalUsageRatio
        let mem = appState.snapshot.memory.usageRatio
        let thermal = appState.snapshot.thermalState
        if thermal == .critical || thermal == .serious || cpu > 0.85 || mem > 0.85 {
            return "gauge.with.dots.needle.67percent"
        }
        if cpu > 0.5 || mem > 0.6 {
            return "gauge.with.dots.needle.50percent"
        }
        return "gauge.with.dots.needle.33percent"
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarRootView(appState: appState)
        } label: {
            Label(
                "\(Int(appState.snapshot.cpu.totalUsageRatio * 100))% \(Int(appState.snapshot.memory.usageRatio * 100))%",
                systemImage: iconName
            )
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(appState: appState)
        }
    }
}
