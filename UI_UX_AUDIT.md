# Zuvano UI/UX Audit

**Audit date:** 27 November 2026  
**Scope:** iPhone-only SwiftUI application; every implemented screen, component, route, state, and user-facing flow. This is an audit and roadmap only: no application source was changed.

## Executive summary

Zuvano has a clear, valuable product loop: bring in a conversation, make its proposed actions inspectable, and require an explicit choice before writing to Calendar or Reminders. The current interface already has a calm, coherent surface treatment—warm adaptive surfaces, consistent rounded cards, a small SF Symbol vocabulary, and unusually good processing-state narration. It is most memorable for making a technically opaque task feel calm and reviewable rather than “AI magic.”

The product is **not yet ready to be called premium or fully accessible**. The biggest weakness is in the moment of commitment: the review list uses a small, unlabeled visual check control to decide what will be written to the user’s system apps, while the surrounding controls and navigation compete for the same tap. This, plus unverified large-text layouts and misleading permission/input copy, creates avoidable uncertainty at the exact point where Zuvano’s product thesis is trust and control.

**Overall rating: Needs work.** There is one Critical accessibility/control issue and several High-priority trust, adaptability, and navigation issues. The design system is a good foundation; it needs stronger interaction contracts and a tighter content hierarchy more than a wholesale visual redesign.

## Method and limits

- Reviewed the product and feature specifications, all current SwiftUI views and design-system components, routing/coordinator states, and the placeholder UI test target.
- Attempted to enumerate and launch an iOS Simulator. The local CoreSimulator service was unavailable (`Connection refused` / no runtimes), so no running-app screenshots, device interaction, dark-mode rendering, VoiceOver tree, Dynamic Type, or actual permission/share-sheet behavior could be visually verified in this environment.
- Findings marked **implementation evidence** are directly supported by the current view code; findings marked **visual verification required** must be rechecked in a working simulator and on device before release. The inability to launch is a test limitation, not an app defect.

## Standards used

- Project intent: user-provided content becomes **user-confirmable** native actions; each draft can be reviewed, edited, rejected, and confirmed independently. `docs/00_PROJECT_CONTEXT.md` §§3, 13 and `docs/04_FEATURE_SPEC.md` F6–F9.
- Apple HIG: `accessibility.md` › Vision and Mobility (text scaling, contrast, 44 × 44 pt default touch targets); `typography.md` › Supporting Dynamic Type; `layout.md` › Adaptability and Phone (responsive layouts and inset controls); `entering-data.md` › Best practices; `text-fields.md` › Best practices; `feedback.md` › Best practices; `loading.md` › Showing progress; `motion.md` › Best practices.

## Experience map reviewed

| Flow | Screens/states assessed |
| --- | --- |
| Intake | Home; native Paste control; photo picker handoff; manual text entry; shared-content handoff/error |
| Processing/recovery | Import, extraction, understanding, draft generation, ready animation, cancellation, interrupted/OCR/understanding/draft-generation failures, retry/manual-entry fallback |
| Review and execution | Empty result; multi-draft review; include/exclude; detail; source text; edit; validation; batch add; individual add; executing/success/failure/retry; permission pre-prompt/denial |
| Retention and settings | Home recents preview; previous-actions list; item detail/edit/delete; clear history; Calendar/Reminders access settings |

## Findings

### Critical

#### A-01 — The include/exclude control is too small and its state is visual-only at the point of confirmation

- **Location:** `Zuvano/Zuvano/Features/ActionReview/FoundItemCard.swift:70-77`; review entry point at `ActionReviewView.swift:86-114`.
- **Severity:** Critical
- **Evidence:** The only visible include/exclude affordance is an SF Symbol button with no padding or minimum frame; its rendered glyph is roughly title-sized, not a 44 × 44 pt control. It is also `accessibilityHidden(true)`. The entire row is combined into a navigation element, with a custom VoiceOver action rather than a discoverable standard include/exclude control. A user must correctly infer that a circle/checkmark changes whether that proposed Calendar/Reminders write will occur.
- **Why it matters:** This is the last selection step before a consequential native write, directly undermining the documented “explicit confirmation” and “user stays in control” promises. It also misses Apple’s default iOS target size and makes the action harder for people with motor impairments.
- **Recommended fix:** Make the trailing action a 44 × 44 pt `Button` with an explicit accessible label/value, for example “Include ‘Meet at cafe’, selected” / “Exclude…, not selected.” Use a clearly differentiated `Toggle`-like row or a separate “Included” state label, and retain the full row as the navigation target. Do not hide the control from VoiceOver; provide a standard action in addition to the custom action if needed.
- **Expected UX improvement:** Every person can accurately see, tap, and verify which items will be created, making the review step feel deliberate rather than fragile.

### High

#### H-01 — Large Dynamic Type will crowd or truncate action titles, metadata, and controls

- **Location:** `FoundItemCard.swift:17-36`, `RecentActionRow.swift:14-40`, `HomeView.swift:96-119`, `ZuvanoDesignSystem.swift:108-116`, `ZuvanoChrome.swift:90-120`, `RecentActionItemsView.swift:121-135`.
- **Severity:** High — visual verification required
- **Evidence:** Review and recent-list titles are forced to one line; rows also reserve horizontal room for a status/check, timestamp, chevron, and icon. The capture tiles have a fixed 130 pt height; circular chrome uses 40 × 40 pt frames; the segmented-control label has a fixed 38 pt height; and the Clear Recents control is fixed to a 40 pt minimum. The only explicit large-text preview in the app is `ProcessingView`.
- **Why it matters:** The product specification explicitly requires Dynamic Type for review content. Apple guidance requires layouts to adapt at all font sizes and to avoid truncation where a useful amount of text cannot remain visible.
- **Recommended fix:** Add previews and UI tests at `.accessibility1` through `.accessibility5` for every route. At accessibility sizes, convert horizontal card rows to a leading text stack plus a separate trailing action row; remove one-line limits for titles; let capture tiles grow vertically; use `ViewThatFits` or a vertical control layout; and enforce 44 pt chrome targets.
- **Expected UX improvement:** Long draft titles, places, and dates remain readable instead of becoming an ambiguity the user must open a second screen to resolve.

#### H-02 — The permission pre-prompt overstates data access and contains noninteractive rows that look actionable

- **Location:** `Zuvano/Zuvano/Features/Permission/PermissionAccessView.swift:17-45, 109-129`.
- **Severity:** High
- **Evidence:** The headline says “Allow Access to Your Data,” while project requirements emphasize the minimum access necessary to add approved items and prefer write-only access. The Calendar/Reminders rows have chevrons but are static cards, creating a false “tap for details” affordance.
- **Why it matters:** Zuvano’s differentiator is privacy and explicit control. “Your Data” can imply reading calendars/reminders, while a decorative disclosure indicator suggests a destination that does not exist. Both choices reduce confidence immediately before an OS permission prompt.
- **Recommended fix:** Use a specific headline such as “Allow Zuvano to Add Events” or “Allow Zuvano to Add Approved Items.” State exactly what the OS prompt grants, what Zuvano will not read, and show only the services required for the selected items. Remove the chevrons or make the rows open a concise, real explanation sheet.
- **Expected UX improvement:** Permission feels narrowly scoped, truthful, and intentional; users are more likely to understand why they are granting it.

#### H-03 — Home promises a screenshot “drop” path that the UI does not expose

- **Location:** `Zuvano/Zuvano/Features/Home/HomeView.swift:56-72`.
- **Severity:** High
- **Evidence:** The home card says “Paste a message or **drop a screenshot**,” but the visible input paths are Paste, a photo-picker-backed “Scan Screenshot” tile, manual text, and external Share Sheet. There is no displayed drag-and-drop target or `onDrop` behavior in this view.
- **Why it matters:** The first instruction must accurately teach the core loop. On iPhone, “drop” is an unfamiliar or unavailable instruction here; it makes the actual choice—select a screenshot—less obvious.
- **Recommended fix:** Change the copy to “Paste a message or choose a screenshot,” or add an actual drop target only if iPad/multiwindow support is in scope. Make the three input choices equally explicit in the opening hierarchy: Paste, Choose Screenshot, Type Text.
- **Expected UX improvement:** First-use comprehension improves and the promised action matches the control people can actually use.

#### H-04 — Review navigation offers two ambiguous exit paths and hides the action semantics

- **Location:** `Zuvano/Zuvano/Features/ActionReview/ActionReviewView.swift:36-49, 141-147`.
- **Severity:** High
- **Evidence:** The review header presents a circular chevron labelled “Back” and a text “Close.” Depending on draft state, one can finish and purge the conversation while the other raises a discard confirmation. The difference is only encoded in implementation behavior, not in the labels.
- **Why it matters:** “Close,” “Back,” “Done,” and “Discard” have distinct consequences in this product: leaving may preserve, remove, or complete an intake. The current pair is a high-risk cognitive trap in a control-heavy screen.
- **Recommended fix:** Use one clearly named exit per state: “Discard” (with confirmation) while pending items exist; “Done” only when all items are resolved; and a standard navigation back affordance only for pushed destinations. Avoid showing both a chevron and a close control for the same lifecycle decision.
- **Expected UX improvement:** Users can predict whether their review is retained, completed, or destroyed without trial and error.

#### H-05 — The primary review action bypasses a final, legible confirmation summary

- **Location:** `ActionReviewView.swift:86-109`; `FoundItemCard.swift:55-83`.
- **Severity:** High
- **Evidence:** “Add N Items” immediately starts the batch execution for all valid pending drafts. Individual inclusion is represented only by the compact check icon; the CTA does not state its mixed destination composition (for example, “Add 1 event and 2 reminders”) or surface warnings/approximate times in the final action area.
- **Why it matters:** The feature specification permits batch confirmation of selected drafts, but the review principle requires that ambiguity and the exact proposal remain visible before the user confirms. A count alone does not communicate what or where will be created.
- **Recommended fix:** Replace the generic CTA with a concrete summary, e.g. “Add 1 Event + 2 Reminders,” and show a compact confirmation sheet when the selection includes multiple destinations, approximate times, or unresolved-but-valid details. Keep the one-tap path for a single unambiguous draft.
- **Expected UX improvement:** The final action becomes an informed approval, not an operation users must trust they configured correctly.

#### H-06 — The source-text route is labelled as a sheet but behaves as a nested push and duplicates navigation chrome

- **Location:** `Zuvano/Zuvano/Features/ActionReview/SourceTextSheet.swift:1-42`; routes in `ZuvanoRoute.swift:4-11`.
- **Severity:** High
- **Evidence:** The type/comment names this a “Sheet,” but it is pushed through `NavigationStack`; it then draws a custom back button plus a bottom “Done” button. The edit screen reaches it from its Details tab, introducing several nested custom-chrome surfaces.
- **Why it matters:** Source text is contextual inspection, not a new branch of the creation flow. The app’s repeated replacement of system navigation with custom circular chrome makes navigation depth and dismissal semantics harder to learn.
- **Recommended fix:** Present source text as a true, medium/large sheet from either detail or editor, with one `Done` dismissal affordance and selectable content. Alternatively retain push navigation and use the system navigation title/back behavior—never both.
- **Expected UX improvement:** The user can check evidence and return to editing without losing sense of place or seeing redundant escape controls.

### Medium

#### M-01 — The bespoke discard overlay is visually close to an alert but lacks the system’s focus and behavior guarantees

- **Location:** `Zuvano/Zuvano/DesignSystem/ZuvanoDiscardConversationConfirmation.swift:3-91`.
- **Severity:** Medium — VoiceOver focus verification required
- **Evidence:** The app reimplements an alert using an overlay, a fixed 270 pt card, and `.isModal` trait. Unlike `alert`/`confirmationDialog`, the implementation does not explicitly move accessibility focus to the title or prevent the underlying view from being traversed beyond the modal trait.
- **Why it matters:** Destructive dismissal is one place where native behaviors are valuable. The custom component also creates a second, slightly different confirmation language beside the system confirmation dialogs used elsewhere.
- **Recommended fix:** Use SwiftUI `confirmationDialog` or `alert` for discard decisions consistently. If the custom visual is retained, make the underlying content inaccessible while presented, explicitly move VoiceOver focus to the title, test Switch Control/Voice Control, and support extra-large text rather than fixed width.
- **Expected UX improvement:** Destructive choices become consistent, safely contained, and easier to use with assistive technology.

#### M-02 — The design system is visually consistent but not yet a complete semantic token system

- **Location:** `Zuvano/Zuvano/DesignSystem/ZuvanoColors.swift:4-60`, `ZuvanoTypography.swift:3-46`, and numerous feature-local `.font(.body/.title/.caption)` calls.
- **Severity:** Medium
- **Evidence:** Surfaces are tokenized, but role-based tokens stop short of semantic states and typography. Views mix `Color.primary`, UIKit system colors, custom RGB colors, and direct `.font` values. There are no named tokens for disabled foreground/surface, selected state, card-list row state, focus, or accessibility/high-contrast variants.
- **Why it matters:** The palette currently “looks consistent” largely through convention. Mixed ad hoc values make it easy for a future screen to drift in dark mode, increased contrast, or different states.
- **Recommended fix:** Define a small semantic token layer: `surfaceCanvas`, `surfaceRaised`, `contentPrimary`, `contentSecondary`, `contentDisabled`, `actionPrimary`, `actionSelection`, `statusSuccess/Warning/Error`; plus named text styles for screen title, section title, body, metadata, action label. Include light/dark/increased-contrast behavior and document allowed component combinations.
- **Expected UX improvement:** New views inherit the product’s visual language reliably, and accessibility/color changes become predictable rather than screen-by-screen work.

#### M-03 — Home’s hierarchy hides the product’s most useful choice behind a low-emphasis paste card

- **Location:** `Zuvano/Zuvano/Features/Home/HomeView.swift:33-177`.
- **Severity:** Medium — visual verification required
- **Evidence:** The opening view gives a large card to a descriptive sentence but places the single Paste action small and trailing, then places screenshot/text paths in matching colorful tiles below. It has no short “what happens next” proof point or brief example of the output.
- **Why it matters:** Pasting is likely the fastest core use case, but the landing hierarchy makes it look secondary to decoration and makes the product’s review-before-create value less immediate.
- **Recommended fix:** Give the fastest, highest-frequency input a full-width primary action (“Paste Conversation”) with an adjacent/secondary “Choose Screenshot.” Keep “Type Text” tertiary. Add one restrained line under the actions: “Review every suggestion before anything is added.”
- **Expected UX improvement:** The home screen teaches both the fastest start and the trust contract in one scan.

#### M-04 — Failure copy provides generic possible causes even when the app knows the failed stage

- **Location:** `Zuvano/Zuvano/Features/PipelineFailure/PipelineFailureView.swift:22-59, 77-130`.
- **Severity:** Medium
- **Evidence:** The title and primary description vary by stage, but the third message is always “This might be due to an unclear image, unsupported format, or transcription error,” including understanding/draft-generation failures where image clarity/format may not be relevant.
- **Why it matters:** Recovery is a core MVP promise. Generic possible causes can send people toward the wrong corrective action and makes an otherwise thoughtful stage-specific retry look less trustworthy.
- **Recommended fix:** Make diagnosis and next step match each failure: screenshot extraction → use a clearer/full screenshot or enter text; understanding unavailable → retry on-device understanding later or revise text; draft generation → retry without reimporting. State explicitly what was kept for retry.
- **Expected UX improvement:** Errors teach a concrete recovery path and reinforce that the conversation has not been lost.

#### M-05 — Long processing animation competes with the system’s established progress affordances

- **Location:** `Zuvano/Zuvano/Features/Processing/ProcessingView.swift:15-115`; `ZuvanoProcessingOrb.swift:30-190`.
- **Severity:** Medium — visual verification required
- **Evidence:** Entry uses staggered spring/opacity motion; the custom badge continuously “breathes”; source lines continuously animate; processing phase updates animate separately. Reduced Motion is respected, which is good, but the concentration of custom movement can make an ordinary short processing task feel longer.
- **Why it matters:** Apple advises that frequent app interactions should not impose unnecessary motion. The excellent textual phases already communicate status.
- **Recommended fix:** Retain the phase list and one subtle active-state cue. Remove or shorten the repeating line animation, eliminate the staged entrance after the first use, and use a standard `ProgressView` alongside the active phase for lengthy work. Keep the current cancel/discard path.
- **Expected UX improvement:** The screen feels faster, calmer, and more native while preserving the product’s thoughtful transparency.

#### M-06 — Recent-history management uses a destructive menu without a confirmation summary for bulk clearing

- **Location:** `Zuvano/Zuvano/Features/Recent/RecentActionItemsView.swift:110-139`.
- **Severity:** Medium
- **Evidence:** “Clear Recents” opens destructive range choices that call `store.clear(range)` directly; single-item deletion gets a confirmation dialog but bulk clearing does not. The visual treatment also makes the clear control a prominent outlined pill even on a screen intended primarily for browsing history.
- **Why it matters:** The action removes user-visible history, and its impact can be much larger than deleting one item. The inconsistent confirmation policy is surprising.
- **Recommended fix:** Show a confirmation dialog after a range is selected with the exact affected count/range and “Clear N Actions.” De-emphasize the control into a toolbar overflow menu; keep the destructive role and disabled state.
- **Expected UX improvement:** History cleanup remains available without creating an accidental data-loss trap.

#### M-07 — Settings sends both permission rows to the same generic OS Settings destination

- **Location:** `Zuvano/Zuvano/Features/Settings/SettingsView.swift:17-32, 50-83`.
- **Severity:** Medium
- **Evidence:** Calendar and Reminders rows are independently styled and report separate state, but both invoke a single `onOpenSystemSettings` callback. The UI implies granular service-level management that the destination does not provide.
- **Why it matters:** A person who taps “Calendar Access” expects to repair Calendar access, not search through a generic app-settings screen; the affordance and result need to match.
- **Recommended fix:** Add concise per-row guidance before opening Settings (“In Settings, allow Calendar access for Zuvano”), or use a single “Open Zuvano Settings” CTA beneath the status list. Refresh the labels when returning, as the implementation already does.
- **Expected UX improvement:** The screen sets correct expectations and reduces permission-recovery abandonment.

#### M-08 — Map preview is decorative, inaccessible, and not actionable

- **Location:** `Zuvano/Zuvano/Features/ActionReview/ActionDetailView.swift:81-120`.
- **Severity:** Medium
- **Evidence:** A resolved location displays a 130 pt, noninteractive `Map` marked `accessibilityHidden(true)`. A map conveys place visually but does not tell VoiceOver users what was resolved, and sighted users cannot inspect/open the location.
- **Why it matters:** Location is decision-critical context for an event. A static mini-map adds visual weight without a corresponding user capability.
- **Recommended fix:** Either remove it and show an accessible resolved address/“Open in Maps” action, or make it interactive with a labelled Maps link and a text alternative. Do not silently geocode content unless the user understands the local/device behavior.
- **Expected UX improvement:** The map becomes useful evidence rather than ornamental uncertainty, and all users receive comparable location information.

#### M-09 — Global errors default to a passive “OK,” even when a recovery action is known

- **Location:** `Zuvano/Zuvano/Features/App/RootView.swift:49-62`; alert setup in `AppFlowCoordinator.swift:132-166, 378-379, 686-687`.
- **Severity:** Medium
- **Evidence:** Every coordinator alert is rendered with an “OK” cancel button, including share/paste/import/save errors. Some messages tell the user to try again but do not provide the contextual recovery control inside the feedback.
- **Why it matters:** Alerts interrupt. If they are used, Apple recommends that they communicate critical, actionable information. “OK” shifts the recovery work back to the user and can strand them after a failed share or save.
- **Recommended fix:** Reserve alerts for irrecoverable or permission-critical cases. Otherwise show an inline banner near the affected input/action with “Try Again,” “Enter Text,” or “Choose Another Screenshot,” and retain the state needed to retry.
- **Expected UX improvement:** Failure feedback becomes a path forward instead of a dead-end acknowledgment.

### Low

#### L-01 — “Edit Individually” is underspecified and begins with only the first valid item

- **Location:** `Zuvano/Zuvano/Features/ActionReview/ActionReviewView.swift:93-100, 116-118`.
- **Severity:** Low
- **Evidence:** The secondary action routes to `firstIncludableID`; people can also tap any card, but the label does not say that the button opens only the first eligible draft.
- **Recommended fix:** Remove this redundant shortcut and rely on tappable rows, or label it “Edit First Item” with a next/previous control in detail.
- **Expected UX improvement:** Less ambiguity and one fewer competing action in the review footer.

#### L-02 — “Previous Actions” has a serviceable but weak empty state

- **Location:** `Zuvano/Zuvano/Features/Recent/RecentActionItemsView.swift:17-25`.
- **Severity:** Low
- **Evidence:** The empty state is only “Nothing here yet.” with no explanation or route back to the core action.
- **Recommended fix:** Use a compact empty state: “Actions you add will appear here.” plus a “Create from a conversation” link back to Home if the navigation model allows it.
- **Expected UX improvement:** The empty page has purpose and teaches the retention model.

#### L-03 — Excessive card/rounded-rectangle treatment risks a generated-template feel

- **Location:** shared `ZuvanoCardModifier`, `ZuvanoIconTile`, custom segmented control, processing illustration, permission illustration, Home tiles, and settings rows.
- **Severity:** Low — design judgment
- **Evidence:** Nearly every unit receives a 14–24 pt rounded surface, border, and often shadow. The warm-paper canvas and periwinkle logo give the app a real visual world, but the repeated “soft card + tinted icon tile + capsule” pattern can flatten hierarchy because everything is elevated.
- **Recommended fix:** Reserve elevated cards for reviewable proposals and actionable configuration. Let passive explanatory copy, history rows, and process stages live on the canvas or a grouped list surface. Keep one signature visual—the processing illustration or the on-device trust marker—rather than giving every block equal decoration.
- **Expected UX improvement:** More visual breathing room and a clearer sense of what is interactive, important, or merely informative.

## What is working and should be retained

- **The core narrative is legible.** Processing explicitly names “Reading,” “Understanding,” and “Preparing suggestions,” rather than presenting opaque AI loading. This aligns tightly with the product’s human-in-the-loop thesis.
- **The app generally preserves user agency.** Per-draft detail/edit/retry routes, explicit failure states, and discard confirmations are a solid foundation for a sensitive automation product.
- **Privacy is present in the interface.** The home and processing screens state on-device handling rather than burying it in settings. Keep this, but tighten claims as noted in H-02.
- **The system component choices are mostly sound.** `PhotosPicker`, native `UIPasteControl`, `TextEditor`, `DatePicker`, `Picker`, `confirmationDialog` in several places, and semantic SF Symbols reduce custom interaction debt.
- **Motion accessibility has been considered.** Processing and discard transitions observe Reduce Motion; adaptive backgrounds respond to Reduce Transparency/increased contrast. Extend that discipline to all overlay, color, and Dynamic Type cases.
- **Visual language has a base.** Warm canvas, adaptive cards, grouped spacing, and event/reminder/icon semantics are more cohesive than a stock settings-style app. The answer is selective restraint, not discarding the system.

## Prioritized implementation roadmap

### 1. Fix commitment accessibility and trust (P0)

1. Replace the review-card include/exclude affordance with a 44 × 44 pt, visible, labelled, stateful control; test VoiceOver, Voice Control, Switch Control, and one-handed tapping.
2. Redesign batch confirmation to name the selected destinations/items and call out approximate or incomplete items before the EventKit request.
3. Rewrite the permission pre-prompt around write-only, selected-service access; remove fake chevrons or provide a real detail destination.
4. Consolidate review exits into explicit, consequence-based actions.

**Acceptance:** A user can state exactly which drafts will be created, where they will be created, what permission is being requested, and what happens if they leave the screen.

### 2. Make every route robust at accessibility sizes (P0)

1. Add SwiftUI previews at standard, dark, increased-contrast, Reduce Transparency, Reduce Motion, and `.accessibility5` for Home, Review, Detail, Edit, Permission, Failure, Recents, Settings, and Source Text.
2. Replace fixed-height/one-line layouts with adaptive alternatives; enforce 44 pt interactive targets for chrome and menus.
3. Add UI tests for the review selection control, empty/validation/failed/executed states, and all destructive confirmations.

**Acceptance:** No clipped critical title, date, validation message, or interactive target on the smallest supported iPhone at the largest system text size.

### 3. Clarify intake and recovery language (P1)

1. Correct Home’s “drop a screenshot” claim and elevate the fastest input action.
2. Make stage-specific errors diagnose the failed stage and expose the relevant recovery action inline.
3. Replace generic “OK” alerts with contextual actions where recovery is available.

**Acceptance:** Every first-run and failure message describes an action the user can actually take from that screen.

### 4. Simplify navigation and secondary surfaces (P1)

1. Make Source Text a real sheet or a conventional push, not both navigation idioms.
2. Replace the custom discard overlay with a system dialog, or fully harden it for modal accessibility.
3. Remove or clarify “Edit Individually,” and reduce redundant back/close/done controls.

**Acceptance:** Each temporary view has one clear dismissal model, and every destructive action is consistently confirmed.

### 5. Refine the visual system and polish (P2)

1. Formalize color/type/state tokens and use them throughout feature views.
2. Reduce repeated elevated-card treatments; reserve the strongest treatment for draft review and high-priority actions.
3. Make the location preview useful and accessible, or remove it.
4. Add a bulk-clear confirmation and improve the Recents empty state.
5. Trim processing ornamentation to one purposeful motion cue.

**Acceptance:** The UI has stronger information hierarchy, fewer competing surfaces, and one memorable visual signature without sacrificing native iOS familiarity.

## Required visual-validation pass after the simulator is restored

Run this before considering the roadmap complete:

1. Inspect every route above on an iPhone SE-class width and a current Pro Max width in light/dark mode.
2. Repeat Home, Review (1/3/10 drafts), Detail, Edit, Permission, Failure, Recents, and Settings at `.accessibility5`, increased contrast, Reduce Transparency, and Reduce Motion.
3. Test the exact paths: paste text; screenshot import; share text/image; no actionable result; OCR failure; understanding/draft failure; missing required date; approximate date; denied Calendar; denied Reminders; one/mixed/many selected drafts; execution success/failure/retry; delete one recent item; clear each range.
4. Audit the VoiceOver rotor/focus order and labels, then Voice Control and Switch Control, especially review selection, custom confirmation, custom chrome, system paste, date/type controls, and all bottom actions.
5. Capture screenshots and contrast measurements from the actual rendered dynamic colors before filing color-contrast defects. No contrast failure is asserted in this report without that measurement.
