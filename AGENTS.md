# MacScope Agent Guide

## 1. Project Identity
MacScope is a lightweight native macOS menu bar application for developers. It monitors system pressure and highlights applications, developer tools, build processes, containers, emulators, and background services that are consuming resources.

Target users are macOS developers who run tools such as Xcode, Android Studio, Gradle, Docker, Chrome, Node.js, Python, and local backend servers. The main product goal is to answer why a Mac feels slow and which process, tool, or project is responsible. The differentiator is a privacy-focused native app that is significantly lighter than the tools it monitors.

## 2. Current Status
Current phase: Phase 1 foundation.

Implemented:
- Native macOS Xcode project scaffold.
- SwiftUI `MenuBarExtra` shell with live monitoring panel.
- App-wide `AppState`, cancellable monitoring service, domain models, collector protocols, SwiftData record placeholders, and unit tests.
- Public-API macOS collectors for aggregate CPU, memory, swap, disk capacity, best-effort aggregate disk I/O, aggregate network I/O, and battery.
- Top CPU and top memory process ranking with developer-tool classification.
- One-hour metric history with local JSON persistence in Application Support.
- Configurable refresh interval and alert thresholds persisted via `UserDefaults`.
- Local alert evaluation and UserNotifications scheduling.
- Project-local build/run script and Codex Run action.

Partially implemented:
- SwiftData models exist, but active history persistence currently uses lightweight local JSON.
- Disk I/O is aggregate and best-effort through public IOKit registry counters.
- Memory pressure is approximated from memory usage ratio and should be refined if a better public signal is adopted.
- Process CPU ranking needs at least two samples before non-zero CPU usage appears.

Known broken or missing:
- No release signing, notarization, or packaging workflow has been completed.
- App Sandbox and Mac App Store compatibility have not been validated.
- No performance profiling baseline has been captured yet.

Immediate next milestone: validate collector accuracy against Activity Monitor, add performance profiling, and prepare a signed/notarized debug distribution path.

## 3. MVP Scope
MVP includes:
- macOS menu bar app.
- Current CPU usage and per-core CPU usage where practical.
- Total, used, available, compressed, and wired memory.
- Memory pressure.
- Swap usage.
- Disk capacity, available space, and aggregate disk read/write activity.
- Aggregate network upload and download speed.
- Battery percentage and charging status.
- Top CPU-consuming and memory-consuming processes.
- Detection and grouping for Android Studio, Gradle daemons, Java, Kotlin, Docker, Android Emulator, Chrome, Xcode, Node.js, Python, and local backend servers.
- Configurable refresh interval.
- Configurable resource alerts.
- Historical charts for at least the previous hour.
- Local-only storage.
- Light and dark mode support.

Out of scope for MVP:
- GPU monitoring.
- Temperature and fan monitoring.
- Privileged helper tools.
- Process termination actions.
- Per-process disk and network activity.
- Open-port and active-connection monitoring.
- Long-term reports, CSV/JSON export, iCloud sync, diagnostic reports, and project-level resource attribution.

## 4. Ultimate Vision
MacScope should grow into a developer-oriented diagnostic assistant for local resource pressure, build-tool behavior, idle services, containers, emulators, memory spikes, and leak patterns. Future features must not distract from the MVP foundation: each metric must have a defined source, calculation, permission model, and test strategy before it is presented as real.

## 5. Technology Stack
- Language: Swift.
- UI: SwiftUI with AppKit only where SwiftUI is insufficient.
- Menu bar: SwiftUI `MenuBarExtra`.
- macOS frameworks: Foundation, AppKit, SwiftUI, Charts, SwiftData, UserNotifications, Mach APIs, IOKit where public APIs support battery and device counters, Darwin/libproc for process discovery.
- Persistence: SwiftData for local history, alert events, and later preferences if appropriate.
- Charts: Swift Charts.
- Notifications: UserNotifications.
- Testing: XCTest initially; Swift Testing may be added when it improves coverage.
- Build tools: Xcode project and `xcodebuild`.
- Minimum macOS version: macOS 14.0, primarily because SwiftData requires macOS 14+.
- External dependencies: none. Add dependencies only with a documented reason.

## 6. Architecture
Preferred structure:

```text
MacScope/
├── App/
├── Features/
│   ├── MenuBar/
│   ├── Dashboard/
│   ├── Processes/
│   ├── Alerts/
│   └── Settings/
├── Core/
│   ├── Models/
│   ├── Metrics/
│   ├── Processes/
│   ├── Persistence/
│   ├── Notifications/
│   └── Utilities/
├── Platform/
│   └── macOS/
├── Resources/
└── Tests/
```

Responsibilities:
- UI: SwiftUI views render normalized models only; no raw Mach, libproc, sysctl, IOKit, or shell calls in views.
- Application state: `AppState` owns current snapshot and monitoring lifecycle on the main actor.
- Metric collectors: protocol-based services collect one metric family each and normalize raw values.
- Process discovery: isolated process service ranks CPU and memory usage and classifies developer tools.
- Historical data: persistence layer stores bounded metric samples and alert events.
- Alerts: alert evaluator compares normalized samples against user rules; notification scheduler handles permission and delivery.
- Preferences: monitoring and alert preferences are explicit models and later persisted.
- Platform integrations: `Platform/macOS` owns direct macOS API calls and documents API limitations.

## 7. Core Domain Models
- `SystemSnapshot`: one normalized point-in-time view of system health.
- `CPUStats`: total and per-core CPU usage ratios from sampled tick deltas.
- `MemoryStats`: physical memory totals, available memory, compressed memory, wired memory, and pressure state.
- `SwapStats`: total and used swap bytes.
- `DiskStats`: volume capacity/availability and aggregate read/write throughput.
- `NetworkStats`: aggregate upload/download throughput.
- `BatteryStats`: battery percentage, charging state, and active power source.
- `ProcessStats`: normalized per-process identity, CPU, memory, path, bundle ID, and developer-tool classification.
- `DeveloperTool`: known developer-tool grouping labels.
- `MetricSample`: historical value for a metric at a time.
- `AlertRule`: threshold rule for a metric.
- `AlertEvent`: recorded alert trigger.
- `MonitoringPreferences`: refresh interval, alert enablement, and retention settings.

## 8. Metric Definitions
CPU usage:
- Source API: Mach `host_processor_info` with `PROCESSOR_CPU_LOAD_INFO`.
- Units: ratio `0.0...1.0`.
- Sampling: calculated between two samples; not meaningful from a single raw read.
- Method: compare user/system/nice/idle tick deltas; usage is non-idle delta divided by total delta.
- Accuracy: short intervals can be noisy; Apple Silicon performance/efficiency cores may make averages less intuitive.
- Permissions: none expected for aggregate CPU.

Memory:
- Source API: `host_statistics64` with `vm_statistics64`, plus `ProcessInfo.physicalMemory`.
- Units: bytes.
- Method: total from physical memory; available should be free plus reclaimable/inactive where supported; used is explicitly `total - available`.
- Accuracy: macOS memory compression and purgeable memory mean "used" is not the same as "bad".
- Permissions: none expected.

Memory pressure:
- Source API: public VM statistics where available, with possible use of `ProcessInfo` thermal/system indicators for context.
- Units: enum `normal`, `warning`, `critical`, `unknown`.
- Accuracy: must be documented before displaying as authoritative.

Swap:
- Source API: `sysctl vm.swapusage` where available; VM counters may provide secondary context.
- Units: bytes.
- Method: total and used swap reported by the OS.
- Accuracy: swap values can change quickly and do not alone imply a problem.

Disk capacity:
- Source API: Foundation volume resource values.
- Units: bytes.
- Method: query the startup or selected volume for total and available capacity.
- Accuracy: APFS snapshots and purgeable space can affect user-visible free space.

Disk activity:
- Source API: public IOKit registry counters where practical.
- Units: bytes per second.
- Method: byte counter deltas divided by elapsed time.
- Accuracy: aggregate device counters are best-effort; per-process disk activity is out of MVP.

Network:
- Source API: `getifaddrs` interface byte counters.
- Units: bytes per second.
- Method: sum eligible non-loopback interface byte deltas divided by elapsed time.
- Accuracy: VPNs, virtual interfaces, and interface changes can skew totals.

Battery:
- Source API: IOKit power source APIs.
- Units: percentage ratio and charging boolean.
- Method: read current capacity, max capacity, and power-source state.
- Accuracy: desktop Macs may report no internal battery.

Process CPU and memory:
- Source API: `proc_listpids`, `proc_pidinfo`, `proc_pidpath`, and `NSWorkspace` metadata where available.
- Units: CPU ratio and resident bytes.
- Method: CPU requires sampled process time deltas; memory uses resident size where available.
- Accuracy: short-lived processes can disappear mid-sample; sandboxing may limit detail.

## 9. Data Flow
```text
macOS API
→ Metric collector
→ Normalized domain model
→ Monitoring service
→ Application state
→ Menu bar and dashboard
→ Historical storage
→ Alert evaluation
```

Collectors produce normalized values. UI never calculates from raw OS structs.

## 10. Concurrency Rules
- Use Swift concurrency and `async`/`await`.
- Keep UI state on `@MainActor`.
- Use cancellable monitoring tasks; polling must stop when monitoring is disabled or the app exits.
- Use actors for mutable shared collector state, previous samples, and history buffers.
- Never block the main thread with Mach, IOKit, sysctl, process enumeration, disk, or network work.
- Avoid uncontrolled loops; all polling must use the configured interval.

## 11. Performance Requirements
Initial targets:
- Low idle CPU usage.
- Predictable memory usage.
- No uncontrolled polling loops.
- No unnecessary process spawning.
- Batched persistence writes.
- Configurable sampling intervals.
- No unlimited historical retention.

Current measurements: none yet. Add measurements with Instruments after collector accuracy is manually validated.

## 12. Privacy and Security
- No telemetry without explicit consent.
- No collection of file contents.
- No collection of browser history.
- No collection of passwords, tokens, personal messages, or source code contents.
- No silent data transmission.
- No unnecessary elevated permissions.
- No process termination without explicit user action.
- No hidden background behavior.
- Store preferences and metrics locally.
- Clearly explain every requested permission.

## 13. macOS Permissions and Distribution
- App Sandbox: must be tested against each collector before claiming Mac App Store compatibility.
- Hardened Runtime: required for direct distribution and notarization.
- Code signing: local debug builds may use ad-hoc signing; release builds need a Developer ID identity.
- Notarization: required before distributing outside the Mac App Store.
- Login item behavior: future opt-in only.
- Notifications: require user authorization before alerts can be delivered.
- Accessibility: not required for MVP; do not request unless a future feature truly needs it.
- Privileged helper: not required for MVP; any future helper must have a separate threat model and user-visible reason.
- Mac App Store limitations: low-level process and device visibility may be constrained by sandboxing.

## 14. Coding Standards
- Use clear Swift names that describe units and timing.
- Keep raw platform API calls out of UI files.
- Prefer protocols for collectors, process discovery, notifications, persistence, and clocks.
- Keep domain calculations pure and unit-tested.
- Handle API failures without crashing.
- Avoid force unwraps and force casts.
- Avoid unexplained constants; name sampling intervals, byte multipliers, and thresholds.
- Avoid unnecessary singletons.
- Do not add premature abstractions beyond clear platform boundaries.
- Use structured logging when runtime diagnostics are added.
- Document any private API, shell command, elevated permission, or unsupported metric before implementation.

## 15. Testing Strategy
- Unit-test CPU tick delta calculations.
- Unit-test memory, swap, disk, and network calculations with mock raw samples.
- Unit-test alert rule evaluation.
- Unit-test developer-tool classification.
- Unit-test history retention.
- Unit-test formatting helpers.
- Use mock collectors so tests do not depend on the current machine state.
- Add integration tests only where macOS APIs are stable enough for local runs.
- Manual verification should compare displayed metrics against Activity Monitor and system tools, with documented expected drift.

## 16. Commands
Verified after scaffold:
- Open project: `open MacScope.xcodeproj`
- List project: `xcodebuild -list -project MacScope.xcodeproj`
- Build: `xcodebuild -project MacScope.xcodeproj -scheme MacScope -configuration Debug -derivedDataPath build/DerivedData build`
- Test: `xcodebuild -project MacScope.xcodeproj -scheme MacScope -configuration Debug -derivedDataPath build/DerivedData test`
- Run: `./script/build_and_run.sh`
- Verify launched process: `./script/build_and_run.sh --verify`
- Local release check: `./script/release_check.sh`
- Developer ID package/notarize, after credentials are configured: `DEVELOPMENT_TEAM="TEAMID12345" DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID12345)" NOTARY_PROFILE="macscope-notary" ./script/package_release.sh`

Formatting/linting: no formatter or linter is configured yet.

Release build command to verify before use:
`xcodebuild -project MacScope.xcodeproj -scheme MacScope -configuration Release -derivedDataPath build/DerivedData build`

## 17. Development Roadmap
### Phase 1: Foundation
- Project structure.
- Domain models.
- Collector protocols.
- Monitoring scheduler.
- Menu bar shell.
- Status: completed.

### Phase 2: Core Metrics
- CPU.
- Memory.
- Swap.
- Disk.
- Network.
- Battery.
- Status: implemented for MVP with documented best-effort limits.

### Phase 3: Process Monitoring
- Process discovery.
- CPU and memory ranking.
- Developer-tool classification.
- Status: implemented for MVP with sampled process CPU and resident memory ranking.

### Phase 4: History and Charts
- Sampling.
- Retention.
- Persistence.
- Charts.
- Status: implemented with one-hour local JSON history; SwiftData migration remains available later.

### Phase 5: Alerts and Settings
- Threshold rules.
- Notifications.
- Refresh preferences.
- Status: implemented for CPU, memory, and swap thresholds.

### Phase 6: Stabilization
- Testing.
- Performance profiling.
- Permission review.
- Packaging.
- Signing.
- Notarization.
- Status: started; build and tests pass, release packaging remains pending.

## 18. Known Limitations
- GPU metrics are not available through a simple stable public API.
- Temperature and fan monitoring often require SMC access or private/unsupported approaches.
- Per-process network statistics are not MVP and may require elevated privileges or complex attribution.
- Per-process disk statistics are not MVP and may be limited by public API visibility.
- App Sandbox may restrict process and system visibility.
- Elevated privileges are not part of MVP.
- Apple Silicon has performance and efficiency cores, so aggregate CPU readings need careful explanation.
- Mac App Store distribution is not guaranteed until sandbox behavior is verified.

## 19. AI Agent Working Rules
- Read `AGENTS.md` before modifying code.
- Inspect relevant files before proposing changes.
- Do not rewrite working architecture without justification.
- Do not add dependencies without explaining the need.
- Keep the application native and lightweight.
- Do not implement private-API solutions silently.
- Do not claim a metric is accurate without defining its source and calculation.
- Add or update tests for meaningful logic changes.
- Keep changes small and reviewable.
- Update `AGENTS.md` when architecture, scope, commands, dependencies, or milestones change.
- Preserve backwards compatibility unless a deliberate migration is documented.
- Clearly separate implemented features from planned features.
- Never mark a task complete without verifying the build or explaining why verification was not possible.

## 20. Decision Log
| Date | Decision | Reason | Alternatives considered | Consequences |
| --- | --- | --- | --- | --- |
| 2026-06-25 | Start from a new native Xcode macOS app scaffold. | Repository was empty and the product is a native menu bar app. | SwiftPM-only executable, Electron, web app. | Xcode project must be maintained; native APIs remain first-class. |
| 2026-06-25 | Set minimum macOS to 14.0. | SwiftData requires macOS 14+. | Lower deployment target with Core Data or file storage. | Smaller OS support range, simpler MVP persistence. |
| 2026-06-25 | Use public APIs first and document limitations. | Metrics must be trustworthy and distribution-friendly. | Private APIs, privileged helper, shell-heavy polling. | Some advanced metrics stay out of MVP. |
| 2026-06-25 | Direct signed/notarized distribution first; App Store compatibility later. | Sandbox impact on metric visibility must be proven. | Mac App Store first. | Distribution planning must include Developer ID signing and notarization. |
| 2026-06-25 | Begin with placeholder monitoring rather than fake real metrics. | The foundation should build without claiming unsupported accuracy. | Hardcoded collectors labeled as real. | Next milestone is real CPU and memory collectors. |
| 2026-06-25 | Use public macOS APIs for MVP collectors. | Keeps MacScope native, lightweight, and permission-conscious. | Shell polling, private APIs, privileged helper. | Some metrics are aggregate or best-effort rather than per-process. |
| 2026-06-25 | Persist short-term history as local JSON before wiring SwiftData writes. | Simpler, auditable local-only persistence for one-hour samples. | Immediate SwiftData write pipeline. | SwiftData records remain available for a later migration. |
| 2026-06-25 | Request notification permission only when alerts are enabled. | Respects user intent and avoids unnecessary permissions. | Ask at first launch. | Alerts can evaluate silently until the user enables notifications. |
| 2026-06-25 | Document direct Developer ID deployment before App Store distribution. | The current app uses low-level system visibility that must be sandbox-tested before App Store claims. | Mac App Store first. | Public deployment requires Developer ID signing, notarization, stapling, and Gatekeeper validation. |
| 2026-06-25 | Keep Release entitlement injection disabled but preserve hosted Debug tests. | Distribution artifacts must not include `get-task-allow`; XCTest still needs a hostable debug app. | Hostless tests without a library target. | The app detects XCTest launch and exits after a short grace window. |
