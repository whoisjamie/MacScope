# MacScope

MacScope is a SwiftUI system monitor for macOS. It provides a dashboard and menu bar view for CPU, memory, disk, network, and battery metrics, along with process inspection and alert history.

## Run locally

On macOS 14 or later, open `MacScope.xcodeproj` in Xcode. Select the MacScope scheme and run it on My Mac. Use Xcode's Test action to run the tests in `MacScopeTests`.

Metric collection and history are under `MacScope/Core`. The dashboard, menu bar, alerts, and process screens are under `MacScope/Features`. See [Deployment](DEPLOYMENT.md) for release instructions and the [changelog](CHANGELOG.md) for release notes.
