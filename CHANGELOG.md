# Changelog

## 2026-07-03

### UI Visibility Fixes
- Top metrics now lay out in a two-column grid with `fixedSize` values, fixing truncation ("CPU 1…", "Disk 59…") seen in the single cramped row.
- Memory section is now explicitly titled "RAM" with a semibold header.
- Larger, higher-contrast text throughout the dashboard: metric values use body size, RAM stat values use callout, labels upgraded from caption2 to caption.
- Menu panel widened from 340 to 360 points with slightly more padding.

## 2026-07-02 (evening)

### Memory, Process, and UX Improvements
- Memory pressure now reads the kernel's own signal (`kern.memorystatus_vm_pressure_level` sysctl: 1/2/4 → normal/warning/critical) instead of approximating from usage ratio; the ratio heuristic remains as a fallback.
- Added a full RAM panel to the menu: pressure-colored usage bar plus Used, App, Wired, Compressed, Free, Available, Swap Used, and Swap Total.
- `MemoryStats` gained `freeBytes` and a derived `appMemoryBytes` (used − wired − compressed).
- Process sampling now walks the process table once per tick (previously twice) and produces top-CPU, top-memory, and developer-tool group rollups together (`ProcessSample`, `DeveloperToolGroup`).
- New "Dev Tools" segment in the menu groups processes by tool: e.g. Chrome ×14 with combined CPU and memory.
- Friendlier process names: user-facing app name first, then full executable filename from the path (the kernel `proc_name` truncates to 16 characters), then the kernel name as last resort.
- Process rows now show real app icons (cached `NSRunningApplication`/`NSWorkspace` lookups) with SF Symbol fallback.
- `NSWorkspace.runningApplications` is snapshotted once per sampling pass instead of scanned per PID.
- Metric history JSON is persisted at most every 30 seconds instead of on every tick (bounded data-loss window, much less re-encoding).
- CPU and memory percentages in the menu are severity-colored (orange ≥ 60/70%, red ≥ 85%).
- New tests: kernel pressure level mapping, app-memory derivation, and developer-tool aggregation (21 tests total).

## 2026-07-02

### Debugging and Functionality Fixes
- Wired the Settings history-retention slider to the metric history store; previously the preference was saved but the store always used a hardcoded one-hour policy.
- Fixed `AlertHistoryStore` returning oldest-first events, which would surface stale alerts in the menu once more than 20 events accumulated; `append` and `recent` now both return newest-first.
- Implemented `AlertHistoryView` and added a "Recent Alerts" section to the menu panel; alert events were previously persisted but never displayed. Removed the gutted `AlertsPlaceholderView`.
- Restored the one-hour CPU history sparkline in the dashboard (MVP requirement); history samples were being collected and persisted but no longer rendered.
- Registered `Resources/Assets.xcassets` in the Xcode target and set `ASSETCATALOG_COMPILER_APPICON_NAME`, so the generated app icon is actually bundled (verified `AppIcon.icns` and `CFBundleIconName` in the built app).
- Added a thermal-pressure badge to the menu header for serious/critical states; thermal state was collected but never shown.
- Battery cell tooltip now surfaces collected cycle count, condition, and time-remaining details.
- Refresh button in the menu now also resumes monitoring when paused instead of doing nothing.
- Simplified thermal state collection (direct `ProcessInfo` read instead of a wrapped `Task`).
- Replaced `rg` with `grep` in `script/release_check.sh` so it runs without ripgrep installed, and fixed the byte-size `stat` format.
- Added unit tests for retention override and alert-history ordering (18 tests, all passing).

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
