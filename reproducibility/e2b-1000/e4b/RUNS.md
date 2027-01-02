# E4B training and export

All three DeepSeek E4B fits and their merged GGUF exports completed and were archived. Each fit started from the pinned Gemma 4 E4B IT base and used one pass over the corresponding admitted prefix. The table reports measured optimizer-update time and target-weighted training loss. Final grades are in the [combined benchmark report](../benchmark/README.md).

| Training rows | Updates | Token positions | Supervised tokens | Update time | Training loss |
|---:|---:|---:|---:|---:|---:|
| 250 | 63 | 1,082,333 | 31,915 | 527.279 s | 0.0985434 |
| 500 | 125 | 2,170,975 | 66,828 | 1,059.870 s | 0.0667249 |
| 1,000 | 250 | 4,353,036 | 135,858 | 2,130.377 s | 0.0438201 |

The fit configuration required one NVIDIA A100-SXM4 80 GB GPU. It used NF4 with double quantization and BF16 compute, rank 8 text-attention LoRA with alpha 16 and zero dropout, and 4,538,368 trainable parameters. AdamW used a learning rate of 0.0001, zero weight decay, and gradient clipping at norm 1. The seed was 14627. Each update accumulated up to four decisions, weighted by the number of supervised Weave tokens.

The stock weights were pinned to `google/gemma-4-E4B-it` revision `4ecc2ba63bcac23ba4a767fc87025b1450f84c9c`. The export converted the stock model and the merged adapters through BF16 GGUF to Q4_K_M using llama.cpp revision `1eaa3059aaa0c7d61c950bf6a35657cec2582816`. The [execution manifest](execution.json) records the stock and three merged export digests and the verified receipt digests.

Reported GPU spend was $4.63972 for the three adapter runs, including training, export, and transport, and $0.706935 for stock preparation. The reported total was approximately $5.35. Zero paid pods remained active after archival.

## Benchmark instrumentation

The initial stock evaluation produced 33 invalid instrument records and zero actual native observations. Those records were excluded. The separate evaluation harness corrected the model identity to `local.e4b`, which was used for the actual stock run and subsequent E4B runs. The common evaluation settings and rubric stayed fixed. No native quality observation was rerun because of this correction.
