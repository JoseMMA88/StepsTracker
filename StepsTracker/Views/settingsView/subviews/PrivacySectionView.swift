import SwiftUI

struct PrivacySectionView: View {
    @Environment(StepModel.self) private var stepModel

    var body: some View {
        Section {
            Label("Steps", systemImage: "figure.walk")
            Label("Walking and running distance", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            Text("Steps On Track reads these measurements from Apple Health to show your progress. It does not share health data with third parties.")
                .foregroundStyle(.secondary)

            if !stepModel.isUsingDemoData {
                Button("Review Health access", systemImage: "heart.text.square") {
                    Task { await stepModel.requestHealthPermission() }
                }
                .disabled(stepModel.isUpdating)
            }

            if let policy = URL(string: "https://josemma88.github.io/stepstracker-privacy/") {
                Link(destination: policy) {
                    Label("Privacy policy", systemImage: "hand.raised")
                }
            }
        } header: {
            Text("Privacy")
        } footer: {
            Text("To change existing permissions, open Health, tap your profile and select Apps and Services.")
        }
    }
}
