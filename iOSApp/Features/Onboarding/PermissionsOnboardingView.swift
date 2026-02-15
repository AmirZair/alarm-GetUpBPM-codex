import SwiftUI

struct PermissionsOnboardingView: View {
    let onRequestPermissions: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("GetUpBPM Permissions")
                .font(.title2.bold())

            Text("Enable HealthKit and notifications so GetUpBPM can compute your baseline and fire alarms.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button("Grant Permissions", action: onRequestPermissions)
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
