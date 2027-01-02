# Rank comparisons and BF16 pilot

The original rank-8 DeepSeek 500 is the practical baseline from the initial release. Rank-32 DeepSeek 1,000 had the highest observed local fidelity lower bound on the fixed development panel. Rank 64 and the multifactorial pilot scored below rank 32 by the same measure.

| E2B run | Continuous wish accuracy | Playable / 69 | Median successful Offer |
|---|---:|---:|---:|
| Rank 8, DeepSeek 500 | 12.888–15.714% | 63 | 15.06 s |
| Rank 32, DeepSeek 1,000 | 13.830–15.159% | 53 | 14.19 s |
| Rank 64, DeepSeek 1,000 | 12.260–14.362% | 54 | 15.45 s |
| BF16 pilot, epoch 3 | 9.265% | 54 | 13.12 s |
| Luna | 40.028–45.028% | 58 | 23.83 s |

The 69 primary wishes form a development and regression panel. C026 was a separate diagnostic. The ranges reflect incomplete clause evidence. They provide neither sampling confidence intervals nor evidence of fresh-wish generalization.

## Rank-only recipe

Both follow-ups used the same 1,000 DeepSeek examples, 250 updates, source order and seeded shuffle, optimizer, and one-pass recipe as the [original E2B experiment](../RECIPE.md). Rank 32 used alpha 64 and 10,715,136 trainable parameters. Rank 64 used alpha 128 and 21,430,272. Both retained alpha/rank = 2, attention-only LoRA, the NF4 training base, BF16 merge and Q4_K_M deployment. The reported combined debit was $2.891013. The [rank-32 receipt](rank32-receipt.json) and [rank-64 receipt](rank64-receipt.json) record source and artifact hashes and measured fit results.

## BF16 pilot recipe

The pilot used a 900/100 training and validation split with unique spell IDs and disjoint families. The base trained in BF16 with rank 32, alpha 64 and 205 active modules across all seven attention and MLP projection types. It used seed 14627, three epochs, effective batch 16 and microbatch 1, AdamW with peak learning rate 0.0001, cosine decay, nine warmup updates, weight decay 0.01 and gradient clipping at 1. The 171 updates took 73m 07s. The reported debit was $3.271169.

![Training and validation loss fell across the three BF16 pilot epochs](pilot-loss.png)

| Epoch | Training loss | Validation loss |
|---:|---:|---:|
| 1 | 0.10550988 | 0.02164049 |
| 2 | 0.01710435 | 0.01544304 |
| 3 | 0.00991285 | 0.01435333 |

The selection rule chose epoch 3 by minimum held-out supervised-token loss within the pilot. Its deployed model produced 53 timely playable outcomes and regressed on wish fidelity relative to the original DeepSeek arms. The pilot changed precision, projection coverage, data split, schedule and training duration together. The results do not isolate their effects or establish a monotonic relationship between rank, loss and gameplay fidelity. The [pilot receipt](pilot-receipt.json) records exact losses, split checks and artifact digests.

## Reproduce the inputs and inspect the trainer

1. Run `python reproduce.py --arm deepseek-flash --tier 1000 --out splits` from the [release directory](../README.md). This recovers the ordered inputs and supervised masks.
2. Use the [pinned trainer runtime](source/runtime.txt) and [wheel lock](source/training-wheel.lock). For the rank runs, the verified [rank-32 stack](source/stack.py) and [rank-64 stack](source/stack.rank64.py) are the two variants of `stack.py` used by [fit_arm.py](source/fit_arm.py).
3. The exact [pilot trainer](source/pilot.py) and [BF16 stack](source/stack_bf16.py) record the split algorithm, update order and checkpoint selection. The guarded trainer consumes the original admitted envelope, including its manifest and stable IDs. Use the [exact validation slot map](pilot-public-validation-slots.json) to partition the public tensors. Select the 100 listed one-based `frozen_slot` values for validation and keep the remaining 900 rows in released order for training before each epoch shuffle. The released tensors match the originals in slot order. Rehashing anonymized public trace IDs can select a different holdout. A guarded rerun still requires the original admitted envelope. The public receipts provide hashes and counts for comparison. They omit operational logs, private inputs and the evaluation panel. The receipts also pin the export source hashes.

See the [final aggregate](../benchmark/final-aggregate.json), [same-wish comparisons](../benchmark/paired-rank-and-pilot.csv) and [fault analysis](../benchmark/fault-analysis.md).

## Matched E4B BF16 pilot

The E4B pilot used the pinned [E4B base and tokenizer](../e4b/README.md), the same 900/100 slot split, order, seed, target masks and weights, and optimizer schedule as the E2B pilot. It trained 69,763,072 rank-32 parameters across 258 active text projection modules in the seven projection types. There were 171 updates in 105m 08s, with 24.096 GB peak reserved GPU memory and a $5.179699 RunPod debit. No pods remained after archival. The [sanitized execution receipt](e4b-pilot-receipt.json) binds the fit and split to the archived sources and export.

![Held-out supervised-token loss by epoch for both pilots](pilot-validation-loss.png)

| Epoch | E4B training loss | E4B held-out loss | E2B held-out loss |
|---|---:|---:|---:|
| 1 | 0.06817827 | 0.01588429 | 0.02164049 |
| 2 | 0.01147270 | 0.01249205 | 0.01544304 |
| 3 | 0.00669626 | 0.01109062 | 0.01435333 |

Both pilots selected epoch 3 by minimum held-out loss before gameplay evaluation. Only the selected checkpoint from each pilot was tested in-game. The loss curves measure token prediction with pinned model-specific tokenizers. They cannot explain changes in gameplay fidelity or establish that the dataset caused them. See the [matched gameplay comparison](../benchmark/README.md#matched-e4b-pilot) and [loss data](pilot-validation-loss.json).
