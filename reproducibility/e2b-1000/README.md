# The Unanswered E2B training data

Three matched training sets pair the same 1,000 ordered game spell slots with DeepSeek, Mistral, and Qwen wording. Each arm contains 1,000 accepted, supervised Weave decisions. The 125-, 250-, and 500-row experiments use the corresponding prefix of each arm. This release supplements the existing historical 149-example supplement.

| Arm | Requested model | Resolved model | Provider route | Supervised tokens |
|---|---|---|---|---:|
| DeepSeek | `deepseek/deepseek-v4.1-flash-1017` | `deepseek/deepseek-v4.1-flash-20261017` | Wafer US via OpenRouter | 135,858 |
| Mistral | `mistralai/mistral-5-flash` | `mistralai/mistral-5-flash-20261217` | Mistral ZDR via OpenRouter | 135,862 |
| Qwen | `qwen/qwen4-35b-a3b` | `qwen/qwen4-35b-a3b-20261203` | Wafer FP8 via OpenRouter | 135,890 |

The teacher supplied the player wording. The game and the reviewed native capture process supplied the target Weave call and accepted tool evidence. Provider and model names above come from the author receipts. Qwen slot 58 is a deterministic post-edit of a teacher draft. Mistral slot 404 is a stock input-filter normalization of the teacher response. Row-level source attribution and those exceptions are recorded in the wording files.

## Recreate the training inputs

From this directory, run the following command with Python 3.12 or newer.

```bash
python reproduce.py --out splits
```

The command verifies the checksums, ordered spell roster, and every stored loss mask, then writes each arm and tier as JSONL. Use `--arm qwen-a3b --tier 500` to write an individual split. The public JSONL preserves the exact input IDs, labels, target boundaries, row order, and semantic flags used by the CPU releases. It uses a stable public trace ID in place of the internal capture ID and omits private menu and receipt identifiers. Checksums distinguish the original trainer stream from the released public envelope.

- `data/*.train.jsonl.gz` contains one tokenized decision per line. `input_ids` and `labels` have the same length. Positions before `prompt_tokens` are masked with `-100`. The half-open `target_span` is the accepted Weave suffix. Evaluate shifted causal cross-entropy against those suffix positions.
- `data/*.wordings.jsonl.gz` contains the exact frozen opening, spell and mechanics identity, and source attribution. Join each file to its tensor stream by arm and ordered slot.
- `manifest.json` includes archive and prefix hashes, supervised token counts, and the base-model and tokenizer pins. The frozen source-roster SHA covers the private roster from which the public wording files were exported.

## Selection and native evidence

Candidates used project-authored fictional gameplay specifications and separate teacher requests. The review paired literal wording with the matching native Weave parse, grounded citations, real feedback, Offer, Practice, and Bind. Defining effects were checked with native witnesses, including prior paid-hit and recipient evidence where activation depended on a different equipped spell. Equivalent contexts can share a verified mechanical witness, while wording and tool-call receipts remain specific to each example.

Only accepted Weave targets carry labels. Illustrate and Offer were supporting steps in the capture workflow. Input IDs and labels were exported without truncation from the pinned Gemma 4 E2B tokenizer. The exporter accepts up to 8,192 tokens per decision. The longest released decision is 5,200 tokens.

The final 3,000 frozen wordings passed the custodian's literal and normalized comparison against the 70-case historical and 24-case sealed panels with zero matches. That screen measures exact and normalized overlap. Benchmark inputs, benchmark outputs, protected fingerprints, account and billing metadata, and raw run or provider receipts are excluded. The bundle contains training data and aggregate study provenance.

## Model and recipe

The pinned base model is [Gemma 4 E2B IT](https://huggingface.co/google/gemma-4-E2B-it/tree/4adf15748de9e1a0097b6274cee9c15836c41c37). See [RECIPE.md](RECIPE.md) for the trainer and recorded runtime, and [RUNS.md](RUNS.md) for measured training aggregates. This bundle does not include model weights.

## Benchmark results and E4B follow-up

The [combined E2B and E4B benchmark report](benchmark/README.md) includes accuracy, latency, and the final 22-arm aggregate. The [scientific closeout](follow-up/README.md) documents the rank-only comparisons and BF16 pilot. The [E4B CPU projection](e4b/README.md) reproduces the selected DeepSeek arm with the pinned E4B tokenizer and preserves the nested training sets. [E4B runs](e4b/RUNS.md) records the completed fits and exports.

## Licenses

- [CC0 1.0](LICENSE-DATA-CC0.txt) applies to the dataset material that the project is authorized to dedicate. Provider attribution and provenance remain documented.
- The reproduction scripts use the project's [MIT license](LICENSE-CODE-MIT.txt).
- Google's base model and derivatives use the applicable [Apache 2.0 terms](LICENSE-UPSTREAM-APACHE-2.0.txt). A later model release should preserve upstream attribution and identify fine-tuning, merges, and quantization as modifications.

### Offline game smoke test

A fresh starlight wish produced an automatic aether Bolt using the public DeepSeek 500 GGUF pinned by SHA-256 prefix `c94e6579`. The spell was equipped and exercised in native combat, earning XP and reaching level 2 with zero API calls. This verification used product source `3da6e87e` with a private, unpublished integration patch. Running that GGUF in the game requires the integration patch.
