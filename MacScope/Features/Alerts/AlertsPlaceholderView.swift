import SwiftUI

struct AlertsPlaceholderView: View {
    var body: some View {
        ContentUnavailableView(
            "No Alerts",
            systemImage: "bell",
            description: Text("Alert rules will be evaluated after real collectors are enabled.")
        )
    }
}

