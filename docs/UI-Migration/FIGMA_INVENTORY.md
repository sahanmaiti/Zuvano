# Figma Inventory

File: `ZrgNcd72II3t9Rlzolz6J3` ("Zuvano · iOS · A little lighter"). Read through the Figma MCP on 2026-12-20, read-only.
Sources: `get_metadata` (all three pages), `get_variable_defs` (Morning: `4:2`; Midnight: `10:1881`), `get_design_context` on all section headers plus `6:6`, `9:1068` and `10:1718`, and screenshots of `8:232`, `6:161`, `10:1844` and `6:331`.
Device frame: 402 × 874 pt (iPhone 17 / 18 Pro class), plus one compact frame at 375 × 667.

## 1. Pages

| Page | ID | Contents |
|---|---|---|
| 01 / Zuvano · iPhone | `0:1` | About 190 light ("Morning") frames, each mirrored by a "Night / …" frame offset +2600 px on x. Grouped into 28 numbered sections plus a Tour |
| 02 / Design kit | `3:2` | Foundations and masters `4:2`, palette `20:3435`, experience overview `14:3272`, implementation review `73:21307`, identity, app icons `81:10403`, illustrations (`1:2`, `1:3`, `7:228`, `10:1578`, `28:3272`, `29:3427`, `40:3964`) |
| 03 / Reduced motion · iPhone | `23:3272` | 376 top-level nodes with **the same names as page 01**. This is a prototype copy for reduced motion. No layer has keyframe motion (`hasMotion` = 0 on both pages). Motion exists only as prototype transitions |

## 2. Design tokens (Figma variables)

### Color

| Token | Morning | Midnight | Current code equivalent |
|---|---|---|---|
| `Color/paper` (canvas) | `#F8F7F2` | `#101623` | `ZuvanoColors.canvas` (245,241,231 / 20,19,17) |
| `Color/card` | `#FFFFFF` | `#1B2435` | `cardBackground` |
| `Color/ink` (primary text) | `#141E35` | `#F7F7F1` | `Color.primary` |
| `Color/body` (secondary text) | `#535D71` | `#BDC7D9` | `Color.secondary` |
| `Color/hint` (overline, tertiary) | `#687184` | — (not in node) | `tertiaryLabel` |
| `Color/line` (divider, border) | `#E5E4E1` | `#344057` | `cardBorder` |
| `Color/primary` (filled action) | `#204ADC` | `#315AE4` | `accent` (= `.primary` today) |
| `Color/on primary` | `#FFFFFF` | `#FFFFFF` | — |
| `Color/link` | `#204ADC` | `#94B6FF` | — |
| `Color/event` (calendar accent) | `#BC4326` | `#FF987B` | `calendarTint` (systemRed) |
| `Color/event surface` | `#FFE9DD` | `#492E2D` | — |
| `Color/reminder surface` | `#E9EFFF` | `#26395E` | `reminderTint` (systemGreen) — **semantic change: reminders become blue** |
| `Color/green` (confirmed) | `#177653` | — | `success` |
| `Color/mint` | `#E0F3EA` | — | — |
| `Color/sand` (warning surface) | `#FFF1D5` | — | `warning` |
| `Color/navy` | `#111D3B` | — | — |
| `Color/porcelain` | `#FFF9EB` | — | — |
| Brand: `lake` / `sunset` / `sky` | `#204ADC` / `#F15A3C` / `#94B6FF` | | `indigo`, `LogoGradient` (to be removed) |

Midnight values were read during M1 from `64:7458` and `43:6993`: `hint` `#A4B3CB`, `green` `#73DFB2`, `sand` `#49371D`, `warning` `#944F05` (light) / `#FFD18D` (dark). A Midnight value for `mint` is still not found (Q1).

### Typography (Figma text styles)

| Style | Family / weight | Size / line height | Tracking | Suggested `relativeTo:` |
|---|---|---|---|---|
| `board` | Newsreader Medium | 72 / 80 | -3 | (marketing only, not in app) |
| `logo` | Newsreader Medium | 48 / 53 | -2.4 | `.largeTitle` |
| `display` / `italic` | Newsreader Medium (Italic) | 46 / 50 | -1.9 | `.largeTitle` |
| `heading` | Newsreader Medium | 40 / 46 | -1.65 | `.largeTitle` |
| `section` | Newsreader Medium | 29 / 35 | -1 | `.title` |
| `title` | DM Sans SemiBold | 22 / 28 | -0.55 | `.title2` |
| `lead` | DM Sans SemiBold | 19 / 26 | -0.42 | `.title3` |
| `button` | DM Sans SemiBold | 17 / 22 | -0.28 | `.body` |
| `copy` | DM Sans Regular | 17 / 24 | -0.32 | `.body` |
| `medium` | DM Sans Medium | 16 / 22 | -0.24 | `.callout` |
| `detail` | DM Sans Regular | 16 / 22 | -0.25 | `.callout` |
| `time` | DM Sans SemiBold | 16 / 21 | -0.16 | `.callout` |
| `link` | DM Sans SemiBold | 15 / 20 | -0.16 | `.subheadline` |
| `small` | DM Sans Regular | 15 / 21 | -0.16 | `.subheadline` |
| `caption` | DM Sans Medium | 14 / 19 | -0.1 | `.footnote` |
| `meta` | DM Sans Medium | 13 / 18 | -0.05 | `.caption` |
| `overline` | DM Sans SemiBold, uppercase | 12 / 16 | +1.1 | `.caption2` |

DM Sans is set with the optical-size axis `opsz 14`, so the variable font is needed (or a static 14 pt optical cut).

### Spacing and radius

- Gap: `4, 6, 8, 10, 12, 14, 16, 18`. Screen margin is 24 pt. Section gap is about 20–24 pt.
- Radius: `14` (tile), `16` (kind badge), `20` (buttons, settings cards), `22` (grouped cards), `24` (review cards), `32` (paper sheet top), `48` (device mock only, ignore).
- Elevation: cards and secondary buttons use `0 3 5 #1727460D`; the primary button uses `0 5 7.5 #183CD22E`.
- Button heights: 58 (primary/paste), 56 (photo/write tiles), 44 (circular controls, row hit areas).

## 3. Components (Design kit `4:2`)

| Component | Node | Spec | Code target |
|---|---|---|---|
| Action / primary | `4:34` | 354×58, `primary` fill, r20, `button` text | `ZuvanoPrimaryButtonStyle` |
| Action / paste | `4:36` | as primary + `clipboard` icon, "Paste text" | `ZuvanoPasteControl` (UIPasteControl config) |
| Action / photo, Action / write | `4:41`, `4:47` | 171×56, card fill, line border, r20, icon + `medium` | `ZuvanoSecondaryButtonStyle` (tile variant) |
| Action / secondary | `4:52` | 354×58 outlined | `ZuvanoSecondaryButtonStyle` |
| Kind / event, Kind / reminder | `4:54`, `4:66` | 46×46 r16 tinted badge (event surface + calendar-days / reminder surface + bell) | `ZuvanoIconTile` |
| Selection / On, Off | `4:70`, `4:73` | 28 pt circle, inside a 44×44 hit area. Blue = selected draft; green check = confirmed save | `FoundItemCard` toggle |
| Privacy / On device | `4:75` | lock-keyhole 14 + `meta` "Processed on this iPhone" | new `ZuvanoPrivacyNote` |
| Recent / event, reminder | `4:81`, `4:99` | 72 pt row: kind badge, title (`button`), date (`small`), chevron. Inset divider at x=84 | `RecentActionRow` |
| Source / Message | `4:153` | card with "Original message" caption and message body; time phrases coloured by destination | `SourceTextSheet` / review header |
| Control / chevron-left, x, settings, ellipsis, share, pencil | `4:128`–`4:149` | 44 pt circular card buttons, 0.65 line border, shadow | `ZuvanoCircularButton` |
| Art / Paper boat | `4:74` | 140×112 vector | asset |
| System / Status bar, Home indicator | `4:109`, `4:126` | **device chrome, discard** | — |
| Settings row card | (in `9:1068`) | r20 card, 60 pt rows, 20 pt icon, `medium` label, `detail` value, chevron, inset divider | new `ZuvanoSettingsCard` (or a styled `List` section) |
| Segmented "Event / Details" | (in `73:21328`) | 354×48 two-segment | `ZuvanoSegmentedControl` |
| Field row | (in `73:21338`) | 52 pt: icon, label, trailing value, inset divider | edit/detail rows |
| Notice card | (in `73:21528`) | icon + `caption` text on tinted surface | new component |
| Time chip | (in `6:161`) | event-surface or reminder-surface pill with clock + time + chevron-down | new; tied to D6 |

## 4. Screen inventory (light frame IDs; Night = "Night / <same name>")

| § | Section (Figma note) | Frames |
|---|---|---|
| Tour | First visit / Practice. "Try Maya's example… No permission is needed." | `8:232` Welcome, `31:3380` Pick what to add, `31:3478` Your picnic, `31:3547`/`31:3612` Practice event/reminder, `31:3669`–`31:4019` selection states |
| 01 | From message to plans | `6:6` Home/Capture, `6:125` Processing, `6:161` Review both selected, `6:259` Access before iOS prompts, `6:331` Saved both |
| 02 | First visit & capture | `8:266` Home first visit (empty), `8:339` Enter text, `8:455` Screenshot preview, `8:502` Share extension |
| 03 | Decide what to keep | `8:560` Event only, `8:656` Reminder only, `8:752` None selected, `8:846` Edit event, `8:927` Edit reminder |
| 04 | Check & confirm | `8:988` Original text, `8:1049` Discard confirmation, `8:1153` Saved event, `8:1201` Saved reminder, `8:1241` Home after save |
| 05 | Recently saved ("conversation stays out of Recents") | `9:743` Recents before save, `9:828`/`9:916`/`9:980` Saved item detail, `9:1068` Settings |
| 06 | After saving | `9:1164` Recents after save, `9:1279`/`9:1367` saved detail, `9:1431`/`9:1536` Home variants |
| 07 | Recovery & privacy | `9:1637` No plans found, `9:1684` Hard to read, `9:1723` One unsaved item, `9:1790` Access needed, `9:1825` Settings/Privacy |
| 08 | Choices & guidance | `9:1877`/`9:1981` Recents single item, `9:2077` Clear history, `9:2120` Review missing time, `9:2180` Guide: Share from other apps |
| 09 | Resolve a missing detail | `10:1583` Edit choose a time, `10:1645` Review time added |
| 10 | Open one item ("Location lookup starts only after Show map") | `43:3968` Event review, `43:4057` Event context, `43:4140`/`43:4205` Reminder, `43:4272` Looking up |
| 11 | Map & delivery ("Never retry an interrupted write") | `43:4363` Found, `43:4451` No match, `43:4540` Adding, `43:4627` Added, `43:4719` Check destination |
| 12 | Change a draft ("Only a real change enables Save changes") | `43:4783`/`43:4860` Details, `43:4929` Unsaved, `43:5014` Discard changes, `43:5104` No due date |
| 13 | Ready or incomplete | `43:5180` Missing title, `43:5281` Invalid end, `43:5382` Approximate, `43:5438` Mixed readiness, `43:5507` One added |
| 14 | Edit local history | `64:5068` Actions, `64:5190` Unchanged, `64:5293` Edited, `64:5471` Blank title, `64:5575` Discard changes |
| 15 | Clear a time range | `64:5691` Updated, `64:5770` Confirm delete, `64:5858` Time range, `64:5976` Filtered, `64:6040` Empty |
| 16 | Access & feedback | `64:6092`–`64:6278` Settings permission × haptics variants, `64:6340` About & support |
| 17 | Before processing ("UIPasteControl… whitespace cannot submit… disable repeat taps") | `65:6506` Clipboard unavailable, `65:6620` Loading photo, `65:6729` Empty text, `65:6847` Submitting, `65:6965` Discard text |
| 18 | Handoff & restore ("failure for two seconds, then return… shares bypass onboarding") | `65:7015` Opening, `65:7074` Failure, `65:7114` Returned to host, `65:7144` Restore preparing, `65:7182` Read photo |
| 19 | Processing ("advance from real pipeline events") | `65:7241` Read text, `65:7296` Understand, `65:7353` Organize, `65:7412` Cancel, `65:7457` Processing stopped |
| 20 | Recover the input | `65:7496` Couldn't find details, `65:7535` Unsupported input, `65:7568` Discard input, `65:7612`/`65:7720` alerts |
| 21 | Just enough access | `67:7878` Calendar only, `67:7940` Reminders only, `67:7986` Both off, `67:8060` Reminders off, `67:8133` Leave failed item |
| 22 | Saving & retry ("disable parallel submits") | `67:8213` Adding both, `67:8267` Adding reminder, `67:8322` Reminder added, `67:8384` Reminder after event, `67:8439` Both failed |
| 23 | Alerts & adaptive layout | `67:8513`/`67:8621` alerts, `67:8709` **Compact 375×667**, `67:8770` Long list, `67:8882` **Larger text** |
| 24 | First run & correction | `67:8923`–`67:9163` Practice title edits, `67:9217` Correct screenshot, `67:9334` Transcribed message |
| 25 | Resolve an individual item | `68:9204` Discard correction, `68:9250` Event after reminder, `68:9305` Failed reminder, `68:9354` No end time, `68:9432` No due date |
| 26 | Implementation checks | `68:9497`–`68:9807` **QA prototype shortcuts. Do not implement** |
| 27 | Schedule exceptions | `72:9592` All day, `72:9660` Preserve all day, `72:9742` No start, `72:9806` Adding eligible, `72:9868` One incomplete |
| 28 | Keep completed work intact | `73:9874`/`73:9947` Correct end, `73:10019` Check Reminders, `73:10071` No source text, `73:10130` QA |
| — | Adjust a time | `94:20682` Event quick correction, `94:20754` Reminder quick correction |
| — | Access restored | `96:10289` Both restored, `96:10365` Reminders restored, `96:10439` Restricted by device |
| — | Six items | `98:10410` Saved selected items, `100:10543` Discard excluded plans, `100:10676` Discard list |

Design notes `10:1718` say: "Blue checks select drafts. Green checks mark confirmed saves. The first save shows the lake. Repeat saves return to Home. iOS handles permission prompts. Retry only confirmed failures."

## 5. Assets to export

| Asset | Node | Notes |
|---|---|---|
| Alpine lake / Morning (Home header) | `1:2`, used in `6:7` | Raster PNG, 402×421 crop |
| Alpine lake / Midnight | `1:3` | Night Home header |
| Lake / Arrival, Midnight arrival (Saved) | `7:228`, `10:1578` | Saved/"All set" header |
| Onboarding / Picnic at the lake, Cherries | `28:3272`, `29:3427` | Tour only (gated by D3) |
| Art / Paper boat | `4:74` | Vector |
| MapKit illustrative preview | `40:3964` | **Do not ship.** Use a live `Map` |
| App icon Default/Dark/Tinted ("Daybreak Z") | `81:10466`, `81:10473`, `81:10480` | 1024 masters. Optional milestone M12 |
| Lucide icons | `4:169` etc. | Gated by D2 (recommended: map to SF Symbols, see MIGRATION_PLAN §D2) |
| Fonts | — | Newsreader Medium/Medium Italic, DM Sans (variable). Both are SIL OFL. Source the files from the official repositories, **not from Figma** |

## 6. Interaction and motion

- There are no keyframe animations. Figma reports prototype interactions on `6:6` and `9:1068` (not pulled; low value for planning).
- Page 03 duplicates every frame for a reduced-motion prototype, so reduced motion means fading in place of sliding or scaling. The existing `ZuvanoMotion.*(reduced:)` helpers already do this.
- Specified behavior: processing advances on real pipeline events; the share extension shows a failure for 2 s, then returns to the host; parallel submits are disabled; the first save shows the lake and later saves return to Home.

## 7. Open design questions

- **Q1.** Midnight value for `mint` (the other values are resolved).
- **Q2.** Appearance setting options: the screenshot shows "Appearance · Morning". Is "System" an option? (D4) **Answer: yes, System is the default; built in M10.**
- **Q3.** Is "first save shows the lake" per session, per install or per intake? *M7: shown at the end of every review where everything kept was saved (pending user confirmation).*
- **Q4.** The Tour is reached from "View introduction" in Settings and on first launch. Should the practice exercise ever run on existing installs? **Answer: yes, once for every install; built in M12.**
- **Q5.** Dynamic Type: only one "Larger text" frame (`67:8882`) exists. Layouts at AX sizes are left to native reflow.
- **Q6.** Settings has a 4th group ("Access & feedback", "About & support") without an overline header. Is that intentional?
- **Q7.** iPad: the app is iPhone-only, so no iPad frames are needed. Confirm.
- **Q8.** `8:455` "Use this photo?" adds a confirmation step between choosing a photo and processing it. Today the app processes the photo right away. **Approved 2026-12-21:** add it as its own milestone (M3b).
- **Q9.** Review single-item and recovery layouts (`9:2120`, `10:1645`, `43:5382`, `67:8133`, `72:9806`, `72:9868`) and the permission footer (`67:7986`, `67:8060`). They change which actions appear and when ("Set time", "Skip event", "Fix event"). Should they be built, and in which milestone? **Answer (2026-12-21): build them (done in M5b).**
