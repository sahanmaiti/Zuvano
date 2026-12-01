# Zuvano release reliability evaluation

The duplicate-write regression is fixed in the simulator. Release should wait for physical-device verification and a better Foundation Models rejection rate. The model produced drafts for **45 of 54 non-actionable cases** in both revisions.

## Scope and evidence

The evaluation compares the previously improved intake pipeline with the changes from this round. The frozen holdout contains 200 independently written synthetic scenarios and 167 expected actions. The 24 development fixtures are separate. [Protocol and reproduction commands](README.md) and [frozen fixture hashes](held-out.sha256).

The Mac runner uses the production intake pipeline and directly selects one engine per run. It records extracted text, raw candidate kinds and attribution, and persisted review drafts. SwiftData, Vision and Apple Foundation Models run locally on macOS 27.2.1. The simulator tests cover the iOS app and its execution gate. The final iOS 27.2 simulator suite passed 129 tests. That run included actual Calendar and Reminders saves on a disposable simulator. The unsigned iPhone Release build succeeded. The device inventory contained simulators only.

## Fixes and regression evidence

1. **P0, duplicate native writes after an interrupted commit.** The original code recovered an executing draft with no identifier as interrupted and still let the user retry it. The baseline test observed two native-store calls for each action kind after one committed save and retry. The revised gate blocks a second call on that draft, including previously stored interrupted drafts. A returned empty identifier is also treated as an unknown outcome. Persistent identifiers still prevent repeat execution, and known save failures retain explicit retry. The existing detail view directs users to check the destination and Finish can close the intake. Recovery performs no EventKit lookup or write.
2. **P2, missed direct deadlines in fallback.** The offline engine ignored dated imperatives unless prefixed as a reminder or personal commitment. It now accepts an anchored request with a deadline and a recognizable day. A quoted-use regression guards the boundary.
3. **P2, written durations discarded.** The shared parser recognized numeric durations and dropped written quantities. It now handles English number words and articles in supported hour and minute syntax. A regression compares written and numeric forms.

Development fallback exact matches rose from **19/24** to **22/24**. Expectations remained fixed. The holdout was used for final comparison and failure analysis after the changes were selected.

The simulator fault injection left the durable SwiftData draft at its pre-identifier state and reopened it. It represents the crash boundary without killing the OS or the host process. The native simulator test confirmed one persisted Calendar event and one persisted Reminder in separate scenarios after two user retry calls. The unknown-outcome policy also blocks the case where a crash happened before EventKit received the call. Users have to check the destination and start a fresh intake if an item still needs to be added.

## Held-out results

The fallback improved from **143/200 to 153/200** exact cases. Missed actions fell from **57 to 45** and false positives held at **8**. Foundation Models stayed at **132/200** with **56 false positives and 10 false negatives**. All 264 Foundation Models records had identical non-latency fields before and after. These changes made no measurable difference to model output on this holdout.

All four runs agreed across **24/24** matched input pairs and stayed stable across three fresh runs on **20/20** stability cases. Correctness across both input forms was **13/24** for revised fallback and **17/24** for the model. Each engine and revision ran all 200 primary cases and 64 additional variants. [Paired metrics and group breakdown](results/METRICS.md) · [Raw traces and scored JSON](results).

The revised Mac Foundation Models inference median was **4.22 s** and p95 was **8.68 s**. The revised fallback inference median was **1.07 ms** and p95 was **2.29 ms**. The Mac runs overlapped and the image path included cold Vision setup. These are observed latencies under that workload. They establish neither a speedup nor a phone latency estimate.

## Failure analysis

| Severity | Finding | Revised holdout frequency | User impact |
|---|---|---|---|
| High | Foundation Models labeled source-grounded text as the reader's action. False proposals came from general announcements, completed work, declined invitations, quotations and embedded instructions. | 45/54 non-actionable cases generated drafts. Of 56 false positives overall, 55 could be created after explicit confirmation. | Users reviewing plausible-looking drafts can add a cancelled, unrelated or invented obligation. Textual grounding alone cannot establish intent. |
| High | The timing parser treated a damaged date as missing. The malformed OCR date in ocrdate let the clock fall back to a same-day proposal. | Each engine produced one unsupported date on an undated or unresolved gold action. Timing was wrong on 10/157 matched model actions and 5/122 matched fallback actions. | An item can be placed on the wrong day. A randomized native-test marker also exposed interference from adjacent identifiers. |
| High | The offline path recognized an advertisement's command as the user's instruction in sidebar. | 1/54 non-actionable cases generated a fallback draft. Six of eight fallback false positives overall could be created after confirmation. | A copied ad or screenshot can become a misleading proposed event. |
| Medium | The fallback missed appointments, delegated requests and independent tasks in longer messages. | 45/167 expected actions were missed, compared with 10/167 for Foundation Models. | Users may leave review believing all obligations were captured. |
| Medium | Foundation Models could not ground the output generated from the URL-only case. | One unexpected malformed-output failure in each revision. The blank image produced the expected OCR failure. | The app cannot finish draft review through that engine path for this input. |

The severity rules marked 49 Foundation Models cases and 2 fallback cases high. All drafts that reached review remained pending and unexecuted. The benchmark detects unsupported source or entity wording and invented dates separately from ownership errors. It found zero unsupported source or entity fields by the lexical check. [Email and notice cases](held-out/02-email.txt) · [OCR cases](held-out/08-ocr-errors.txt) · [Non-action cases](held-out/09-non-action.txt) · [Adversarial cases](held-out/10-adversarial.txt).

## Release roadmap

| Priority | Work | Evidence to collect |
|---|---|---|
| P0 | Verify the crash guard on a signed physical iPhone. Kill and relaunch before the native write and after commit, before identifier persistence. Cover both action types and at least one synced account. | Native record counts, durable draft state, permission prompts and the destination status in review. |
| P1 | Improve attribution and abstention for informational notices, ads, quotations and conflicting plans. Cancelled, completed and third-party actions need explicit negative coverage. | A new held-out set with independently adjudicated ownership and cancellation labels. Track spurious drafts and create-enabled drafts separately. |
| P1 | Make recognized time evidence more local to the action. Add malformed dates, conflicting clock options and nearby order or ticket identifiers to timing regressions. | Correctness for unresolved timing and refusal to turn malformed text into a concrete start. |
| P2 | Improve recall for confirmed appointments, delegated deadlines and multiple actions across messages. | Action-level recall with title and entity review, including independently written screenshot and email cases. |
| P2 | Collect consented or redacted physical-device fixtures for OCR and share-sheet testing, and profile cold and warm model latency on supported iPhones. | Device, OS, locale, route, accuracy and p50/p95 latency, with repeated runs and permission recovery. |

This evaluation establishes behavior for the synthetic corpus, the Mac inference host and the simulator. It leaves field accuracy, signed share-extension launch, physical-device inference and real process-kill recovery open. The execution guard is per draft. It does not identify an existing item when a user reimports the same source as a new draft.
