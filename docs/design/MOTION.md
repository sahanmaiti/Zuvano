# Motion and haptics

How Zuvano moves, what it feels like, and the rules behind both.

The unit of motion is a change the user can see. The toolbar and the paper-like canvas stay put. A single transition reveals the result, with no stagger or input lock. The shared definitions in [ZuvanoMotion.swift](../../Zuvano/Zuvano/DesignSystem/ZuvanoMotion.swift) use SwiftUI animations and transitions. The durations below describe the design targets. Actual frame times vary by device.

| Scope | Standard | Reduce Motion |
| --- | --- | --- |
| Filled and card buttons | 120 ms smooth press, 98.6% scale, opacity | Same opacity without scale |
| Review card surfaces (title link, time chip, "Choose a start time", compact row, source message) | `ZuvanoCardButtonStyle`, same as card buttons | Same opacity without scale |
| Custom segments, inclusion and Add count | 160 ms snappy, sliding segment, symbol replacement or numeric text | Static segment and text or opacity change |
| Availability and status | 180 ms ease out | Opacity or immediate change |
| Content and cards | 220 ms smooth, 260 ms gentle spring | Immediate layout changes |
| Launch and flow | 220 ms initial fade, 280 ms flow, 6 pt review reveal | Direct launch and 120 ms crossfade |
| Completion | 380 ms settling check, destination text | Static check with text, no scale |

## From launch to a saved action

- **Launch and Home.** Root initializes the coordinator once against the existing adaptive canvas. No splash, sleep, foreground replay or per-card entrance. The launch screen fills with `LaunchBackground` (the `paper` color in light and dark, set in `AppInfo.plist` `UILaunchScreen`), so a cold launch never flashes white. Capture tiles react to deliberate presses. Photo transfer shows a native activity indicator on the tile while the selected item loads. The picker, paste authorization and share extension retain their system behavior. Home recent updates track identity.
- **Entry and import.** Continue responds to eligibility changes, releases keyboard focus on submission and keeps the text editor out of the animation. Shared text, images, paste and typing converge on the same intake. Preparation can be cancelled for real.
- **Processing and recovery.** Importing and extracting map to reading, understanding to context, and generating drafts to preparation. A single SF Symbol pulses while working and active. Layer widths, shadows, steps and background remain still. There is no fabricated percentage or minimum dwell. Completion routes immediately. The last progress update (`readyForReview`) lands about 300 ms before the flow switch, so Processing stays on screen with every step done until Review fades in. Invalid input, failure, retry and manual fallback use the same flow switch as review. Retry keeps the underlying pipeline and cancellation epoch.
- **Review.** Stable draft IDs anchor the cards. The Add count changes with eligibility. Exclusion dims a readable row, changes its circle and retains its place. Each row has an independent open action and a named 44 pt inclusion control. Status text names the destination or the need to check a potentially interrupted save. A stored outcome can be read on relaunch without replaying a completion event.
- **Detail and editing.** Custom Event and Details segments fade in the incoming tab and ignore reselection. Editor schedule controls reveal only the dependent rows and start-time note. Type changes update the icon. Native pickers, text fields and date controls keep their own interaction behavior. Both editors keep one save action tied to actual differences. No added motion on every title or notes edit. The optional Apple Maps lookup and source text stay user-initiated.
- **Creation.** The serial operation collects confirmed results separately from the write service. The check requires confirmed, executed and a native identifier. The detail action becomes a destination label and each successful review card names its destination. A partial batch can show real successful rows while reporting a warning. An interrupted result directs the user to check the destination. A persistence-only repair can restore the saved state without a second success haptic.
- **Save, processing and swipe back.** A batch keeps one "Saving items…" state from the first write to the last (`savingDraftIDs`); later items read "Waiting". The final checkmark stays for 350 ms (`finalCheckHold`) after every write has finished, then cross-fades to "All set". This is the only timed hold in the app and it never delays a write. Processing shows its real layout from the first frame, and its headline swaps without a fade. The edge swipe works on pushed screens (`zuvanoSwipeBack`), except in the draft editor while it has unsaved changes.
- **Review shortcuts.** Select all, Deselect all, "Try again" and "Finish saving" on several items are each one update with one result haptic. The time sheet gives a selection haptic, pops the checkmark and rolls the time (a fade under Reduce Motion); "Other time…" pushes the editor under the closing sheet. Saving from an item's page ends with a Done button. After 8 s of processing a quiet "Still working. This can take a moment." fades in, with no estimated progress. The editor's lower Cancel hides while the keyboard is up, except at accessibility sizes.
- **Smaller details.** Clear history swaps its two steps without overlapping (a short fade under Reduce Motion) and has a way back to the ranges. Text buttons ease their press fade like the other buttons. A picked photo's preview is decoded at screen size off the main thread before the screen appears.
- **Navigation and secondary screens.** Stack pushes, native permission education, prompts, dialogs, history context menus and medium/large detents keep their original presentation. The custom discard overlay fades, hides underlying content from assistive navigation, focuses the heading and supports escape. History rows and the empty message adapt to removals. Settings animates changed status text and includes the app feedback switch. No extra animation on read-only detail or the extension's system handoff.

## Tactile and spoken feedback

[ZuvanoHaptics.swift](../../Zuvano/Zuvano/DesignSystem/ZuvanoHaptics.swift) maps semantic events to native sensory feedback. One local preference, `zuvano.hapticFeedback`, defaults to true. Turning it off suppresses app feedback independently of announcements and system-control behavior. The active-scene check prevents queued background feedback. Identical results from different deliberate attempts can be announced separately. An unchanged event never fires on redraw.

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

## Accessibility and performance

A stable root observer covers the first result and detail navigation. Processing announces distinct active stages. State remains available as text, shapes, control names and values. Larger text stacks capture options and permission rows, grows the native Paste control, lets status screens scroll, and replaces the draft tile with a readable type label. The custom confirmation supports accessibility escape and keyboard cancel. System prompt behavior remains native.

No dependency, display link, animation timer, delay task, animated shadow or continuous layout calculation is used. The phase badge belongs to the processing subtree, observes scene activity and Reduce Motion, and loses its effect when the view leaves. The branch for terminal phases contains no pulsing badge. Existing system progress controls continue to communicate actual work.
