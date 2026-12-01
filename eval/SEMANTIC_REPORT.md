# Zuvano semantic reliability

**Hold general release.** The final production selector improved from 11/20 to 19/20 exact on the last sealed set. On the larger historical corpus the model cut false drafts on negative cases from 45/54 to 11/54, but missed 26 expected actions versus 10 previously. Review safeguards prevented automatic execution. They cannot reveal an omitted action to the reviewer.

## What went wrong

**A real quote was sufficient to admit a false action.** The original model supplied both the proposed action and its reader attribution in one generation. The grounding pass checked that the phrase, person and location appeared in the source. The action filter then accepted the model’s attribution. A quotation about a cancelled appointment can satisfy all of those checks. In the previous evaluation the model produced drafts for 45 of 54 negatives, including quotations, completed work and instructions aimed at the extractor. Fifty-five of the 56 extra drafts were eligible for creation after confirmation.

**The offline grammar discarded evidence of ownership and coordination.** It rejected most questions before considering whether they were polite requests. It recognized imperatives from a narrow verb list, treated confirmed personal bookings as narrative, and kept a correction pointer only for meetings. Two independently dated tasks could collapse into a single draft when the second predicate was outside its list. Conversely, recognizing an imperative on a single OCR line could discard the advertisement heading above it.

**An unreadable date could become a plausible time today.** When the date parser failed to recognize a damaged ISO date next to a valid clock, the clock-only path could propose the reference day. Both the model and the fallback feed the same normalizer, so agreement between engines could reinforce that error. The subsequent acceptance run exposed a second ambiguity. Bare three-letter weekdays matched ordinary words in noun phrases, assigning a Sunday due date to “lower the sun shade.”

**Format agreement overstated usefulness.** The previous model and fallback each agreed on all 24 paired inputs. Both forms met the gold outcome on only 17 model pairs and 13 fallback pairs. Normalized title, route agreement, gold accuracy and on-device latency answer different questions.

## Changes in the app

- Both engines segment explicitly labeled examples and advertisements before interpreting them. An inline label covers its line. A standalone heading covers the block through the next blank line. The parser keeps live text on opposite sides in separate segments. Ordinary references to an example inside a task remain available.
- On-device Foundation Models first extracts candidates with the existing schema. Source, title and entity checks still run. Each actionable proposal gets a fresh local session. Its JSON input contains one proposal and the complete source. It assesses ownership and current status, including retractions, reported speech and requests made as questions. The prompt distinguishes missing scheduling details from doubt that a request exists.
- Each actionable verdict must identify one supplied candidate and quote the source. Unknown IDs have no effect. Missing, duplicated, negative, uncertain and unsupported decisions cannot approve a proposal. The quote must overlap the candidate or adjoin it, allowing punctuation and a reader speaker label. This check can validate a quotation’s position. The model still decides what the words mean.
- The offline grammar recognizes personal booking predicates and directed requests. A named speaker’s request can be attributed to the reader when an adjacent reader reply accepts it. Corrections now apply to tasks as well as meetings. Coordinated predicates with separate day evidence can yield separate drafts. The simulator lacked the English lexical-class scheme available on the Mac. A grammatical check for a transitive predicate with an object covers that environment.
- A damaged year-month-day token following “on” now leaves a nearby clock unresolved. For example, “on 2026-1I-27 at 7 PM” cannot resolve to today at 7 PM through this path. Short weekday tokens also require a temporal cue or scheduling position. “The sun shade” stays undated and “on Sun” still resolves.
- The production selector can handle a document consisting entirely of simple, explicit requests with the offline engine. Every returned source span must consume the corresponding original text in order. Trailing commentary, unrecognized clauses, conditionals and reported speech return control to contextual inference. Complex inputs keep the model and its existing error-recovery path. Benchmarks record the engine that actually returned the result.

The revision operates before draft review. No new permission, network service, external model or EventKit write path was introduced. Existing timing behavior for an ordinary clock without a date still applies. The damaged-date fix addresses a recognized class of corruption.

## Evaluation protocol

All inference and end-to-end benchmark records below ran through the production Vision, share-handoff, SwiftData, normalization, mapping and review code on macOS 27.2.1. The fixed reference is November 25, 2026 at noon UTC. Screenshots are generated JPEGs. Share fixtures traverse the handoff files. Each expected action specifies a target kind, title anchors and timing. A case is exact when the full draft set matches those annotations and reaches the expected review state. Exactness does not require byte-identical titles or independent human approval of every entity.

The 200 historical scenarios contain 167 gold actions and have now informed implementation. Their pre-change scores come from the prior revision’s frozen traces. A 20-case diagnostic pilot measured the first verification design. Its negative drafts fell from 10 to 1, but a real undated reminder disappeared. The indexed diagnostic recovered all eight gold actions and produced two extras. These were development measurements.

The next 32 scenarios, with 22 gold actions, were sealed before evaluating the individual engines. Their results informed the production routing follow-up. The 24-case acceptance set was separately written and hashed before that selector was implemented. Its prospective run went from 11 to 20 exact, and exposed the weekday error. In parallel, historical multi-action diagnostics showed a position bias in batch verification. In three cases the model marked the first candidate actionable and the second inactive, including two independent explicit commands. The revised implementation presents each proposal alone, retaining the whole source. The last 20 scenarios were sealed ahead of implementing that verifier. They evaluate the final production path. [Batch decisions](semantic-results/diagnostic/batch-decisions.txt) · [Isolated proposal outcomes](semantic-results/diagnostic/independent-proposals.jsonl). Gold annotations were held fixed. All sets are synthetic and authored in this project, without independent external adjudication. The final 32- and 24-case rows are re-evaluations on previously opened sets. The final 20-case rows are the prospective comparison. The original pilot and batch-verifier results are retained in the diagnostic directory.

The scorer checks all expected primary, paired and repeat IDs. Errors and missing actions remain visible. Latency is wall-clock time on this Mac. Some jobs overlapped each other or simulator builds, and historical baseline timings were collected under a different workload. The reproducible runner executes comparisons serially. These traces cannot establish an iPhone speedup.

[Reproduction instructions](README.md) · [Complete paired measurements](semantic-results/METRICS.md) · [Raw traces and simulator summaries](semantic-results)

## Historical regression results

| Direct engine, 200 primary cases | Exact | Precision | Recall | Extra drafts | Missed actions | Correct in both input forms |
|---|---:|---:|---:|---:|---:|---:|
| Foundation Models before | 132 | 73.7% | 94.0% | 56 | 10 | 17/24 |
| Foundation Models after | 155 | 89.8% | 84.4% | 16 | 26 | 22/24 |
| Fallback before | 153 | 93.8% | 73.0% | 8 | 45 | 13/24 |
| Fallback after | 165 | 95.7% | 79.0% | 6 | 35 | 16/24 |

The Foundation Models actionability decision improved from 75.5% to 86.0%. The strongest gain was in the dedicated non-action group, from 3/20 exact to 17/20. However, exact cases fell from 15 to 12 in multi-action inputs and from 18 to 14 in complex scheduling. Individual verification recovered the second proposal in each of the three instrumented examples. Across the corpus, it still suppressed genuine actions. Among matched candidates, exact intent class fell from 89.44% to 88.28%. Timing was correct for 134/141 matched model actions, but coverage of correct timing across all 167 gold actions fell from 88.02% to 80.24%.

Fallback recovered ten previously missed actions on net. It emitted no drafts on the 54 negative cases, and timing was correct for 130/132 matched actions. The two engines agreed on draft presence in 152/200 cases, up from 123/200. Both satisfied the gold outcome on 131/200, up from 99/200. All 20 sampled triples repeated stably in each engine. The full measurement table gives denominators and issue frequencies for each corpus. [Benchmark measurements](semantic-results/METRICS.md).

The 32-case comparison provides a second view of the recall cost. The production selector improved from 16 to 24 exact, while missing six of 22 gold actions versus four previously. On the 24-case acceptance set, the final selector improved from 11 to 22 exact and missed one of 17 gold actions versus two previously. Those scores include the weekday and independent-verification fixes made after earlier diagnostics.

## Prospective production result

On the final 20-case set, the original production selector scored 11 exact cases and the revised selector scored 19. Precision rose from 68.18% to 94.12%, and recall rose from 88.24% to 94.12%. Drafts appeared on six of seven negatives before and zero afterward. Both versions agreed on all 11 format pairs. Pairs correct in both forms rose from six to ten. Both revisions repeated stably on the two sampled triples.

The one remaining case involved declared attendance at a workshop whose organizer had not announced a time. The revised model proposed a create-enabled undated Reminder and tagged the workshop description as a location. The gold action was a Calendar event with unresolved timing. The scorer counts the wrong destination as one false positive and one false negative. It does not detect the location error because the words really occur in the source. This illustrates the remaining gap between lexical field grounding and semantic field accuracy. [Case p06 in the final trace](semantic-results/semantic-final/after-composite.jsonl).

The prospective Mac selector had observed inference p50/p95 of 5.21/7.00 seconds before and 6.68/9.50 seconds after, under overlapping workloads. Approval in review cannot repair an action that was omitted entirely. Neither accuracy nor latency on this small set estimates performance on a signed iPhone.

A separate serial replay of the first six final scenarios measured median engine time of 1.69 seconds before and 2.52 seconds after. The maxima were 4.18 and 4.29 seconds. Baseline ran first and had a 30.21-second extraction outlier on an image. This small ordered sample is useful for distinguishing OCR from inference costs. It cannot establish a population p95 or device latency budget. [Before](semantic-results/diagnostic/latency-before.jsonl) · [After](semantic-results/diagnostic/latency-after.jsonl).

## Platform verification

The final Swift 6 iOS build and share extension compiled for an unsigned generic iPhone Release destination. On an iPhone 18 Pro simulator running iOS 27.2, the app test target passed 136 tests, failed zero and skipped the one opt-in native-write test. That parameterized test ran separately on a disposable simulator. It passed for both a Calendar event and a Reminder. Each scenario simulated interruption after a native commit and before identifier persistence. Two retry requests left one native record. The eight Python benchmark tests passed. The restored fallback baseline reproduced all 264 archived non-latency records. [Simulator test summary](semantic-results/ios-tests.json) · [Native EventKit test summary](semantic-results/ios-eventkit.json).

The device inventory contained the Mac and simulators. Physical-iPhone model inference, permission prompts, signed share-extension launch, real process kills and synced-account reconciliation remain unverified. The existing duplicate-write guard operates on the persisted draft ID. Reimporting an item as a new draft is a separate operation.


## Remaining failures and release gates

| Priority | Observed failure and impact | Next evidence needed |
|---|---|---|
| P1 | All 16 extra historical model drafts were eligible to create after confirmation. Embedded instructions produced an invented meeting in both the 32-case and 24-case selector comparisons. | Evaluate abstention on independently annotated mixed sources that contain both a genuine obligation and a quoted or embedded command. Count create-enabled extras alongside missed legitimate siblings. |
| P1 | The model missed 26/167 historical actions and the fallback missed 35/167. An opened 32-case selector evaluation also lost recall. Errors include omitted secondary tasks and confirmed events with incomplete timing. | Trace extraction, attribution, verification and mapping separately for each missed action. Test recovery against held-back positives and negative controls before extending recognition. |
| P1 | Three historical model cases had the wrong destination. The last prospective run routed workshop attendance to Reminders, and quoted words passed as a location. | Adjudicate target kind and the semantic role of each person and place. Include confirmed attendance with absent or disputed timing. |
| P1 | Physical-device execution and model latency remain open. Historical Mac model p95 rose from 8.68 to 9.34 seconds, with different workloads. Multiple proposals can require multiple local sessions. | On a signed supported iPhone, measure cold and warm single-action and multi-action latency, use real share-sheet captures, and kill/relaunch at the native commit boundary for both destinations. Verify actual counts in a synced account. |
| P2 | Seven matched historical model actions and two matched fallback actions had incorrect timing. One URL-only model case failed extraction. Timing vocabulary and English discourse coverage remain limited. | Extend correction, duration, locale and URL-only tests. Score unresolved fields and incorrect concrete times separately. |

These results support further internal testing with explicit confirmation and the existing per-draft duplicate-write protection. The remaining create-enabled false proposals, lost recall and absent physical-iPhone evidence block a general release recommendation.
