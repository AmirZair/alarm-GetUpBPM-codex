# AGENTS Memory: GetUpBPM

This file is a project memory and onboarding guide for future coding sessions.
It records architecture, decisions, workflows, and constraints for the `GetUpBPM` prototype.

## Project Goal
Build an iOS + watchOS prototype alarm app where dismissal is gated by heart rate:
- User sets alarm on iPhone.
- Alarm fires at scheduled time on phone/watch via notifications.
- Watch alarm can be dismissed only when live HR reaches `baseline + delta`.
- Emergency override unlocks after configured timeout.

## Current Status
Prototype scaffold is implemented with:
- Generated Xcode project: `GetUpBPM.xcodeproj` (from `project.yml`).
- Local Swift package for shared domain/rules: `GetUpBPMShared`.
- iOS SwiftUI alarm configuration UI and services.
- watchOS SwiftUI wake session UI and workout-based live HR streaming.
- Unit tests for baseline calculation and gate/override rules.

## Repository Structure
- `project.yml`: XcodeGen spec (source of truth for Xcode project generation).
- `GetUpBPM.xcodeproj`: generated project artifact.
- `Package.swift`: local package exposing `GetUpBPMShared`.
- `Sources/GetUpBPMShared`: shared models, constants, logic, storage helpers.
- `iOSApp`: iPhone app code (UI + HealthKit + notifications + WatchConnectivity).
- `WatchApp`: watch app/extension code (UI + workout live HR + gating + logs).
- `Tests/GetUpBPMSharedTests`: unit tests for shared logic.
- `Docs/ImplementationPlan.md`: high-level phased plan.
- `README.md`: run/test instructions and architecture overview.

## Core Architecture
### Shared module (`GetUpBPMShared`)
- `AlarmModels.swift`: schedule/settings/baseline/log payload models.
- `BaselineCalculator.swift`: computes baseline using:
  1) resting HR if enabled and available,
  2) fallback to sleep-interval HR medians.
- `GatingRule.swift`: threshold and emergency override checks.
- `AlarmPayloadStore.swift`: App Group `UserDefaults` payload/baseline persistence.
- `EventLogStore.swift`: file-based wake event log persistence.
- `SharedConstants.swift`: app group + notification identifiers.

### iOS target (`GetUpBPMiOS`)
- `AlarmSetupView` + `AlarmSetupViewModel`: alarm/baseline/gating settings UI.
- `IOSHealthKitService`: reads resting HR and sleep + HR sample intervals.
- `IOSAlarmNotificationScheduler`: schedules iPhone local notification alarm.
- `IOSWatchConnectivityService`: sends payload/baseline to watch.

### watch targets (`GetUpBPMWatchApp`, `GetUpBPMWatchExtension`)
- `WakeSessionView` + `WakeSessionViewModel`: full-screen wake flow and gate state machine.
- `WatchLiveHeartRateService`: uses `HKWorkoutSession + HKLiveWorkoutBuilder` for live HR.
- `WatchAlarmNotificationScheduler`: schedules watch local alarm notification.
- `WatchConnectivityReceiver`: receives payload/baseline from iPhone.

## Important Runtime Behavior
1. iOS computes baseline at alarm setup and persists payload + baseline.
2. iOS schedules local notification and syncs payload to watch.
3. Watch receives sync, persists locally, schedules watch notification.
4. At alarm time, watch enters ringing state and starts repeating haptics.
5. Watch starts workout live HR stream.
6. Alarm dismisses automatically when `currentHR >= baseline + delta`.
7. Emergency override unlocks after `emergencyOverrideMinutes`.
8. Dismissal event is logged with source, target, max HR, and time-to-dismiss.

## Capabilities / Entitlements Required
For correct behavior on real devices, ensure these are enabled in Xcode:
- iOS app:
  - HealthKit
  - App Groups (`group.com.example.getupbpm`)
  - Notifications
- watch extension:
  - HealthKit
  - App Groups (`group.com.example.getupbpm`)
  - Background Modes: workout processing (`WKBackgroundModes` includes `workout-processing`)

Entitlement files:
- `iOSApp/Resources/GetUpBPMiOS.entitlements`
- `WatchApp/Resources/GetUpBPMWatchExtension.entitlements`

## Local Development Commands
- Regenerate Xcode project:
  - `xcodegen generate`
- Run shared tests:
  - `swift test`

## Device Test Notes
- Must run on a physical paired iPhone + Apple Watch for live HR gating.
- Simulator is insufficient for real-time watch HR streaming validation.
- Notification mirroring behavior can vary by user settings.

## Known Limitations
- Single active alarm payload (no recurring scheduler engine).
- No snooze workflow yet.
- watch notification/phone mirroring not fully policy-controlled.
- Full end-to-end validation requires real hardware and correct Apple signing setup.

## Suggested Next Iterations
1. Add recurring alarms and weekday schedules.
2. Add robust wake-session lifecycle handling for app relaunch/resume.
3. Add diagnostics UI for wake logs and sync failures.
4. Add integration/UI tests and mocked HealthKit adapters.
5. Improve notification strategy to reduce duplicate alerts across devices.

## Collaboration Guardrails
- Keep `project.yml` as source-of-truth; regenerate project after target/config changes.
- Prefer editing shared logic in `GetUpBPMShared` and keep iOS/watch thin.
- Preserve App Group key names unless migrating stored data intentionally.
- Avoid destructive git operations unless explicitly requested.
