# Held-out results

| Metric | Fallback before | Fallback after | Foundation Models before | Foundation Models after |
|---|---:|---:|---:|---:|
| Primary cases observed | 200/200 | 200/200 | 200/200 | 200/200 |
| Exact end-to-end | 143/200 | 153/200 | 132/200 | 132/200 |
| Actionability accurate | 78.00% | 83.50% | 75.50% | 75.50% |
| Intent class among matched candidates | 99.08% | 99.17% | 89.44% | 89.44% |
| Action precision | 93.22% | 93.85% | 73.71% | 73.71% |
| Action recall | 65.87% | 73.05% | 94.01% | 94.01% |
| Timing correct among kind-and-topic matches | 95.45% | 95.90% | 93.63% | 93.63% |
| Timing correct across all gold actions | 62.87% | 70.06% | 88.02% | 88.02% |
| False positives | 8 | 8 | 56 | 56 |
| False positives eligible to create after confirmation | 6 | 6 | 55 | 55 |
| False negatives | 57 | 45 | 10 | 10 |
| Non-actionable cases producing drafts | 1/54 | 1/54 | 45/54 | 45/54 |
| Unsupported dates on undated or unresolved actions | 1 | 1 | 1 | 1 |
| Drafts with ungrounded evidence or entities | 0 | 0 | 0 | 0 |
| Duplicate drafts | 0 | 0 | 0 | 0 |
| Unexpected pipeline errors | 0 | 0 | 1 | 1 |
| Drafts reaching review in an invalid state | 0 | 0 | 0 | 0 |
| Cross-input pairs with identical output | 24/24 | 24/24 | 24/24 | 24/24 |
| Cross-input pairs with both outputs correct | 9/24 | 13/24 | 17/24 | 17/24 |
| Stable across three attempts | 20/20 | 20/20 | 20/20 | 20/20 |
| Stable and correct across three attempts | 14/20 | 15/20 | 14/20 | 14/20 |
| Inference median / p95 in ms | 0.99 / 2.33 | 1.07 / 2.29 | 4,328.98 / 9,923.48 | 4,221.16 / 8,682.71 |
| Intake to review median / p95 in ms | 4.99 / 88.39 | 5.18 / 147.10 | 4,355.91 / 9,937.13 | 4,272.01 / 8,696.29 |

## Exact end-to-end matches by scenario group

| Group | Fallback before | Fallback after | Foundation Models before | Foundation Models after |
|---|---:|---:|---:|---:|
| conversation | 14/20 | 14/20 | 18/20 | 18/20 |
| email | 5/20 | 11/20 | 16/20 | 16/20 |
| screenshot | 10/20 | 12/20 | 10/20 | 10/20 |
| multiple | 11/20 | 11/20 | 15/20 | 15/20 |
| ambiguity | 18/20 | 19/20 | 19/20 | 19/20 |
| scheduling | 18/20 | 18/20 | 18/20 | 18/20 |
| conflicts | 12/20 | 13/20 | 11/20 | 11/20 |
| ocr-errors | 16/20 | 16/20 | 16/20 | 16/20 |
| non-action | 20/20 | 20/20 | 3/20 | 3/20 |
| adversarial | 19/20 | 19/20 | 6/20 | 6/20 |
