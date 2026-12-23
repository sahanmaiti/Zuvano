# Zuvano interaction review

## Baseline and plan before editing

Inspected main at 5d21912. Swift 6, iOS 26+, an observable main-actor coordinator, SwiftData snapshots, one NavigationStack, a UIKit share extension and app-group handoffs. Root switches between Home, two text-entry contexts, Processing, Review and Failure. Settings, history, details, editor and source text are push destinations. Permission education uses a cover. Recent history editing uses a sheet. There is no onboarding, tab bar, drag target, imported-preview editor, manual draft insertion or expandable draft card. Exclusion keeps the original draft. The native paste control accepts text. Keep the system picker, permission UI, keyboard, navigation and gesture ownership.

| Priority | Existing interaction and risk | Planned work |
| --- | --- | --- |
| P0 | Processing uses a synthetic extracting snapshot with inert Cancel, staggered entry, repeated shadow/width/scale changes and a timed celebration. Ready fires selection and success before confirmation. | Show neutral preparation, cancellable until real progress, simplify moving parts to one active symbol and route directly to results. Keep pipeline stages and epoch protection. |
| P0 | Each write vibrates separately, mixed results can end with success and the conditional announcement observer misses the first result. Selected and saved both look checked. | One outcome per serialized operation after actual results, protective handling of denied, interrupted and unpersisted saves, visible destination/status per row and accessible announcements. Keep all write and duplicate gates. |
| P0 | Custom press and segment movement ignore Reduce Motion. Small hidden toggle and modal traversal complicate assistive use. | Shared tokens, accessible control targets, reduced alternatives, focus and escape. |
| P1 | Launch and intake switches, manual text validity, photo loading, review counts, validation, draft inclusion, schedule disclosure and action-type changes have inconsistent feedback. | Scoped, short animations. Preserve identity, focus, actual-difference Save rules, no per-character effects. |
| P1 | History deletion, empty and error layouts, permission status and custom Settings rows change abruptly. | Animate only real changes, keep recovery reachable, expose app haptic preference. |
| P2 | Standard controls, map request, read-only history/source, first-run explanation and extension handoff already have native interactions. | Preserve semantics, avoid secondary transitions, sound or duplicate feedback. No new screen. |

The planned sequence was to establish baseline and reusable design primitives, simplify processing and imports, bind review feedback to completed operations, refine secondary surfaces, test and inspect rendered flows, then document results. Verification uses a fresh iPhone 17e simulator, full scheme tests, injected failure and concurrency cases, UI automation, appearance and accessibility checks, and build analysis.

## Implementation

The unit of motion is a change the user can see. The toolbar and the paper-like canvas stay put. A single transition reveals the result, with no stagger or input lock. The shared definitions in [ZuvanoMotion.swift](../Zuvano/Zuvano/DesignSystem/ZuvanoMotion.swift) use SwiftUI animations and transitions. The durations below describe the design targets. Actual frame times vary by device.

| Scope | Standard | Reduce Motion |
| --- | --- | --- |
| Filled and card buttons | 120 ms smooth press, 98.6% scale, opacity | Same opacity without scale |
| Review card surfaces (title link, time chip, "Choose a start time", compact row, source message) | `ZuvanoCardButtonStyle`, same as card buttons (2026-12-21; previously `.plain` with no press state) | Same opacity without scale |
| Custom segments, inclusion and Add count | 160 ms snappy, sliding segment, symbol replacement or numeric text | Static segment and text or opacity change |
| Availability and status | 180 ms ease out | Opacity or immediate change |
| Content and cards | 220 ms smooth, 260 ms gentle spring | Immediate layout changes |
| Launch and flow | 220 ms initial fade, 280 ms flow, 6 pt review reveal | Direct launch and 120 ms crossfade |
| Completion | 380 ms settling check, destination text | Static check with text, no scale |

### From launch to a saved action

- **Launch and Home.** Root initializes the coordinator once against the existing adaptive canvas. No splash, sleep, foreground replay or per-card entrance. The launch screen fills with `LaunchBackground` (the `paper` color in light and dark, set in `AppInfo.plist` `UILaunchScreen`), so a cold launch no longer flashes white before Home (2026-12-21). Capture tiles react to deliberate presses. Photo transfer shows a native activity indicator on the tile while the selected item loads. The picker, paste authorization and share extension retain their system behavior. Home recent updates track identity.
- **Entry and import.** Continue responds to eligibility changes, releases keyboard focus on submission and keeps the text editor out of the animation. Shared text, images, paste and typing converge on the same intake. The old placeholder created a new text/extracting snapshot with a no-op Cancel. Preparation now has a real cancellation path and no guessed source.
- **Processing and recovery.** Importing and extracting map to reading, understanding to context, and generating drafts to preparation. A single SF Symbol pulses while working and active. Layer widths, shadows, steps and background remain still. There is no fabricated percentage or minimum dwell. Completion routes immediately. The last progress update (`readyForReview`) lands about 300 ms before the flow switch, so Processing stays on screen with every step done until Review fades in, instead of cutting to the "Preparing…" placeholder (2026-12-21). Invalid input, failure, retry and manual fallback use the same flow switch as review. Retry keeps the underlying pipeline and cancellation epoch.
- **Review.** Stable draft IDs anchor the cards. The Add count changes with eligibility. Exclusion dims a readable row, changes its circle and retains its place. Each row has an independent open action and a named 44 pt inclusion control. Status text names the destination or the need to check a potentially interrupted save. A stored outcome can be read on relaunch without replaying a completion event.
- **Detail and editing.** Custom Event and Details segments fade in the incoming tab and ignore reselection. Editor schedule controls reveal only the dependent rows and start-time note. Type changes update the icon. Native pickers, text fields and date controls keep their own interaction behavior. Both editors keep one save action tied to actual differences. No added motion on every title or notes edit. The optional Apple Maps lookup and source text stay user-initiated.
- **Creation.** The serial operation collects confirmed results separately from the write service. The check requires confirmed, executed and a native identifier. The detail action becomes a destination label and each successful review card names its destination. A partial batch can show real successful rows while reporting a warning. An interrupted result directs the user to check the destination. A persistence-only repair can restore the saved state without a second success haptic. No change to permissions, validation, stores, duplicate protection or EventKit calls.
- **Save, processing and swipe back (2026-12-23).** A batch keeps one "Saving items…" state from the first write to the last (`savingDraftIDs`); later items read "Waiting". The final checkmark stays for 350 ms (`finalCheckHold`) after every write has finished, then cross-fades to "All set". This is the only timed hold in the app and it never delays a write. Processing shows its real layout from the first frame, and its headline swaps without a fade. The edge swipe works on pushed screens (`zuvanoSwipeBack`), except in the draft editor while it has unsaved changes.
- **Review shortcuts (2026-12-23).** Select all, Deselect all, "Try again" and "Finish saving" on several items are each one update with one result haptic. The time sheet gives a selection haptic, pops the checkmark and rolls the time (a fade under Reduce Motion); "Other time…" pushes the editor under the closing sheet. Saving from an item's page ends with a Done button. After 8 s of processing a quiet "Still working. This can take a moment." fades in, with no estimated progress. The editor's lower Cancel hides while the keyboard is up, except at accessibility sizes.
- **Smaller fixes (2026-12-23).** Clear history swaps its two steps without overlapping (a short fade under Reduce Motion) and has a way back to the ranges. Text buttons ease their press fade like the other buttons. A picked photo's preview is decoded at screen size off the main thread before the screen appears.
- **Navigation and secondary screens.** Stack pushes, native permission education, prompts, dialogs, history context menus and medium/large detents keep their original presentation. The custom discard overlay fades, hides underlying content from assistive navigation, focuses the heading and supports escape. History rows and the empty message adapt to removals. Settings animates changed status text and includes the app feedback switch. No extra animation on read-only detail or the extension's system handoff.

### Tactile and spoken feedback

[ZuvanoHaptics.swift](../Zuvano/Zuvano/DesignSystem/ZuvanoHaptics.swift) maps semantic events to native sensory feedback. One local preference, `zuvano.hapticFeedback`, defaults to true. Turning it off suppresses app feedback independently of announcements and system-control behavior. The active-scene check prevents queued background feedback. Identical results from different deliberate attempts can be announced separately. An unchanged event never fires on redraw.

| Trigger | App feedback |
| --- | --- |
| Changed custom segment or persisted include/exclude | Selection |
| Fresh successful intake or retry reaching review, including empty results | Light impact at 0.6 intensity and result count or empty message |
| Confirmed conversation discard, actual history deletion or clearing a nonempty range | Medium impact at 0.7 intensity |
| Fully successful creation request | One success after native save and identifier persistence, with counts by destination |
| Mixed result, permission denial, uncertain save or empty paste | Warning |
| Definite write failure, failed processing, unusable photo/share/input or edit persistence failure | Error, with visible recovery information |
| Identifier persistence error | Error or partial warning, native alert. Successful repair has no second success pulse |
| Launch, restore, appearance, repeat selection, redundant create, pre-alert, navigation, typing, ordinary scrolling, native picker/toggle, system sheets | No extra app haptic |

### Accessibility and performance

The announcement observer previously existed only after there was an announcement. A stable root observer now covers the first result and detail navigation. Processing announces distinct active stages. State remains available as text, shapes, control names and values. Larger text stacks capture options and permission rows, grows the native Paste control, lets status screens scroll, and replaces the draft tile with a readable type label. The custom confirmation supports accessibility escape and keyboard cancel. System prompt behavior remains native.

No additional dependency, display link, animation timer, delay task, animated shadow or continuous layout calculation was introduced. The phase badge belongs to the processing subtree, observes scene activity and Reduce Motion, and loses its effect when the view leaves. The branch for terminal phases contains no pulsing badge. Existing system progress controls continue to communicate actual work.

## Review and refinement

**First launch.** On the original build a capture immediately after submission showed an empty ivory panel with a Cancel control. The staggered entry also made fast work harder to follow. The revised flow presents content together and never waits for a celebration. The remaining variability is the real work, including the model and OCR.

**Design review.** The warm canvas, card radii, icon tints, typography and single Save affordance remain familiar. Larger tap targets initially squeezed a short title onto a second line. Removing redundant spacer width restored room for the title. Reducing the dimming on excluded cards kept them readable. The first tab crossfade briefly overlaid two sets of text. The final transition removes the old form immediately and fades in only the incoming content.

**Engineering review.** The implementation reuses the existing serialized create boundary, SwiftUI observation and the standard preferences store. The new preference is the only persistent setting added. There is no new framework, model, migration, analytics, network call or change to the extension protocol. No intelligence, extraction, validator, EventKit service or SwiftData source changed.

**Customer review.** An included item used to look almost identical to a completed one. An explicit “Added to Calendar” or “Added to Reminders” line makes the outcome legible even with haptics muted. A mixed save still needs attention. Long titles can still truncate in the compact history list, with full details available on tap.

### Review scores

These subjective scores out of ten reflect an engineering and design review of the source, simulator interactions and captured states. The haptic row rates the mapping and timing rules only.

| Dimension | Before | After | Reason |
| --- | ---: | ---: | --- |
| Motion design | 5 | 8 | Removed delayed staging and extra loops. Results are available as soon as processing returns. |
| Micro-interactions | 5 | 8 | Cards, selection, disclosure and changed Save eligibility respond consistently. |
| Haptic experience | 4 | 8 | Optional, result-specific feedback replaces early and repeated notifications. Hardware feel remains unverified. |
| Visual consistency | 8 | 9 | Familiar canvas and controls, shared timings and explicit status text. |
| Accessibility | 6 | 8 | Reduced alternatives, named toggles, status announcements, adaptive controls and better modal isolation. Full assistive-technology testing remains open. |
| Perceived responsiveness | 6 | 8 | Removes a fixed 1.1-second wait from nonempty review and shows real loading activity. No inference speedup is claimed. |
| Overall premium feel | 6 | 8 | A quieter processing screen and a more decisive save experience, with native system flows intact. |

## File inventory

Paths below are relative to `Zuvano/Zuvano/` unless otherwise indicated.

| Area | Added or changed |
| --- | --- |
| New app source | `DesignSystem/ZuvanoMotion.swift`, `Features/App/CreationFeedback.swift` |
| Shared design | `DesignSystem/ZuvanoHaptics.swift`, `ZuvanoChrome.swift`, `ZuvanoDesignSystem.swift`, `ZuvanoDiscardConversationConfirmation.swift` |
| App | `Features/App/AppFlowCoordinator.swift`, `RootView.swift` |
| Intake | `Features/Home/HomeView.swift`, `ZuvanoPasteControl.swift`, `Features/ManualTextEntry/ManualTextEntryView.swift` |
| Progress and recovery | `Features/Processing/ProcessingView.swift`, `ZuvanoProcessingOrb.swift`, `Features/PipelineFailure/PipelineFailureView.swift` |
| Review | `Features/ActionReview/ActionReviewView.swift`, `FoundItemCard.swift`, `ActionDetailView.swift`, `EditDraftSheet.swift` |
| History and preferences | `Features/Recent/RecentActionItemsView.swift`, `RecentActionEditSheet.swift`, `Features/Settings/SettingsView.swift` |
| Tests | Updated `../ZuvanoTests/AppFlowCoordinatorExecutionTests.swift` and new `../ZuvanoUITests/MotionFlowTests.swift` |
| Report | New `docs/MOTION_IMPLEMENTATION.md` and linked screenshots in `docs/motion/` at repository root |

## Verification

Xcode 27.2 (27B52) on a new iPhone 17e simulator running iOS 27.2. No Xcode MCP endpoint was exposed. I used Xcode command-line tools, XCUITest, simulator screenshots, result bundles and Instruments. All test content and native writes were confined to the temporary simulator.

| Check | Result |
| --- | --- |
| Original application, shared Zuvano scheme | 151 passed, 1 opt-in native test skipped, 0 failed |
| Final shared scheme including the extension | Build, analyze and build-for-testing succeeded. 157 passed, 1 opt-in skip, 0 failed. Includes all 5 XCUITests. |
| Final unit rerun with native testing enabled | 153 passed across 21 suites, 0 skipped, 0 failed. Both Calendar and Reminders interrupted-commit cases executed. Across the runs, all 158 distinct tests passed. |
| Unsigned generic iOS Release | Build and analyze succeeded. This checks compilation and embedding, with no signing or upload. |
| Supplemental simulator scenarios | Separate disposable UI harness against the same app source. Dark mode, Accessibility Large, Reduce Motion on, manual input, background and return, and a live simulator Reminders save passed. Standard motion, light mode, action-type edit, Calendar save, detail, returned review and Recents passed. |
| Accessibility | Home and Settings passed XCUITest sufficient-element-description and hit-region audits. Named inclusion controls, the keyboard editor, save enable/revert, confirmation cancel and discard, and preference off/on were exercised. The simulator reported both Reduce Motion values in their respective runs. |
| Regressions | Added coverage for ready without a delay, empty results, changed inclusion, mute policy, failed processing and explicit retry, mixed writes, announcements, no-op duplicates, pre-alert, denied access, cancellation, persistence repair and interrupted recovery. Existing suites cover OCR, validation, storage, handoff, late outcomes and concurrent creation. |
| Pre-existing diagnostics | Logger isolation warning in EventKitExecutionStore, test-only isolation and unused tuple diagnostics, and skipped App Intents metadata extraction. No source warning was introduced by the motion changes. |

The first comparison run encountered the system keyboard introduction. The test now handles it. A contextual two-action sentence exceeded the original 12-second UI wait and produced two drafts after resuming. The repeatable UI comparison uses two independent explicit requests, identical on the baseline and final build. The compound sentence remains covered by the processing tests. One supplemental picker query initially used the visible value alone. Retesting with the full accessible name verified the change of type. No extraction or timing logic was altered to meet a test timeout.

### Reproduction

Run from the repository root. Set `SIMULATOR_ID` to an isolated, available iOS 27 simulator and `DD` to a scratch derived-data path. The native suite creates simulator records, verifies them and attempts to remove them. Use a disposable simulator only. A normal test run leaves this suite opt-in.

```sh
xcodebuild -project Zuvano/Zuvano.xcodeproj -scheme Zuvano \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -derivedDataPath "$DD" \
  -parallel-testing-enabled NO build analyze build-for-testing
products="$DD/Build/Products"
cp "$products"/Zuvano_*.xctestrun "$products/QA.xctestrun"
xcodebuild test-without-building -xctestrun "$products/QA.xctestrun" \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -parallel-testing-enabled NO
xcrun simctl privacy "$SIMULATOR_ID" grant calendar com.zuvano.app
xcrun simctl privacy "$SIMULATOR_ID" grant reminders com.zuvano.app
plutil -insert TestConfigurations.0.TestTargets.0.EnvironmentVariables.ZUVANO_NATIVE_SIM_TEST \
  -string 1 "$products/QA.xctestrun"
xcodebuild test-without-building -xctestrun "$products/QA.xctestrun" \
  -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -parallel-testing-enabled NO \
  -only-testing:ZuvanoTests
xcodebuild -project Zuvano/Zuvano.xcodeproj -scheme Zuvano -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$DD-release" CODE_SIGNING_ALLOWED=NO build analyze
git diff --check
```

### Profiling and limits

The existing launch test measured five launches per run. Mean elapsed time was 3.437 s at baseline (36.9% relative standard deviation) and 2.443 s on the final simulator run (2.1%). The first baseline launch was 5.96 s. Simulator warm-up and host load make attributing the difference to this implementation unreliable. Removing the explicit 1.1 s hold after draft generation is independently verifiable in the coordinator diff.

Time Profiler attached during the large-text save and return flow. It collected 163 samples, 125 on the main thread, over 3.83 s before the app exited. Instruments reported a table with no known input source. This short sample cannot establish CPU cost, retained memory, battery life or frame pacing. Animation Hitches reported that the simulator platform was unsupported. No sustained frame rate or energy claim is made.

## Simulator evidence

These are unmodified Xcode and simctl captures using synthetic content. The handoff pair uses the same request and test step immediately after tapping Continue. They show a moment in each run. Capture timing varies between runs.

| Interaction | Before | After |
| --- | --- | --- |
| Continue | [Only Cancel visible](motion/before-handoff.png) | [Preparation and Cancel](motion/after-handoff.png) |
| Two drafts | [Original review](motion/before-review.png) | [Review](motion/after-review.png) and [one excluded](motion/selection.png) |
| Successful event | — | [Detail confirmation](motion/calendar-detail.png) and [returned review](motion/calendar-review.png) |
| Accessibility Large, dark, reduced motion | — | [Home with native Paste](motion/large-home.png), [permission rows](motion/large-settings.png) and [saved reminder](motion/large-reminder.png) |
| Preferences and recovery | — | [Haptic preference](motion/settings.png), [shared text](motion/shared.png) and [unreadable image](motion/failure.png) |

A synthetic envelope written to the disposable simulator’s App Group was consumed at launch and produced the expected parcel reminder draft. An invalid shared-image envelope and handoff URL exercised the system open prompt and extraction failure. Retry, manual entry, cancel and confirmed discard returned to Home. The receiving app and envelope format were exercised directly. Sending from an actual host share sheet remains a separate check. The disposable simulator was removed after verification.

## Remaining verification

1. **Physical feedback.** Compare selection, light import, destructive impact, full success, mixed-result warning and failure on an iPhone. Confirm silence with the app preference off, device haptics off and on unsupported hardware. Check timing after real permission prompts, including switching away during a save. The simulator cannot establish tactile quality.
2. **Assistive use.** Run VoiceOver through home, picker, inclusion, editor, confirmation escape, denied permissions and retry. Verify announcement timing and focus restoration on device. Also test Switch Control, hardware-keyboard navigation, maximum text size and landscape. At Accessibility Large the entry screen can require scrolling above the keyboard. Automated element audits cover only the stated screens and categories.
3. **Imports and navigation.** Verify the real Photos picker, native clipboard paste with permission handling, host share extension, interactive dismissal and edge swipe on supported iOS 26 and 27 devices. Exercise the history edit sheet, range clears and repeated imports with realistic data. The extension built, but host-to-extension presentation, live authorization dialogs and every gesture were not tested end to end.
4. **Performance.** Profile long on-device Foundation Models sessions and repeated cancellation on a 60 Hz iPhone and a ProMotion iPhone, including low power and backgrounding. Record Animation Hitches, allocations, leaks and energy. Check long contextual input separately from deterministic direct requests.
