# Semantic benchmark measurements

## held-out

| Engine and revision | Exact | Intent gate | Precision | Recall | FP / FN | Negatives with drafts | Timing correct / matched | Pairs identical / both correct / total | Stable triples | Inference ms p50 / p95 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| foundationModels before | 132/200 | 75.5% | 73.7% | 94.0% | 56 / 10 | 45/54 | 147/157 | 24 / 17 / 24 | 20/20 | 4,221.16 / 8,682.71 |
| foundationModels after | 155/200 | 86.0% | 89.8% | 84.4% | 16 / 26 | 11/54 | 134/141 | 24 / 22 / 24 | 20/20 | 2,784.68 / 9,340.72 |
| fallback before | 153/200 | 83.5% | 93.8% | 73.0% | 8 / 45 | 1/54 | 117/122 | 24 / 13 / 24 | 20/20 | 1.07 / 2.29 |
| fallback after | 165/200 | 87.5% | 95.7% | 79.0% | 6 / 35 | 0/54 | 130/132 | 24 / 16 / 24 | 20/20 | 0.78 / 1.74 |

- foundationModels before had 264 rows, {'medium': 19, 'high': 49} failure counts, 55 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 1 unexpected errors. Primary case engine usage was {'foundationModels': 198, 'noResult': 2}.

- foundationModels after had 264 rows, {'medium': 31, 'high': 14} failure counts, 16 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 1 unexpected errors. Primary case engine usage was {'foundationModels': 198, 'noResult': 2}.

- fallback before had 264 rows, {'medium': 45, 'high': 2} failure counts, 6 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'fallback': 199, 'noResult': 1}.

- fallback after had 264 rows, {'medium': 35} failure counts, 4 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'fallback': 199, 'noResult': 1}.

- In the before revision the engines agreed on draft presence in 123/200 cases. Both engines met the exact gold outcome in 99/200 cases.

- In the after revision the engines agreed on draft presence in 152/200 cases. Both engines met the exact gold outcome in 131/200 cases.

### Remaining failure categories

| Route | Issue | Affected cases | Example IDs |
|---|---|---:|---|
| foundationModels | missed-action | 26 | delivery, theatre, game, household |
| foundationModels | extra-action | 15 | festival, theatre, game, allday |
| foundationModels | wrong-timing | 7 | pier, invoice2, reschedule, countdown |
| foundationModels | wrong-kind | 3 | game, allday, nightshift |
| foundationModels | pipeline-error | 1 | url |
| fallback | missed-action | 31 | coffee, house, museum, annual |
| fallback | extra-action | 6 | keys, gym, house, site |
| fallback | wrong-timing | 2 | countdown, explicit |

## semantic-blind

| Engine and revision | Exact | Intent gate | Precision | Recall | FP / FN | Negatives with drafts | Timing correct / matched | Pairs identical / both correct / total | Stable triples | Inference ms p50 / p95 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| foundationModels before | 16/32 | 59.4% | 62.1% | 81.8% | 11 / 4 | 10/13 | 16/18 | 16 / 8 / 16 | 2/2 | 2,259.66 / 4,077.45 |
| foundationModels after | 23/32 | 78.1% | 93.8% | 68.2% | 1 / 7 | 1/13 | 14/15 | 16 / 12 / 16 | 2/2 | 7,502.40 / 11,453.15 |
| fallback before | 22/32 | 81.2% | 93.8% | 68.2% | 1 / 7 | 0/13 | 12/15 | 16 / 11 / 16 | 2/2 | 0.28 / 1.84 |
| fallback after | 28/32 | 90.6% | 100.0% | 86.4% | 0 / 3 | 0/13 | 18/19 | 16 / 13 / 16 | 2/2 | 0.74 / 2.00 |
| composite before | 16/32 | 59.4% | 62.1% | 81.8% | 11 / 4 | 10/13 | 16/18 | 16 / 8 / 16 | 2/2 | 4,350.93 / 7,948.19 |
| composite after | 24/32 | 81.2% | 94.1% | 72.7% | 1 / 6 | 1/13 | 15/16 | 16 / 12 / 16 | 2/2 | 4,480.98 / 10,792.28 |

- foundationModels before had 52 rows, {'high': 12, 'medium': 4} failure counts, 11 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 32}.

- foundationModels after had 52 rows, {'medium': 8, 'high': 1} failure counts, 1 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 32}.

- fallback before had 52 rows, {'medium': 9, 'high': 1} failure counts, 1 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'fallback': 32}.

- fallback after had 52 rows, {'medium': 4} failure counts, 0 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'fallback': 32}.

- composite before had 52 rows, {'high': 12, 'medium': 4} failure counts, 11 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 32}.

- composite after had 52 rows, {'medium': 7, 'high': 1} failure counts, 1 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 29, 'fallback': 3}.

- In the before revision the engines agreed on draft presence in 18/32 cases. Both engines met the exact gold outcome in 11/32 cases.

- In the after revision the engines agreed on draft presence in 27/32 cases. Both engines met the exact gold outcome in 22/32 cases.

### Remaining failure categories

| Route | Issue | Affected cases | Example IDs |
|---|---|---:|---|
| foundationModels | missed-action | 7 | b03, b09, b10, b17 |
| foundationModels | extra-action | 1 | b22 |
| foundationModels | wrong-timing | 1 | b28 |
| fallback | missed-action | 3 | b01, b17, b31 |
| fallback | wrong-timing | 1 | b28 |
| composite | missed-action | 6 | b09, b10, b17, b19 |
| composite | extra-action | 1 | b22 |
| composite | wrong-timing | 1 | b28 |

## semantic-release

| Engine and revision | Exact | Intent gate | Precision | Recall | FP / FN | Negatives with drafts | Timing correct / matched | Pairs identical / both correct / total | Stable triples | Inference ms p50 / p95 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| composite before | 11/24 | 54.2% | 62.5% | 88.2% | 9 / 2 | 9/10 | 13/15 | 12 / 6 / 12 | 2/2 | 4,343.60 / 6,106.99 |
| composite after | 22/24 | 87.5% | 94.1% | 94.1% | 1 / 1 | 1/10 | 16/16 | 12 / 10 / 12 | 2/2 | 6,505.44 / 7,679.33 |

- composite before had 40 rows, {'high': 10, 'medium': 3} failure counts, 9 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 24}.

- composite after had 40 rows, {'medium': 1, 'high': 1} failure counts, 1 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'fallback': 7, 'foundationModels': 17}.

### Remaining failure categories

| Route | Issue | Affected cases | Example IDs |
|---|---|---:|---|
| composite | missed-action | 1 | r05 |
| composite | extra-action | 1 | r18 |

## semantic-final

| Engine and revision | Exact | Intent gate | Precision | Recall | FP / FN | Negatives with drafts | Timing correct / matched | Pairs identical / both correct / total | Stable triples | Inference ms p50 / p95 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| composite before | 11/20 | 70.0% | 68.2% | 88.2% | 7 / 2 | 6/7 | 14/15 | 11 / 6 / 11 | 2/2 | 5,214.73 / 7,000.78 |
| composite after | 19/20 | 100.0% | 94.1% | 94.1% | 1 / 1 | 0/7 | 16/16 | 11 / 10 / 11 | 2/2 | 6,681.84 / 9,503.08 |

- composite before had 35 rows, {'high': 8, 'medium': 1} failure counts, 7 create-enabled extras, 1 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 20}.

- composite after had 35 rows, {'high': 1} failure counts, 1 create-enabled extras, 0 unsupported dates, 0 lexically ungrounded drafts, 0 unexpected errors. Primary case engine usage was {'foundationModels': 14, 'fallback': 6}.

### Remaining failure categories

| Route | Issue | Affected cases | Example IDs |
|---|---|---:|---|
| composite | missed-action | 1 | p06 |
| composite | extra-action | 1 | p06 |
| composite | wrong-kind | 1 | p06 |
