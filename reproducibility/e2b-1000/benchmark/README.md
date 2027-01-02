# E2B and E4B benchmark results

DeepSeek 500 on E2B had the highest observed lower bound among the local runs at **12.888%**. DeepSeek 500 also had the highest E4B lower bound at **8.651%**. DeepSeek was selected for the E4B follow-up because its E2B 1,000-row run led the three 1,000-row arms by lower bound. Those E2B evidence ranges overlap. All comparisons use the same historical development panel of 69 wishes.

| Run | Continuous wish accuracy | Playable | Playable by 20 s | Median successful Offer |
|---|---:|---:|---:|---:|
| E2B DeepSeek 500 | 12.888–15.714% | 63 | 55 | 15.06 s |
| E2B DeepSeek 1,000 | 12.139–14.072% | 51 | 47 | 15.12 s |
| E4B stock | 4.879% | 18 | 0 | 58.20 s |
| E4B DeepSeek 250 | 8.565–10.618% | 59 | 0 | 37.18 s |
| E4B DeepSeek 500 | 8.651–11.235% | 54 | 0 | 34.50 s |
| E4B DeepSeek 1,000 | 6.801–7.453% | 55 | 0 | 31.04 s |
| Luna | 40.028–45.028% | 58 | 22 | 23.83 s |

Luna completed eight full wishes and three strict matches. The higher playable count for E2B DeepSeek 500 captures a different outcome from complete wish fidelity. The E4B results varied across training sizes, and all four E4B configurations produced zero playable outcomes within 20 seconds.

## Matched DeepSeek comparison

![Continuous wish accuracy for matching E2B and E4B training sizes with the Luna comparator](matched-size-wish-accuracy.png)

![Median and 90th-percentile time to a successful Offer for matching E2B and E4B training sizes](matched-size-response-time.png)

The earlier [E2B accuracy](wish-accuracy.png) and [E2B response time](time-to-offer.png) charts show all three authoring arms. The [aggregate JSON](aggregate.json) covers all 18 configurations, including both stock runs and Luna.

## How to read the results

Each wish has equal weight. The lower bound is the mean fraction of explicit clauses verified as fulfilled. The upper bound also counts unresolved clauses as potentially fulfilled. Unplayable outcomes count their clauses as missing. Infrastructure failures leave outcomes unresolved and are excluded from paired-valid comparisons. The ranges describe evidence completeness. The panel was used during development, so these results do not establish generalization to fresh wishes.

Latency is observed wall time to a successful Offer. Its denominator can differ from playable counts. The 20-second metric counts playable outcomes over all attempts. E2B and E4B ran locally on a Mac mini, while Luna ran in the cloud, so the timings reflect the deployments as tested. The [E4B execution notes](../e4b/RUNS.md) describe the model-identity instrumentation correction.

The public aggregate omits the separately logged diagnostic scores and the private clause-lock digest. The figures use the primary panel.

## Final 22-arm closeout

![Wish fidelity by training set size for Gemma 4 E2B and E4B, with Luna as the reference](wish-fidelity-vs-dataset-size.png)

*Points show midpoints of incomplete-evidence bounds. They are not statistical means. The nominal 1,000-row pool includes 900 training and 100 validation rows for each BF16 pilot. The NF4 rank-8 and BF16 rank-32 recipes differ in several ways. The observed differences do not establish causation.* See [detailed ranges and other scores](final-aggregate.json) and [download the SVG](wish-fidelity-vs-dataset-size.svg).

[Supplemental multi-panel analysis](publication-story.png)

*Observed results on the fixed 69-wish development and regression panel. Fidelity ranges reflect incomplete clause evidence, and the comparisons do not establish causal effects.* [Download SVG](publication-story.svg).


The sections above describe the original 18-arm release. The [final 22-arm aggregate](final-aggregate.json) adds the rank-32, rank-64 and both matched BF16 pilot runs. See the [follow-up recipes and results](../follow-up/README.md) and the [rank and pilot summary CSV](rank-and-pilot.csv).

![Final wish-accuracy evidence bounds for the development panel](all-22-wish-accuracy.png)

![Final observed response times for the development panel](all-22-response-time.png)

### Same-wish changes

The following fidelity changes compare each candidate with its reference on the same 69 primary wishes. The full [paired CSV](paired-rank-and-pilot.csv) includes playability and timely outcomes, and the [paired definitions](paired-rank-and-pilot.json) explain the uncertain outcomes.

| Candidate | Reference | Improved | Regressed | Unchanged | Uncertain |
|---|---|---:|---:|---:|---:|
| Rank 32 | Rank 8 DeepSeek 1,000 | 8 | 6 | 51 | 4 |
| Rank 64 | Rank 8 DeepSeek 1,000 | 8 | 6 | 48 | 7 |
| BF16 pilot | Rank 8 DeepSeek 1,000 | 4 | 11 | 51 | 3 |
| BF16 pilot | Rank 8 DeepSeek 500 | 3 | 11 | 50 | 5 |

The [fault analysis](fault-analysis.md) examines the original rank-8 DeepSeek 1,000 run. It found misses even where requested mechanics were represented coarsely in the training targets. Its post-outcome annotations describe possible failure patterns. The public data are [aggregate CSV](fault-analysis.csv) and [aggregate JSON](fault-analysis.json).

### Matched E4B pilot

| Run | Wish fidelity | Playable / 69 | Timely / 69 | Median Offer |
|---|---:|---:|---:|---:|
| E4B BF16 pilot | 10.652–12.705% | 49 | 0 | 34.97 s |
| E4B DeepSeek 1,000 | 6.801–7.453% | 55 | 0 | 31.04 s |
| E4B DeepSeek 500 | 8.651–11.235% | 54 | 0 | 34.50 s |
| E2B BF16 pilot | 9.265% | 54 | 53 | 13.12 s |

The E4B pilot raised the observed fidelity lower bound among E4B runs and had fewer playable outcomes than either E4B reference. Its evidence range overlaps E4B DeepSeek 500 and falls below the best local E2B lower bound of 13.830% for rank-32 DeepSeek 1,000. E2B DeepSeek 500 remains the original practical pick with 63 playable outcomes. E4B pilot coverage was 97.947%. One full wish and zero strict matches were verified, with one full-wish and two strict-match outcomes unknown. Successful Offer p90 and p95 were 42.08 s and 45.78 s.

| E4B pilot reference | Fidelity improved | Regressed | Unchanged | Uncertain | Playability gains | Losses |
|---|---:|---:|---:|---:|---:|---:|
| E4B DeepSeek 1,000 | 7 | 5 | 52 | 5 | 6 | 12 |
| E4B DeepSeek 500 | 6 | 5 | 51 | 7 | 6 | 11 |
| E2B BF16 pilot | 7 | 6 | 53 | 3 | 7 | 12 |
