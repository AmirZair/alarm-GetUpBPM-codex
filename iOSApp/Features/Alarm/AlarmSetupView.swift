import SwiftUI
import GetUpBPMShared

struct AlarmSetupView: View {
    @ObservedObject var viewModel: AlarmSetupViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Alarm") {
                    DatePicker(
                        "Time",
                        selection: $viewModel.selectedTime,
                        displayedComponents: .hourAndMinute
                    )
                }

                Section("Baseline Source") {
                    Toggle("Prefer HealthKit Resting HR", isOn: $viewModel.preferRestingHeartRate)
                    Picker("Sleep baseline mode", selection: $viewModel.sleepMode) {
                        Text("Median of nightly medians").tag(SleepBaselineMode.nightlyMedians)
                        Text("Median of all sleep samples").tag(SleepBaselineMode.allSamplesMedian)
                    }
                    Stepper(
                        "Sleep sessions: \(viewModel.sleepSessionsToUse)",
                        value: $viewModel.sleepSessionsToUse,
                        in: 1...30
                    )
                    Stepper(
                        "Window per night (minutes): \(viewModel.sleepWindowMinutesPerSession)",
                        value: $viewModel.sleepWindowMinutesPerSession,
                        in: 0...180,
                        step: 5
                    )
                }

                Section("Gating") {
                    Stepper(
                        "Delta: +\(Int(viewModel.deltaBPM)) bpm",
                        value: $viewModel.deltaBPM,
                        in: 5...30,
                        step: 1
                    )
                    Stepper(
                        "Emergency override after \(viewModel.emergencyOverrideMinutes) min",
                        value: $viewModel.emergencyOverrideMinutes,
                        in: 1...15,
                        step: 1
                    )
                }

                Section("Actions") {
                    Button("Request Health + Notification Permissions") {
                        Task { await viewModel.requestPermissions() }
                    }
                    Button("Save Alarm") {
                        Task { await viewModel.saveAlarm() }
                    }
                    Button("Debug: Schedule +2 min alarm") {
                        Task { await viewModel.scheduleDebugAlarmInTwoMinutes() }
                    }
                }

                if let baseline = viewModel.latestBaseline {
                    Section("Latest Baseline") {
                        LabeledContent("Source", value: baseline.source.rawValue)
                        LabeledContent("Baseline", value: "\(Int(baseline.baselineBPM)) bpm")
                        LabeledContent(
                            "Target",
                            value: "\(Int(GatingRule.targetHeartRate(baselineBPM: baseline.baselineBPM, deltaBPM: viewModel.deltaBPM))) bpm"
                        )
                    }
                }

                if !viewModel.statusMessage.isEmpty {
                    Section("Status") {
                        Text(viewModel.statusMessage)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("GetUpBPM")
        }
    }
}

#Preview {
    AlarmSetupView(
        viewModel: AlarmSetupViewModel(
            healthService: IOSHealthKitService(),
            notificationScheduler: IOSAlarmNotificationScheduler(),
            connectivityService: IOSWatchConnectivityService(),
            payloadStore: AlarmPayloadStore(appGroupIdentifier: GetUpBPMConstants.appGroupIdentifier)
        )
    )
}
