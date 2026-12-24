# Testing

## Commands

Run from `Zuvano/`.

```sh
# Everything
xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano \
  -destination 'platform=iOS Simulator,name=iPhone 17'

# Unit tests only
xcodebuild test -project Zuvano.xcodeproj -scheme Zuvano \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:ZuvanoTests
```

- UI tests expect a clean state: run `xcrun simctl uninstall <udid> com.zuvano.app` first.
- UI tests write a few events and reminders to the simulator's own Calendar and Reminders.
- `NativeEventKitReliabilityTests` is skipped by default. `eval/native-eventkit.sh` runs it on a disposable simulator.
- The extraction benchmark has [its own guide](../eval/README.md).

## Which tests cover what

| Area | Tests |
|---|---|
| Understanding and dates | `UnderstandingTests`, `ModelGroundingTests`, `IntentNormalizerTests`, `DraftGenerationTests` |
| Capture and processing | `TextExtractionTests`, `ProcessingRegressionTests`, `PickedPhotoTests`, `PipelineFailureCopyTests` |
| Review and editing | `DraftValidatorTests`, `ReviewSelectionTests`, `ReviewGuidanceTests`, `ReviewShortcutsFlowTests` |
| Saving | `DraftExecutionServiceTests`, `ExecutionTests`, `AppFlowCoordinatorExecutionTests`, `EventKitCalendarResolutionTests`, `NativeEventKitReliabilityTests` |
| Sharing | `ShareHandoffTests`, `ShareHandoffImportTests` |
| Privacy and recents | `PurgeTests`, `PrivacyComplianceTests`, `RecentActionStoreTests` |

## Check by hand on a device before release

1. Paste, process, review and save two items. Both exist in Calendar and Reminders.
2. Deselect one item. Only the selected one is created.
3. Deny Reminders. The event saves and the reminder shows that access is needed.
4. Kill the app during a save and relaunch. It says to check the destination, and there is no duplicate.
5. Share a screenshot, then open Zuvano. It goes straight to processing.
6. Turn on Airplane Mode. Everything works except "Show map".

## Accessibility and appearance

Check changed screens in:

- **Appearance:** light, dark, and the in-app override set against the system.
- **Dynamic Type:** default, XXXL, AX3 and AX5. Nothing is cut off and the main button stays reachable.
- **Reduce Motion:** on and off.
- **VoiceOver:** every control is labelled, selection is announced, decorative art is hidden, and results are announced.
- **Contrast:** at least 4.5:1 for text.
- **Sizes:** iPhone 17 (402 × 874 pt, same as Figma), a 375 pt wide iPhone, and iPhone 18 Pro Max.

Compare against the frame listed in the [Figma inventory](design/FIGMA_INVENTORY.md). System alerts, the keyboard, the paste control and date pickers stay native.
