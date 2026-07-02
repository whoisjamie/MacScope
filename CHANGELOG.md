# Changelog

## 2026-06-25

### Phase 1: Foundation
- Created the native Xcode macOS app scaffold with a SwiftUI `MenuBarExtra` entry point.
- Added the `App`, `Features`, `Core`, `Platform/macOS`, and `MacScopeTests` structure.
- Added domain models, collector protocols, a project-local build/run script, and Codex Run action config.
- Added `AGENTS.md` as the root project guide for future AI agents.

### Phase 2: Core Metrics
- Replaced placeholder-only monitoring with `SystemMonitoringService`.
- Added macOS collectors for aggregate CPU, memory, swap, disk capacity, best-effort aggregate disk I/O, aggregate network I/O, and battery status.
- CPU and network/disk throughput are sampled as deltas; first sample reports zero rates until a prior sample exists.
- Memory pressure is currently an explicit approximation from physical memory usage ratio, not a direct private pressure API.

### Phase 3: Process Monitoring
- Added `MacOSProcessDiscoverer` using public process APIs.
- Added top CPU and top memory rankings.
- Added developer-tool classification for Android Studio, Gradle, Java, Kotlin, Docker, Android Emulator, Chrome, Xcode, Node.js, Python, and local backend hints.
- Per-process CPU is a sampled best-effort whole-system share from process task CPU-time deltas.

### Phase 4: History and Charts
- Added one-hour `MetricHistoryStore` retention.
- Persisted history locally as JSON under the user Application Support directory.
- Connected the dashboard sparkline to real CPU history samples.
- SwiftData model records remain present for future migration, but active history persistence currently uses the lightweight JSON store.

### Phase 5: Alerts and Settings
- Added persisted refresh interval and alert thresholds via `UserDefaults`.
- Added configurable CPU, memory, and swap alert thresholds.
- Added alert evaluation with a five-minute per-metric cooldown.
- Added UserNotifications scheduling; notification permission is requested only after the user enables alerts.

### Phase 6: Stabilization
- Added tests for CPU tick delta math, alert evaluation, history retention, memory calculations, and developer-tool classification.
- Verified Xcode project discovery, build, test, and launch through the project-local script.
- Release packaging, Developer ID signing, notarization, sandbox validation, and performance profiling remain pending.

### Deployment Polish
- Added `DEPLOYMENT.md` with local, signed, notarized, and App Store deployment paths.
- Added `script/release_check.sh` for local Release bundle validation.
- Added `script/package_release.sh` for future Developer ID archive, notarization, stapling, and Gatekeeper validation.
- Confirmed the local machine currently has no valid code-signing identities, so public distribution cannot be completed until credentials are installed.
- Removed Release `get-task-allow` entitlement injection while preserving Debug test-host behavior.
- Added an XCTest-host app startup guard so unit tests do not leave the menu bar app resident.
