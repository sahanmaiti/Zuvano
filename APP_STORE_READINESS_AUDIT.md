# Zuvano: App Store Release Readiness Audit

- **Audit date:** 2026-12-21.
- **Commit:** `3da55c6` on `main`, clean working tree.
- **Toolchain:** Xcode 27.2 (27B52), iOS 27.2 SDK.
- **Scope:** the `Zuvano` app, the `ZuvanoShare` extension, and the project, release and App Store Connect (ASC) readiness.
- **Method:** I ran builds, tests, the static analyzer and archives, read the code, checked the live URLs and compared against Apple documentation.
- **Audit pass (2026-12-21):** no changes were made to code, configuration or App Store Connect.
- **Remediation pass (2026-12-22, approved):** fixed P0-1 and P0-3 in the repo. See §0. No business logic, UI, website, developer account or App Store Connect changes.

## 0. Remediation update (2026-12-22)

| Item | Status | Change | Evidence |
|---|---|---|---|
| P0-1: extension signing config | **Fixed** | `project.pbxproj`: the `ZuvanoShare` Debug and Release configurations gain `DEVELOPMENT_TEAM = X7MF3C43X6` and `"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "Apple Development"` (same as the app target). Kept unchanged: `CODE_SIGN_STYLE = Automatic`, the bundle ID `com.zuvano.app.ZuvanoShare`, the entitlements file (App Group `group.com.zuvano.app`, same as the app) and the deployment target. | `-showBuildSettings -sdk iphoneos` now gives identical signing for both targets (team, `Apple Development`, Automatic, each with its own entitlements). The signed archive no longer reports the "requires signing with a development certificate" error. |
| P0-3: privacy policy URL | **Fixed in app** | `AppInfo.plist` `ZuvanoPrivacyPolicyURL` → `/privacy-policy`. Then, at your request, all four site URLs (website, privacy, terms, support) moved from `zuvano.sahanmaiti.workers.dev` to `https://zuvano.pages.dev`. `PrivacyComplianceTests` expectations updated to match. The audit's original 404 and 200 checks were against the old workers.dev host. | The built archive's Info.plist contains `/privacy-policy`. `/privacy-policy` returned 200 at the start of this pass. A later recheck of every URL failed with curl exit 35 for all hosts, **including apple.com**, so the machine had lost network access. The app now uses the exact canonical addresses you gave (trailing slash, no redirect): `https://zuvano.pages.dev/`, `/privacy-policy/`, `/terms/` and `/support/`. Verified 2026-12-22 with `curl`: all return 200, as does `/contact/`. `/privacy` (no `-policy`) still returns 404, so use `…/privacy-policy/` in App Store Connect. |
| P0-2: signing and provisioning | **Fixed 2026-12-22** | Both targets' Release configs use manual signing with their App Store profiles. Debug stays automatic. | A plain `xcodebuild archive` and a local App Store export both succeed (see "P0-2 recheck"). |
| Release build | Passes | — | Unsigned Release archive (`CODE_SIGNING_ALLOWED=NO`): **ARCHIVE SUCCEEDED**, 0 compiler warnings. |
| Tests | Pass | — | `ZuvanoTests`: 186 total, 185 passed, 0 failed, 1 skipped (the opt-in native EventKit test). The UI tests were not rerun because no UI or flow code changed. The last full run (2026-12-21) was 197 / 196 / 1. |
| P1-1: share open mechanism | **Implemented 2026-12-22** (§P1-1, "Implementation") | The extension no longer drives `UIApplication`. The app imports shares on activation and asks before replacing an open review. | Unit tests, simulator run, Release archive and UI tests. Real share sheet run on the simulator. Not tried on a device. |

### P0-2 recheck (2026-12-22, evening)

- **Now in place:** an *Apple Distribution* certificate for `X7MF3C43X6`, plus the profiles "Zuvano AppStore Distribution" and "ZuvanoShare AppStore Distribution". Both have the right bundle ID, team and `group.com.zuvano.app`, and expire 2027-12-22.
- **Project gap, now fixed:** the app's Release configuration had been switched to manual signing with its profile, but `ZuvanoShare` Release was still automatic, so the archive failed with `No profiles for 'com.zuvano.app.ZuvanoShare' were found`. `ZuvanoShare` Release now mirrors the app.
- **Result:** a plain Release archive (no overrides, no `-allowProvisioningUpdates`) gives ARCHIVE SUCCEEDED with 0 compiler warnings, and a local `app-store-connect` export gives EXPORT SUCCEEDED (not uploaded). Both bundles pass `codesign --verify --strict`. The exported entitlements were inspected on an identically signed build: App Group present, `get-task-allow = false`.
- **Not checked:** the App Store Connect app record, and Apple's server-side validation of the IPA.

### Manual steps to clear P0-2 (original; the certificate and profiles are done)

1. Xcode › Settings › Accounts: sign in with the Apple ID for team **X7MF3C43X6**. The account role must be allowed to create certificates (Account Holder or Admin).
2. Open `Zuvano.xcodeproj`. Under Signing & Capabilities, check both targets **Zuvano** and **ZuvanoShare**:
   - Team: X7MF3C43X6.
   - "Automatically manage signing" is on.
   - App Groups shows `group.com.zuvano.app` checked.

   Xcode will then register the App IDs `com.zuvano.app` and `com.zuvano.app.ZuvanoShare` and the App Group, and create development profiles. **This changes your developer account.**
3. In the developer portal (Certificates, IDs & Profiles), confirm that both App IDs have the App Groups capability with `group.com.zuvano.app`.
4. In App Store Connect, create the app record for `com.zuvano.app`. Use `https://zuvano.pages.dev/privacy-policy/` for the Privacy Policy URL and `https://zuvano.pages.dev/support/` for the Support URL.
5. Product › Archive in Xcode, then Distribute App › App Store Connect. Xcode creates the Apple Distribution certificate and the App Store profiles if they're missing.
6. Optional CLI check after step 2: `xcodebuild archive -scheme Zuvano -configuration Release -destination 'generic/platform=iOS' -archivePath /tmp/Zuvano.xcarchive` should succeed without `-allowProvisioningUpdates`.

## Verdict: CONDITIONAL GO (updated 2026-12-22)

On 2026-12-21, three P0 items blocked a TestFlight upload or a review submission:

- The share extension couldn't be code-signed for a device. **Fixed 2026-12-22.**
- This Mac has no provisioning profiles or App Store signing identity for the project's team. **Fixed 2026-12-22.**
- The in-app Privacy Policy link returned HTTP 404. **Fixed in app on 2026-12-22.**

**All three are fixed, so the verdict is CONDITIONAL GO.** The conditions are:

- Confirm the new share flow on a real iPhone in a TestFlight build (P1-1, implemented; works on the simulator).
- Verify on iOS 26, the declared minimum (P1-2).
- Do one TestFlight pass on a real iPhone that has Apple Intelligence (P1-3).

The code base itself is in good shape:

- The unsigned Release archive builds with 0 warnings.
- The analyzer is clean.
- Tests: 196 of 197 pass, 1 is an opt-in skip, 0 fail.
- No network code, no third-party dependencies, no analytics or tracking, no secrets.
- Both bundles carry correct privacy manifests.

---

## 1. Evidence: what was run

| Check | Command or source | Result |
|---|---|---|
| Unsigned Release archive (generic iOS device) | `xcodebuild archive -configuration Release -destination generic/platform=iOS CODE_SIGNING_ALLOWED=NO` | **ARCHIVE SUCCEEDED.** 0 compiler warnings (only `appintentsmetadataprocessor` "no AppIntents dependency" notices). dSYMs for the app and the appex. App size 5.8 MB. |
| Signed Release archive (local signing only, no `-allowProvisioningUpdates`) | Same command without `CODE_SIGNING_ALLOWED=NO` | **FAILED (exit 65).** See P0-1 and P0-2. |
| Full test suite | `xcodebuild test` on iPhone 17, iOS 27.2, `-parallel-testing-enabled NO`, after `simctl uninstall` | **TEST SUCCEEDED.** 197 total, 196 passed, 0 failed, 1 skipped. |
| Skipped test | `NativeEventKitReliabilityTests.nativeCommitAcrossInterruptedDraftRecovery` | Opt-in. It runs only with `ZUVANO_NATIVE_SIM_TEST=1`. It was not run. |
| Static analysis | `xcodebuild analyze -configuration Release` (Simulator) | **ANALYZE SUCCEEDED**, 0 issues. |
| Built Info.plist (app and appex) | `plutil -p` on the archive | Versions match (1.0 / 1 in both). MinimumOSVersion 26.0. iPhone only (`UIDeviceFamily` [1]). `arm64`. Calendar and Reminders full-access strings present. `UILaunchScreen` present. |
| Privacy manifests | `PrivacyInfo.xcprivacy` in both bundles | Present in both built bundles. Details in §5. |
| App icon | `sips` on the 1024 px PNGs | 1024×1024, no alpha. Light, dark and tinted variants. |
| Hosted legal and support URLs | `curl -L` | `/` 200, **`/privacy` 404**, `/privacy-policy` 200, `/terms` 200 (after a redirect), `/support` 200 (after a redirect). |
| iPad compatibility mode | Debug build installed on iPad Pro 11" (M5), iPadOS 27.2 simulator | Launches and renders. Window controls overlap the wordmark (P2-1). |
| Signing assets on this Mac | `security find-identity`, Provisioning Profiles folder | Team `X7MF3C43X6` has only *Developer ID Application* certificates. No profiles. |
| Secrets scan | `git grep` for key, token and secret patterns, plus a check of tracked file names | Nothing found. |
| Apple documentation | developer.apple.com: review guidelines, NSExtensionContext, required-reason API, Foundation Models, ITSAppUsesNonExemptEncryption, age-rating news | Fetched 2026-12-21. Quoted where used below. |

---

## 2. Findings

Each finding is labeled with one of:

- **Confirmed:** reproduced, or proven by build or tool output.
- **Code-confirmed:** proven by reading the code, but not reproduced at runtime.
- **Suspected:** a plausible risk I could not reproduce.

### P0: blocks TestFlight or submission

#### P0-1 · The share extension target has no development team and signs ad hoc on device. Confirmed. **Fixed 2026-12-22 (§0).**

- **Where:** `Zuvano.xcodeproj/project.pbxproj`, the `ZuvanoShare` Debug and Release configurations (around lines 672–730). `DEVELOPMENT_TEAM` is missing, and `CODE_SIGN_IDENTITY = "-"` has no `[sdk=iphoneos*]` override. The app target has both (`X7MF3C43X6`, `Apple Development`).
- **Evidence:** `xcodebuild -showBuildSettings -target ZuvanoShare -sdk iphoneos` prints `CODE_SIGN_IDENTITY = -` and no `DEVELOPMENT_TEAM`. The signed archive fails with:
  `"ZuvanoShare" has entitlements that require signing with a development certificate. Enable development signing in the Signing & Capabilities editor.`
- **Repro:** run `xcodebuild archive -scheme Zuvano -configuration Release -destination 'generic/platform=iOS'`.
- **Impact:** no device build, archive or TestFlight upload is possible while the extension (with its App Group entitlement) is embedded.
- **Fix:** in Signing & Capabilities for `ZuvanoShare`, pick team `X7MF3C43X6` with automatic signing. Complexity: trivial. **This is a signing change, so it needs your approval.**

#### P0-2 · No App Store signing assets for team X7MF3C43X6 on this Mac. Confirmed (local); account state unverified. **Fixed 2026-12-22 (§0).**

- **Evidence:**
  - The signed archive also fails with `No profiles for 'com.zuvano.app' were found`.
  - The keychain has only *Developer ID Application* certificates for `X7MF3C43X6`. The *Apple Development* certificates belong to a different team.
  - There are no provisioning profiles.
- **Impact:** an archive can't be signed or uploaded until Xcode creates the development and distribution certificates and profiles for `com.zuvano.app` and `com.zuvano.app.ZuvanoShare`.
- **Unknown:** whether the App IDs and the App Group `group.com.zuvano.app` are registered in the developer account.
- **Fix:**
  1. Sign in under Xcode › Settings › Accounts.
  2. Archive from Xcode (or pass `-allowProvisioningUpdates`) so automatic signing registers the IDs, the App Group and the profiles.
  3. Distribute with *App Store Connect*.
- Complexity: low. **Changes your developer account, so it's yours to do.**

#### P0-3 · The in-app Privacy Policy link is a 404. Confirmed. **Fixed in app 2026-12-22 (§0).** The website redirect (option a) is still a good idea for any old builds.

- **Where:** `Zuvano/Zuvano/AppInfo.plist` set `ZuvanoPrivacyPolicyURL = https://zuvano.sahanmaiti.workers.dev/privacy` at audit time (now `https://zuvano.pages.dev/privacy-policy`). Settings › About shows it through `ZuvanoExternalLinks`.
- **Evidence:** `curl -L …/privacy` returns `404`, and `…/privacy/` also returns `404`. The policy is live at `…/privacy-policy/` (200), and the site's own nav links to `/privacy-policy`.
- **Repro:** in Settings › About, tap Privacy Policy. The browser shows "not found".
- **Rule:** Guideline 5.1.1(i): "All apps must include a link to their privacy policy in the App Store Connect metadata field and within the app in an easily accessible manner." A dead link is a common rejection.
- **Fix, either one:**
  - **(a) Recommended:** add a `/privacy` → `/privacy-policy` redirect on the website. No app change is needed, and it protects any build already handed out.
  - **(b)** Change the plist value to `/privacy-policy`. **This is an Info.plist change, so it needs your approval.**
  - Use `/privacy-policy` in the ASC Privacy Policy URL field either way.
- Complexity: trivial.

### P1: high risk; fix or explicitly accept before submission

#### P1-1 · The share extension opens Zuvano through an unsupported path. Code-confirmed; App Review outcome and device behavior unverified.

- **Where:** `ZuvanoShare/ShareViewController.swift:79-120`. `applicationFromResponderChain()` walks the responder chain to the `UIApplication` instance and calls `open(_:options:completionHandler:)` with `zuvano://handoff/<uuid>`.
- **Apple's position:**
  - `NSExtensionContext.open(_:completionHandler:)` docs: "In iOS, the Today and iMessage app extension points support this method." The share extension point is not listed.
  - Guideline 4.4: "Apps hosting or containing extensions must comply with the App Extension Programming Guide."
  - Guideline 2.5.1: "public APIs".
- The code calls no private API, but this is a workaround for a platform restriction. Many shipping apps use it. The risks:
  - It can be rejected.
  - It can stop working in an iOS update, as similar `openURL:` workarounds did in iOS 18.
- **What happens when it fails** (code-confirmed):
  - The extension shows "Couldn't open that share. Try pasting the text instead." But the payload is **kept**: `recoverOnLaunch()` (`AppFlowCoordinator.swift:85-95`) imports the newest pending handoff the next time Zuvano opens. The copy is wrong for that case.
  - Only the newest pending handoff is imported per launch. If two shares failed, the older one is imported on a *later* launch (within the 24 h `handoffMaxAge`). Because `startIntake` purges active intakes (P2-3), that can replace a review the user is in the middle of.
  - A 2-second timeout (`ShareViewController.swift:91-94`) may show the failure screen even when the app does open late.
- **Fix options:**
  - (a) Keep the mechanism, but change the failure copy to "Open Zuvano to review it". Import *all* pending handoffs, or drop the older ones, rather than one per launch.
  - (b) Also describe the behavior in the Review Notes.
  - (c) Long term: move to a supported pattern, such as completing in the extension with "Open Zuvano to review", or an App Intent or Shortcut-based handoff.
- Complexity: low for (a) and (b), medium for (c). **Changes to the share handoff need approval under the repo rules.**

##### Investigation (2026-12-22)

- **iOS 27.2 SDK headers:**
  - `UIApplication.sharedApplication` is `NS_EXTENSION_UNAVAILABLE_IOS("Use view controller based solutions where appropriate instead.")`. The current code avoids the compile-time block by finding the same object through the responder chain. That gets around the restriction; it doesn't satisfy it.
  - `NSExtensionContext.openURL:completionHandler:` is the only public "open" API for extensions. The header says "Asks the host to open a URL on the extension's behalf." Apple's documentation limits support to **Today and iMessage** extension points (quoted in P1-1). There is no newer public API in the 27.2 SDK (searched UIKit, Foundation, AppIntents and ExtensionFoundation) that lets a share extension open its containing app.
- **A second gap in the app** (code-confirmed): pending handoffs are imported only from `recoverOnLaunch()`, which `RootView.swift:107` calls once per cold launch. If Zuvano is suspended in the background when the open fails, the user returns to it and nothing appears until the app is relaunched.

##### Proposed compliant design (implemented 2026-12-22, see "Implementation" below)

This keeps the existing workflow (share → App Group handoff → review in Zuvano) and uses only documented behavior.

1. **Extension: stop driving `UIApplication`.**
   - Remove `applicationFromResponderChain()` and the 2-second timeout.
   - After `ShareHandoffWriter` succeeds, call `extensionContext.open(url)`. It's public API. On share extensions it's expected to return `false`; if it ever returns `true`, the current one-tap experience is kept for free.
   - On `false`, show the existing Opening card with new copy and a **Done** button that calls `completeRequest`. Suggested copy: "Ready in Zuvano. Open Zuvano to review your plans."
   - This is a small copy change on an existing screen, not a redesign.
2. **App: import pending handoffs whenever it becomes active**, not just on cold launch. Run the same `ingestHandoff` path on `scenePhase == .active` from `RootView`. All the parts already exist: `pendingTokens()`, `deleteStale()` and the consumed-token set.
3. **App: don't let a waiting share silently replace a review in progress.**
   - When a review has pending items, keep the newest handoff waiting and show a "New share waiting — review it now?" prompt (a native alert) instead of purging (see P2-3).
   - Drop older pending tokens once the newest is consumed. That removes the "old share appears on a later launch" case.
4. **Tests:**
   - A unit test for ingest-on-activate.
   - A unit test for "pending share while reviewing doesn't purge".
   - An extension-free UI test that writes a handoff into the App Group and foregrounds the app.
5. **Review Notes:** say that the share extension saves the item and Zuvano shows it the next time it's opened.

- **Trade-off:** the user taps the Zuvano icon (or the app switcher) after sharing, instead of Zuvano opening automatically. That's the supported UX that compliant share extensions use.
- **Rejected alternatives:**
  - Local notifications: these need a new notification permission and an Info.plist/permission-flow change.
  - Universal Links or `openURL` via `SFSafariViewController`: same restriction, plus a web dependency.
  - App Intents with `openAppWhenRun`: these run from Shortcuts or Siri, not from the share sheet, so they don't replace the extension.
- **Scope:** `ZuvanoShare/ShareViewController.swift`, `Features/App/RootView.swift` and `AppFlowCoordinator` (handoff ingest only), plus tests. Complexity: **medium** (about half a day, including tests).

##### Implementation (2026-12-22)

- **Extension** (`ZuvanoShare/ShareViewController.swift`): removed `applicationFromResponderChain()` and the `UIApplication.open` call. It now calls the public `extensionContext.open(url)`.
  - On `true` the sheet closes.
  - On `false`, or after 1.5 s with no callback, it shows "Ready in Zuvano / Open Zuvano to review your plans." with a **Done** button.
  - The 1.5 s fallback is a `shortcut:` comment in the code. Without it the sheet could sit on "Opening Zuvano…" if a host never calls back. It shows the benign ready card, never an error.
  - The failure card now says "Couldn't save that share" and shows only when writing the handoff fails. It used to also appear when the open failed, even though the share was saved.
- **App** (`AppFlowCoordinator`, `RootView`):
  - `importPendingHandoffs()` runs on launch (after session recovery) and on every `scenePhase` change to `.active`. It imports the newest pending share and deletes older ones.
  - If a review, processing run or failure screen is open, the share waits and a native alert asks "New share waiting. Reviewing it will replace the plans you have open." with **Later** and **Review it now**. **Later** keeps the file until it expires (24 h) and stops asking for this run.
  - A broken share no longer pushes the user out of an open review.
  - Cold launch now recovers the saved session first, then offers the share. Before, a pending share silently replaced it.
- **Tests:** 7 new unit tests in `ShareHandoffImportTests` (import on activate, not before recovery, newest wins and older are dropped, waits during a review, accept replaces, Later keeps, broken share keeps the review). `failedShareHandoffRecoversExistingIntake` now asserts the new contract: the share waits, and the review survives accepting a broken one.
- **Evidence:**
  - Unit tests: 193 total, 192 passed, 0 failed, 1 skipped (the opt-in EventKit test).
  - UI tests: 11 of 11 passed.
  - Unsigned Release archive: ARCHIVE SUCCEEDED, 0 compiler warnings.
  - Simulator run: a handoff file was written into the app-group container while Zuvano was in the background. Foregrounding it opened "Review plans" with no relaunch. A second file written while that review was open produced the "New share waiting" alert, and the review stayed untouched.
  - Real share sheet (iPhone 17 simulator, iOS 27.2, temporary UI test, since deleted): Photos › Share › Zuvano showed the "Ready in Zuvano" card, **Done** closed it, and opening Zuvano imported the photo. The photo had no text, so "Hard to read" was the correct result.
- **Not verified:**
  - What `extensionContext.open` returns from a share extension on iOS 26 or on a device. Both outcomes are handled.
  - VoiceOver on the new card and the alert.
  - No new UI test: an extension-free UI test would need a test-only launch hook or an entitled runner, which I judged more code than it was worth.
- **Review Notes text to paste into App Store Connect:** "The Share extension saves the shared text or image on the device. Zuvano shows it for review the next time it is opened. Nothing leaves the device, and nothing is added to Calendar or Reminders until the user confirms."
- **Approval needed** for: the share handoff (repo rule), the flow behavior change (P2-3 part) and the extension copy.

#### P1-2 · The declared minimum is iOS 26.0, but nothing has run on iOS 26. Confirmed.

- **Evidence:**
  - App and extension: `IPHONEOS_DEPLOYMENT_TARGET = 26.0`.
  - The only installed simulator runtimes are iOS 27.2.
  - `ZuvanoTests` and `ZuvanoUITests` set `IPHONEOS_DEPLOYMENT_TARGET = 27.0`, so the suite *cannot* run on iOS 26 as configured.
  - The code has OS-specific branches, for example `FoundationModelsUnderstandingEngine.swift:66`, where the context-limit detection checks `#available(iOS 27…)`.
- **Impact:** iOS 26 users get a code path that has never run. That includes Foundation Models behavior, which differs between OS versions. The compiler guarantees API availability, not behavior.
- **Fix:**
  - (a) Install the iOS 26 simulator runtime, lower the test targets to 26.0, and run the suite.
  - (b) Or raise the app's minimum to iOS 27.
- Complexity: low–medium. **(a) changes test target settings and (b) changes the deployment target, so both need approval.**

#### P1-3 · The core on-device paths have not run on hardware. Unverified.

Not exercised:

- Apple Intelligence (Foundation Models) quality and latency.
- Vision OCR on real screenshots.
- Share-extension memory and the app-opening behavior.
- EventKit against real iCloud and Exchange accounts.
- First-run permission prompts.

The simulator tests use mocks or the simulator's environment. You don't have an iPhone, so the realistic route is a **TestFlight internal build installed by a tester who has an Apple Intelligence-capable iPhone** (iPhone 15 Pro or later), plus one tester on a device without Apple Intelligence to exercise `FallbackUnderstandingEngine`. App Review uses real devices, often iPads (see P2-1).

### P2: should fix; moderate review or user risk

#### P2-1 · On iPad (compatibility mode), the window controls overlap the "Zuvano" wordmark. Confirmed (simulator).

- **Evidence:** iPad Pro 11" (M5), iPadOS 27.2. On the first Tour screen, the window controls draw over the first letters of the wordmark (`TourView.swift:137`). Screenshot: `/private/tmp/claude-501/s/532665563044/scratchpad/audit/ipad-launch.png`.
- **Footer copy:** it reads "Processed on this iPhone" on an iPad.
- **Rule:** Guideline 2.4.1: "iPhone apps should run on iPad whenever possible." App Review often tests iPhone-only apps on iPad.
- **Not checked:** the other screens on iPad. Only launch was checked.
- **Fix:**
  - Make the top bars respect the window-control safe region in compatibility mode. The exact API needs to be confirmed in the iPadOS 26+ layout docs.
  - Make the copy device-neutral ("Processed on this device") or idiom-aware.
- Complexity: low–medium.

#### P2-2 · Share extension memory use on large images. Suspected.

- **Where:** `ShareViewController.swift:153-161, 194`.
- **What happens:** images arrive as `Data`, a file URL read fully into memory, or a `UIImage` that is **re-encoded with `pngData()`**. A large photo shared as a `UIImage` holds the decoded bitmap plus a PNG encoding, which is often larger than the original JPEG or HEIC.
- **Limit:** extensions have a much lower, undocumented memory limit than apps. If they exceed it, iOS kills them silently.
- **Fix:** use `loadFileRepresentation` and copy the file. Avoid re-encoding to PNG (pass the original data, or use JPEG/HEIC).
- Complexity: low. Needs device verification.

#### P2-3 · A new share silently replaces a review in progress. Code-confirmed.

- **Where:** `AppFlowCoordinator.startIntake` → `purgeSupersededIntakes` (`AppFlowCoordinator.swift:174-178, 800-806`) discards every active intake.
- **Impact:** a user reviewing plans who shares another message loses unsaved drafts and edits with no prompt. Items already saved to Calendar or Reminders are unaffected.
- **Mitigation:** the public policy states the behavior ("until you finish, discard it, or start another import"), so it looks intentional.
- **Fix:** ask before replacing a review that has pending items.
- Complexity: medium. **This changes flow behavior, so it needs approval.**

#### P2-4 · New age-rating declarations are due 2027-01-12. ASC task.

- **Source:** Apple news, 2026-11-02: new content descriptors in App Store Connect from 2026-11-16, and "All apps must have these declarations completed by January 12, 2027."
- **For Zuvano:** answer the questionnaire. The expected result is 4+: no user-generated content, no web browsing, no chat with others, no dating content.
- Complexity: trivial.

### P3: low; polish and hardening

| ID | Finding | Evidence | Fix (complexity) |
|---|---|---|---|
| P3-1 | **Fixed 2026-12-22:** the key is set to `NO` after confirming no crypto, security or network framework in the source or linked in either binary. Original finding: **the export compliance key is missing.** ASC will ask the encryption questionnaire on every upload. TestFlight builds stay in "Missing Compliance" until it's answered. | No `ITSAppUsesNonExemptEncryption` in the built Info.plist. Apple: "App Store Connect walks you through an export compliance questionnaire every time you upload." The app has no custom crypto; MapKit uses system HTTPS. | Add `ITSAppUsesNonExemptEncryption = NO` (trivial; **Info.plist change, needs approval**), or answer in ASC each time. |
| P3-2 | **A SwiftData store failure crashes on every launch.** | `ZuvanoApp.swift:13` calls `fatalError`. No `VersionedSchema` or migration plan. | The store holds only in-flight review data and is excluded from backup, so deleting and recreating it on failure is safe. Add a migration plan before the first schema change (low). |
| P3-3 | **Any `zuvano://` URL that isn't a valid handoff closes an open review.** | `handleHandoffURL` → `showShareHandoffFailure` sets `flow = .home` (`AppFlowCoordinator.swift:97-101, 133-138`), and `RootView` clears the path. The review is restored on the next cold launch. The token is validated as a UUID, so there is no path traversal. | Only reset the flow when no review is active (low). |
| P3-4 | **The app may create a calendar or list called "Zuvano" without saying so.** | `EventKitCalendarResolution.fallbackCalendarTitle`, `DraftExecutionService.swift:197-210`, when no writable default exists. Not mentioned in the policy or the permission strings. | Add one sentence to the privacy policy or support page (trivial). |
| P3-5 | **The public privacy policy contains internal QA wording.** | "A backup restore was not tested." and "The version reviewed here does not show…" | Edit the copy (trivial). |
| P3-6 | **The share extension bundles an unused storyboard.** | `ZuvanoShare/Base.lproj/MainInterface.storyboard` is compiled into the appex, but Info.plist uses `NSExtensionPrincipalClass`. | Remove it (trivial). |
| P3-7 | **Some decorative icons use fixed point sizes.** | For example `SettingsPages.swift:122`, `.font(.system(size: 19))`. They don't scale with Dynamic Type. Text does scale. | Use `relativeTo:` or `@ScaledMetric` (low). |
| P3-8 | **Contrast is left out of the automated accessibility audits.** | Every `performAccessibilityAudit` call removes `.contrast`. The reason is documented in `MotionFlowTests.swift:50-52` (measured 6.8:1 and 5.9:1). The rest of each audit passes. | Informational. Do a manual Accessibility Inspector contrast pass on Night frames (low). |
| P3-9 | **The support email in the app bundle is a personal Gmail address.** | `AppInfo.plist` `ZuvanoSupportEmail`. It is visible in the app and the binary. | Consider a dedicated support address (trivial). |

---

## 3. Verified as correct (no action)

- **Network and privacy:**
  - No `URLSession`, sockets or web views.
  - The only off-device traffic is user-initiated (Show map through MapKit, and opening external links).
  - No third-party packages. No analytics or crash SDKs.
  - SwiftData uses `cloudKitDatabase: .none`, and the store is excluded from backup.
  - `Logger` calls carry privacy annotations, and no conversation content is logged.
  - The in-app privacy copy (`SettingsPrivacyView`) matches the hosted policy and the code.
- **Permissions:**
  - Calendar and Reminders full access is requested only at save time, with clear purpose strings.
  - Write-only calendar access isn't used because destination selection needs calendar metadata. This is documented in code.
  - Photos uses `PhotosPicker` and the clipboard uses `UIPasteControl`, so neither needs a permission prompt.
  - No location permission.
- **AI:**
  - Foundation Models is gated on `SystemLanguageModel.default.availability` and locale support. It falls back to the on-device `FallbackUnderstandingEngine` and never fabricates.
  - Prompt instructions treat content as data.
  - The use (extracting scheduling intent) is within Apple's *Acceptable Use Requirements for the Foundation Models framework*.
  - The review guidelines have no generative-AI rule that applies. The 5.1.2(i) third-party-AI disclosure doesn't apply, because no data goes to third parties.
- **User confirmation:** nothing is written to EventKit without explicit confirmation. Writes are serialized (`serializedCreateOperation`, execution claims), and unknown-outcome writes are not auto-retried (`unpersistedNativeIdentifiers`, `.interrupted`). Tests cover this; it hasn't been verified on hardware.
- **Share handoff security:** the token is parsed as a UUID before any file path is built. Stale files are removed after 24 h.
- **Accounts:** none. Account deletion (5.1.1(v)) doesn't apply. No in-app purchases, no ads, no tracking (`NSPrivacyTracking = false`).
- **Required-reason APIs:**
  - App: `UserDefaults` → `CA92.1`. Only `.standard` and `@AppStorage` are used, with no `suiteName`, so `1C8F.1` isn't needed.
  - App: file timestamps → `C617.1`, for `contentModificationDateKey` on App Group handoff files. That use matches the C617.1 definition.
  - Extension: no required-reason APIs, and its manifest declares none.
  - Not confirmed from Apple's page: that `contentModificationDateKey` maps to the file-timestamp category. Declaring it is the conservative choice.
- **Build hygiene:** 0 compiler warnings in Release. Analyzer clean. Swift 6 with complete strict concurrency. App and extension versions match.

## 4. App Review rejection risks (most likely first)

1. **5.1.1(i): dead privacy policy link** (P0-3). Near-certain rejection if the reviewer taps it.
2. **4.4 / 2.5.1: share extension opens the containing app** (P1-1). Possible rejection; it's commonly accepted, but not guaranteed.
3. **2.1 App Completeness on the reviewer's device:** a non-Apple-Intelligence iPad or iPhone gets only the fallback engine, which may find fewer plans. Put an example message in the Review Notes that the fallback handles (for example the Tour's "Picnic on Sunday at noon? Can you bring the cherries?"), and say that Apple Intelligence improves results.
4. **2.4.1: iPad layout defect** (P2-1).
5. **Metadata:** the policy URL in ASC must be `/privacy-policy`. Screenshots must not show features the fallback can't produce unless the description explains it.

## 5. TestFlight blockers

- ~~P0-1: extension signing.~~ Fixed 2026-12-22.
- None known locally. P0-2 was fixed on 2026-12-22 (§0). The App Store Connect record and Apple's upload validation are unchecked.
- Not a blocker but adds friction: P3-1, the export compliance questionnaire on every build.

## 6. Remediation plan (in order)

| # | Item | Complexity | Needs approval? |
|---|---|---|---|
| 1 | ~~P0-3~~: plist value fixed 2026-12-22. A `/privacy` redirect on the site is optional, for old builds | Trivial | Website: no |
| 2 | ~~P0-1~~: done 2026-12-22 | — | Approved |
| 3 | P0-2: App Store signing for both targets | Trivial | Done 2026-12-22 |
| 4 | P3-1: `ITSAppUsesNonExemptEncryption = NO` | Trivial | Done 2026-12-22 |
| 5 | P1-1: the compliant design in the P1-1 section (it also covers P2-3) | Medium | Yes (share handoff, flow) |
| 6 | P2-1: iPad window-control overlap and "iPhone" copy | Low–medium | No (UI) |
| 7 | P1-2: iOS 26 runtime run (lower the test targets) or raise the minimum to 27 | Low–medium | Yes |
| 8 | P2-2: share extension image loading without PNG re-encoding | Low | Yes (share handoff) |
| 9 | P3-2, P3-3, P3-6, P3-7: hardening and cleanup | Low | P3-2: yes (persistence) |
| 10 | P2-3: confirm before a share replaces a review | Medium | Yes (flow behavior) |
| 11 | P3-4, P3-5: policy wording | Trivial | No (website) |
| 12 | P1-3: internal TestFlight on Apple Intelligence and non-Apple-Intelligence iPhones | — | Your action |

## 7. Final release checklist

**Project and build**
- [x] `ZuvanoShare` configured for team X7MF3C43X6, Apple Development, Automatic (P0-1, 2026-12-22)
- [x] In-app Privacy Policy URL is `/privacy-policy` (P0-3, 2026-12-22)
- [x] Signed Release archive succeeds (P0-2; command line, 2026-12-22)
- [ ] `CFBundleVersion` bumped for each upload (currently `1`)
- [x] `ITSAppUsesNonExemptEncryption` set (P3-1)
- [ ] Full suite green (baseline 197 / 196 passed / 1 skipped), on iOS 27 and on iOS 26 or a raised minimum (P1-2)

**Device validation (TestFlight internal)**
- [ ] Apple Intelligence iPhone: paste, screenshot OCR, share text and image from Messages/Photos/Safari, save event and reminder, deny then grant permissions
- [ ] Non-Apple-Intelligence device: the fallback path produces sensible results and nothing is fabricated
- [ ] Share extension opens Zuvano, or recovers on the next launch (P1-1); large-photo share doesn't crash (P2-2)
- [ ] iPad compatibility mode: Tour, Home, Review and Settings (P2-1)
- [ ] VoiceOver walkthrough of the main flow; Dynamic Type AX5; light and dark; Reduce Motion

**Web**
- [ ] `/privacy` resolves (P0-3); policy wording cleaned up (P3-4, P3-5)
- [ ] Support page reachable (verified 200 today)

**App Store Connect**
- [ ] App record for `com.zuvano.app`; name, subtitle, category Utilities
- [ ] Privacy Policy URL `…/privacy-policy`; Support URL `…/support`
- [ ] App Privacy label: **Data Not Collected** (consistent with the code)
- [ ] Age rating questionnaire, including the new descriptors, **before 2027-01-12** (P2-4)
- [ ] iPhone screenshots (6.9" set); iPad screenshots aren't required for an iPhone-only app
- [ ] Review Notes:
  - No account is needed.
  - Example text to paste.
  - Uses on-device Apple Intelligence when available, with an on-device fallback otherwise.
  - How the share extension hands off.
  - Calendar and Reminders are written only after the user confirms.
- [ ] Export compliance answered

## 8. Could not be verified

- Real-device behavior of anything (P1-3), and behavior on iOS 26 (P1-2).
- Developer account state: App IDs, App Group registration, agreements, tax and banking.
- App Store Connect configuration. It was not accessed, by design.
- Whether App Review accepts the share extension's app-opening method.
- Memory use in the share extension.
- The iPad layout beyond the first screen.
- A manual VoiceOver pass. The automated audits pass, excluding contrast.
- Whether `contentModificationDateKey` falls under Apple's file-timestamp category (the declaration is present regardless).
