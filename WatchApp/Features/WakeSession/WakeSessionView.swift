import SwiftUI

struct WakeSessionView: View {
    @StateObject var viewModel: WakeSessionViewModel

    var body: some View {
        VStack(spacing: 10) {
            switch viewModel.alarmState {
            case .ringing:
                ringingView
            case .dismissed:
                dismissedView
            case .idle:
                idleView
            }

            Text(viewModel.statusText)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
        .padding(12)
        .task {
            await viewModel.bootstrap()
            await viewModel.activateAlarmIfDue()
        }
    }

    private var ringingView: some View {
        VStack(spacing: 8) {
            Text("I'm Awake")
                .font(.headline)

            Text("\(Int(viewModel.currentHeartRate))")
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .monospacedDigit()

            Text("Target: \(Int(viewModel.targetHeartRate)) bpm")
                .font(.caption)

            Button("Stop Anyway") {
                Task { await viewModel.stopIfAllowed() }
            }
            .buttonStyle(.bordered)
            .tint(.red)
            .disabled(!viewModel.emergencyOverrideAvailable)
        }
    }

    private var idleView: some View {
        VStack(spacing: 8) {
            Text("GetUpBPM")
                .font(.headline)

            if let payload = viewModel.payload {
                Text(String(format: "Alarm %02d:%02d", payload.schedule.hour, payload.schedule.minute))
                    .font(.caption)
            } else {
                Text("No alarm synced")
                    .font(.caption)
            }

            Button("Simulate Alarm") {
                Task { await viewModel.startWakeSession() }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var dismissedView: some View {
        VStack(spacing: 8) {
            Text("Dismissed")
                .font(.headline)
            Text("Max HR: \(Int(viewModel.maxHeartRate)) bpm")
                .font(.caption)
            Button("Start Again") {
                Task { await viewModel.startWakeSession() }
            }
            .buttonStyle(.bordered)
        }
    }
}
