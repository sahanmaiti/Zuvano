# Verification Plan

## 1. Baseline (recorded 2026-12-20, commit `93a0632`)

| Item | Result |
|---|---|
| Build, scheme `Zuvano`, iPhone 17 / iOS 27.2 simulator | Succeeded |
| Tests | 156 passed (195 runs incl. parameterized), 1 skipped, 1 failed |
| Known failure | `MotionFlowTests/testTextReviewAndDiscard`. The `Continue` query also matches the keyboard's QuickPath intro on fresh simulator clones. This is test fragility that predates the migration. **Resolved in M3:** the button is now "Find plans". |

Every milestone must end at or above this baseline. No new failures are allowed. From M3 on, the baseline is all passing: 160 tests, 1 skipped. From M3b on: 161 tests, 1 skipped. From M5 on: 169 tests, 1 skipped. From M5b on: 182 tests, 1 skipped. From M7 on: 186 tests, 1 skipped. From M9 on: 194 tests, 1 skipped. `RecentlySavedFlowTests` writes one real reminder to the simulator's Reminders each run. From M10 on: 196 tests, 1 skipped. From the Skip follow-up on: 195 tests, 1 skipped; `SkipFailedSaveFlowTests` writes one real event to the simulator's Calendar and uses the debug-only `-ZuvanoUITestFailReminderSaves` launch argument. From M12 on: 197 tests, 1 skipped; UI tests launch with `-zuvano.tourSeen YES` except `TourFlowTests`.

## 2. Commands (run from `Zuvano/`)

```sh
# Full build + all tests (verified)
xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Unit tests only (standard xcodebuild flag; not separately run in Phase 0)
xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:ZuvanoTests
```

If the simulator refuses to launch `ZuvanoUITests.xctrunner` (`FBSOpenApplicationServiceErrorDomain` / `RequestDenied`, seen during Phase 0), shut down the clones and erase them. Count it as an environment failure, not a test result.

## 3. Regression per milestone

| Milestone | Required automated tests | Manual flow checks |
|---|---|---|
| M1–M2 | All unit tests; new font-availability assert | Previews light/dark/AX5 |
| M3 | All; `MotionFlowTests` | Paste, photo pick, type text, empty input, submit-twice blocked |
| M4 | `ProcessingRegressionTests` | Cancel → Keep processing / Discard; Reduce Motion |
| M5 | `AppFlowCoordinatorExecutionTests`, `DraftValidatorTests`, new selection-mapping test | Select/deselect all, Save N items, edit, discard, permissions denied banner |
| M6 | `DraftValidatorTests`, `IntentNormalizerTests` | Show map (network lookup only after tap), all-day, invalid end, unsaved changes |
| M7 | `DraftExecutionServiceTests`, `NativeEventKitReliabilityTests`, `ExecutionTests`, `EventKitCalendarResolutionTests` | First permission request on a fresh install for Calendar only, Reminders only, and both; uncertain write → Check destination, no retry |
| M8 | `ProcessingRegressionTests`, `TextExtractionTests` | OCR failure → manual transcription; unsupported input has no retry |
| M9 | `RecentActionStoreTests`, `PurgeTests` | Edit local copy, blank title blocked, clear each range, empty state |
| M10 | `PrivacyComplianceTests` | Return from iOS Settings refreshes access; haptics toggle persists |
| M11 | `ShareHandoffTests` | Share text from Messages and an image from Photos; failure returns after 2 s |
| M13 | Entire suite | All critical flows below |

### Critical end-to-end flows (on a device before release)
1. Paste → process → review both → Save 2 → the event and reminder exist in the native apps.
2. Deselect one → only the selected item is created.
3. Deny Reminders → the Calendar item saves and the reminder shows "Access needed".
4. Kill the app during a save → relaunch → "Check Calendar", with no duplicate.
5. Share a screenshot → the app opens to processing with onboarding skipped.
6. Airplane mode → the whole pipeline works; only "Show map" fails gracefully.

## 4. Accessibility and appearance matrix

Check each migrated screen in:
- **Appearance:** Light (Morning) and Dark (Midnight). After D4, also the in-app override with the system set to the opposite appearance.
- **Dynamic Type:** default (Large), XXXL, AX3 and AX5. No truncated actions, the footer stays reachable, and the content scrolls.
- **Reduce Motion:** on and off. Transitions become crossfades and the processing ring stops animating.
- **VoiceOver:**
  - Every control is labelled.
  - The selection mark exposes `isSelected`.
  - Decorative lake art is hidden.
  - Announcements post after saves (the existing `AccessibilityNotification.Announcement`).
- **Contrast:**
  - Body `#535D71` on paper `#F8F7F2` and hint `#687184` on paper need a check for ≥ 4.5:1.
  - Midnight body `#BDC7D9` on `#101623` needs the same check.
  - Run the `accessibility-sufficient-contrast-specialist` skill on M1 tokens.
- **Sizes:**
  - iPhone 17 (402×874, matches Figma).
  - iPhone 17e or a 375-pt-wide simulator for the compact frame `67:8709`.
  - iPhone 18 Pro Max.

## 5. Figma-to-simulator visual comparison

1. **Device:** iPhone 17 simulator (402×874 pt, same as the Figma frames), status bar overridden:
   `xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3`
2. **Appearance:** `xcrun simctl ui booted appearance light|dark`; Dynamic Type `xcrun simctl ui booted content_size large`.
3. **State:** use the Figma sample content ("Let's have a picnic at Lakeview Park on Saturday at 5 PM…", Mira and Maya items). Use SwiftUI `#Preview`s with fixture snapshots for states that are hard to reach (failures, interrupted writes). Don't add debug code paths to the release app.
4. **Capture:**
   - App: `xcrun simctl io booted screenshot <name>.png`.
   - Figma: `get_screenshot` of the matching frame ID (FIGMA_INVENTORY §4), with the Night frame for dark.
5. **Compare** side by side at 1x and check:
   - Layout geometry within ±2 pt.
   - Token colors exact.
   - Type family, size and weight exact.
   - Icon names per D2.
   - Mark intended deviations: system alerts, keyboard, UIPasteControl label, native DatePicker.
6. **Record** results per milestone in the commit description or `docs/build-log/`, with "intended deviation" noted where native behavior wins.

## 6. Exit criteria for the migration
- All milestones M1–M11 are merged. M12 counts only if it was approved.
- Test suite at or above baseline.
- Every frame in FIGMA_INVENTORY §4 (excluding §26 QA, Tour if deferred, and the MapKit illustration) has been compared in both appearances.
- The accessibility matrix passes at AX5 and with VoiceOver on the critical flows.
- No changes under `Intelligence/`, `Extraction/`, `Execution/`, `Persistence/`, `Domain/` or `Orchestration/` beyond approved items.
