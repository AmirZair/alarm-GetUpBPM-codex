# Implementation Plan

## Phase 1: Shared Domain + Rules
- Define alarm/baseline/log data models.
- Implement baseline calculator with resting-HR preference and sleep-HR fallback.
- Implement gating rule and emergency override timing.
- Add unit tests for median/gating logic.

## Phase 2: iOS App (Configuration + Sync)
- Build alarm/baseline settings UI in SwiftUI.
- Request HealthKit + notification permissions.
- Query resting HR and sleep HR intervals via HealthKit.
- Schedule local iPhone alarm notifications.
- Save payload/baseline in App Group storage.
- Sync payload/baseline to watch via WatchConnectivity.

## Phase 3: watchOS App (Runtime Wake Flow)
- Receive payload/baseline from phone and schedule local watch notifications.
- At alarm time, start wake session state machine.
- Start `HKWorkoutSession + HKLiveWorkoutBuilder` for live HR stream.
- Drive repeating haptic alarm loop.
- Dismiss only when `HR >= baseline + delta` or emergency override timeout.
- Persist wake-event logs.

## Phase 4: Device Validation
- Validate permission onboarding on fresh install.
- Validate near-term alarm trigger (+2 minutes).
- Validate HR gating and emergency override on paired iPhone/watch hardware.
- Validate shared IDs and watch/phone notification behavior.

## Phase 5: Hardening
- Add recurring alarm support.
- Add explicit mirror-control policy for notification duplication.
- Add diagnostics export for wake logs.
- Add UI tests for settings and sync flow.
