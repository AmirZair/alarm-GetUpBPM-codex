# GetUpBPM Prototype (iOS + watchOS)

Prototype scaffold for a heart-rate gated alarm:
- Alarm configured on iPhone.
- Alarm rings via notifications.
- Dismissal on watch requires live HR to reach `baseline + delta`.
- Baseline uses resting HR (optional), otherwise sleep-session HR median.

## File Tree

```text
.
├── GetUpBPM.xcodeproj
├── Package.swift
├── project.yml
├── Sources
│   └── GetUpBPMShared
│       ├── AlarmModels.swift
│       ├── AlarmPayloadStore.swift
│       ├── BaselineCalculator.swift
│       ├── EventLogStore.swift
│       ├── GatingRule.swift
│       └── SharedConstants.swift
├── Tests
│   └── GetUpBPMSharedTests
│       ├── BaselineCalculatorTests.swift
│       └── GatingRuleTests.swift
├── iOSApp
│   ├── App
│   │   └── GetUpBPMiOSApp.swift
│   ├── Features
│   │   ├── Alarm
│   │   │   ├── AlarmSetupView.swift
│   │   │   └── AlarmSetupViewModel.swift
│   │   └── Onboarding
│   │       └── PermissionsOnboardingView.swift
│   ├── Resources
│   │   ├── GetUpBPMiOS.entitlements
│   │   └── iOS-InfoKeys.plist
│   └── Services
│       ├── IOSAlarmNotificationScheduler.swift
│       ├── IOSHealthKitService.swift
│       └── IOSWatchConnectivityService.swift
└── WatchApp
    ├── App
    │   └── GetUpBPMWatchApp.swift
    ├── Features
    │   └── WakeSession
    │       ├── WakeSessionView.swift
    │       └── WakeSessionViewModel.swift
    ├── Resources
    │   ├── GetUpBPMWatchExtension.entitlements
    │   ├── Watch-InfoKeys.plist
    │   └── WatchExtension-Info.plist
    └── Services
        ├── WatchAlarmNotificationScheduler.swift
        ├── WatchConnectivityReceiver.swift
        └── WatchLiveHeartRateService.swift
```

## Key Swift Files

### `Sources/GetUpBPMShared/BaselineCalculator.swift`
- Baseline source resolution order:
  1. Resting HR (if enabled and available)
  2. Sleep-session median baseline
- Supports:
  - median of nightly medians
  - median of all sleep samples
  - optional last-N-minutes window per sleep session

### `iOSApp/Services/IOSHealthKitService.swift`
- Requests HealthKit authorization.
- Reads latest `restingHeartRate` sample.
- Reads `sleepAnalysis` ranges and fetches raw `heartRate` samples in each interval.
- Returns `SleepSessionHeartRates` for shared baseline calculator.

### `WatchApp/Services/WatchLiveHeartRateService.swift`
- Starts `HKWorkoutSession` + `HKLiveWorkoutBuilder`.
- Streams live HR via `HKLiveWorkoutBuilderDelegate`.
- Designed for continuous updates during active workout (including screen-off scenarios with workout-processing mode).

### `WatchApp/Features/WakeSession/WakeSessionViewModel.swift`
- Alarm ring state machine (`idle/ringing/dismissed`).
- Repeating haptic loop while ringing.
- Gate check: `currentHR >= baseline + delta`.
- Emergency override after configured minutes.
- Persists dismissal logs with baseline/target/time-to-dismiss.

## Run & Test on Mac (Xcode)

1. Generate/open project:
   - `xcodegen generate` (already generated in this repo).
   - Open `GetUpBPM.xcodeproj`.
2. In Xcode, set your signing team for all targets and replace bundle IDs from `com.example.*`.
3. Configure capabilities:
   - iOS app: HealthKit, App Groups (`group.com.example.getupbpm`), Push/Notifications.
   - Watch extension: HealthKit, App Groups, Background Modes with workout processing.
4. Verify entitlements:
   - iOS app -> `iOSApp/Resources/GetUpBPMiOS.entitlements`
   - Watch extension -> `WatchApp/Resources/GetUpBPMWatchExtension.entitlements`
5. Verify Info.plists:
   - iOS app: `iOSApp/Resources/Info.plist`
   - Watch extension: `WatchApp/Resources/WatchExtension-Info.plist` (`WKBackgroundModes` includes `workout-processing`)
6. Build and run on a **physical paired iPhone + Apple Watch**.

## Integration Test Flow (Physical Devices)

1. Launch iOS app, tap permission button, grant Health + notifications.
2. Set alarm using normal time picker, or use debug `+2 min` button.
3. Confirm watch receives sync (watch app status text updates).
4. At alarm time:
   - watch enters wake session,
   - repeating haptics start,
   - live HR updates appear.
5. Raise HR above target (`baseline + delta`) and confirm auto-dismiss.
6. Verify emergency override appears after 5 minutes when still below target.
7. Confirm event logs persist in app group store.

## Unit Tests

Shared logic tests are runnable from repo root:

```bash
swift test
```

Covered:
- median math and sleep-baseline variants
- resting-HR fallback behavior
- gating rule threshold
- emergency override timing

## Notes / Limitations

- Live HR gating requires real Apple Watch hardware and workout authorization.
- Notification mirroring between iPhone/watch can still vary by user settings; this prototype uses shared alarm IDs plus WatchConnectivity sync to reduce duplication.
- Resting HR in HealthKit can be coarse/aggregated; fallback to raw sleep-interval HR is implemented for robustness.
- Prototype stores a single active alarm payload; recurring schedules and snooze strategy are not implemented.
