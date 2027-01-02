# Community replication supplement

This supplement supports independent review of the released game source and its offline QLoRA reference. It contains a public-projection exporter and a matched-outcome scorer. The toy scoring fixture is fabricated solely to exercise the scorer; it contains no benchmark wish or actual model result.

## Community dataset

The exact [149-row TRAIN-only community projection](community-train-149.jsonl) is available under **CC0 1.0 Universal**, with optional attribution. Read the [dataset card](DATASET.md), [notice](NOTICE.md), and [export manifest](EXPORT-MANIFEST.json). It is a 149-of-395 retained-dialogue subset (24 original offline authored wishes and 125 deterministic project renderer instructions). The historical training run used 88 examples. The code remains MIT.

## Fresh-checkout, no-key smoke test

Clone the public repository, enter this directory, and run these with Python 3.12 or later. They require no Python dependencies, credentials, network, game installation, or GPU. The expected allowlist hash and reviewed row order come from the release manifest. The exporter first produces canonical rows sorted by public ID; the following step restores the reviewed release order and checks the exact released bytes.

```bash
python3 test_release.py
python3 compare_to_luna.py fixtures/offline-score-demo.json
python3 export_reviewed.py \
  --allowlist release-allowlist.json \
  --allowlist-sha256 2b27cbae90144c63a1889ab4e97faaf03c9b6dc0a1f964813b3de3497b50e517 \
  --projections community-train-149.jsonl --output community-train.smoke-canonical.jsonl
python3 - <<'PYTHON'
import hashlib, json
from pathlib import Path
manifest = json.loads(Path("EXPORT-MANIFEST.json").read_text())
rows = {json.loads(line)["row_id"]: line for line in
        Path("community-train.smoke-canonical.jsonl").read_bytes().splitlines(keepends=True)}
data = b"".join(rows[key] for key in manifest["reviewed_row_order"])
assert data == Path("community-train-149.jsonl").read_bytes()
assert hashlib.sha256(data).hexdigest() == manifest["dataset_sha256"]
print(len(rows), manifest["dataset_sha256"])
PYTHON
```

The expected result is 149 rows, SHA-256 `81ea8962390d321529acdb8c636186e5d900a42cf5f374d4078863c1e534fac6`. The old empty `reviewed-projections.jsonl` is an earlier placeholder, not the current release input. The public projection does not contain full retained menus, token rows or action masks. Reconstruct those with a replay using your own approved inputs. Restricted-field and secret-pattern checks are a second line of defense. Review each new exact projection and scope before allowlisting; off-pattern personal information requires independent review.

## Build new, reproducible examples

Start from the public game revision [a1c1d788ba4aa203889fcf030bc02db415346748](https://github.com/josihosi/The-Unanswered/tree/a1c1d788ba4aa203889fcf030bc02db415346748), with Godot 4.7.2 and the public `forge-15.0` protocol. Read the actual legal tool menu at each turn from the game. The public test command is `tools/test.sh -- WishFlow EventFlow IntentRepair Outline` after headless import. The frozen research run reported `forge-15.3` and a supplemental verifier. Treat the archived research traces, the latest detached native witness environment and the public replication checkout as distinct. This repository does not package the exact private research environment.

Generate new stock mechanics before writing wishes. Compare positives with matched absent-trigger, absent-recipient, miss, interruption or lifetime negatives. For each admitted case bind the exact actor, recipient, timing, applied effect and paid outcome. Check the final wording in a fresh exact session, including practice, binding, an earned upgrade, and wave two. Retain actual menu changes and genuine game rejects. A letter, color, slight amount or rewritten voice alone should not count as a new behavior family.

### Credential-free author brief for new synthetic examples

Give a writer only the verified, player-visible mechanical facts and their limits. Write an original wish of at most 400 characters. Never disclose or copy schemas, target tool calls, benchmark wishes or reference answers. Do not add an effect, promise a hit, or use an unexplained implementation term. Ask for one clear wording, then perform independent material, novelty and wording checks. These instructions are a new community recipe rather than a historical prompt transcript.

For a provider-assisted batch, choose an upstream model version and serving route that expressly allow the intended use. Qwen through OpenRouter is a possible research authoring route only after checking the exact current model, provider route and terms. In the archived historical wording evidence both Qwen and DeepSeek appear, with Wafer metadata on exact matches. Provider-assisted text is input prose. Native game calls and outcomes are the training targets and evaluations. Record exact model/route, receipt linkage, timestamp, verified scope and permissions privately. Obtain separate permission to redistribute the exact selected output and any inputs. Distillable status and model-weight license do not supply that permission. Do not log or publish credentials, raw provider output, private wishes, private scenario references, or evaluate-on-train examples.

- [OpenRouter distillable-model catalog](https://openrouter.ai/collections/distillable-models)
- [OpenRouter provider routing](https://openrouter.ai/docs/guides/routing/provider-selection)
- [Wafer terms](https://www.wafer.ai/terms)

These links are references to verify at time of generation and publication. The historical private approval does not represent a new terms decision. Luna is an evaluation arm only.

## Model, tokenizer, mask and trainer

Follow the existing [experiment record and QLoRA reference](../../QLORA-EXPERIMENTS.md) and [offline planner](../reference/QLORA.md). The supervised model is `google/gemma-4-E2B-it` revision `4adf15748de9e1a0097b6274cee9c15836c41c37`. Pin weights, tokenizer and chat template together. The recorded SHA-256 values were:

| Member | SHA-256 |
| --- | --- |
| model.safetensors | `2db5482b20d746879bb3ef79b5203e9075a2e2b98f54ec7c2f281c1477ddc550` |
| tokenizer.json | `ab26b2add729e6f645bd869f228f14190a06615538f3be6f7786f33d13d78ad2` |
| chat_template.jinja | `0a2c8073c878ab1da004bee933a998606537bbb62016310352c7285c3f01c5b5` |

Use actual retained history and current tool declarations. Append the whole compact sorted parameter schema to each description as documented. Render with thinking off. Verify the same tokens at the start of prefix and complete strings, then supervise only the new approved tool suffix. Mask old content, history, tool responses, rejects and nonapproved spans with `-100`. Reject overlong rows or imperfect canonical round trips. The maximum recorded context setting was 131,072.

Historical reference settings: Python 3.12, CUDA 12.8, torch 2.10.0, transformers 5.27.1, tokenizers 0.23.3, accelerate 1.16.0, peft 0.22.0, bitsandbytes 0.49.2, safetensors 0.8.0, jsonschema 4.26.0 and Jinja2 3.1.6. Use the public recipe for wheel installation and record your actual wheel hashes. Historical LoRA used text self-attention q/k/v/o projections, rank 8, alpha 16, dropout 0 and no bias training. Text attention and MLP projections use NF4 with double quantization, BF16 compute and frozen embeddings. Use seed 14627, deterministic shuffled decision order and four unpadded BF16 forwards per optimizer update. Use AdamW with constant 1e-4 learning rate, zero weight decay and global gradient clipping at 1. Divide summed target cross entropy by the optimizer step's target-token count, including short final batches. Report actual source counts, target-token counts, updates, dependency hashes and split for your run separately.

The public planner and this scorer/exporter reproduce their stated local logic. The exact native replay harness, dynamic schema-constrained decoder, GPU trainer, platform-specific full lock, exact historical author prompts and sealed evaluation runner are still private or not verified as exportable. The existing public game itself includes the tool protocol and native test scenarios. Copying loader code or a detached verifier with known held adversarial checks would not make it publication-ready.

## Actual Luna comparison at 500 and 1,000

The 500- and 1,000-example experiments and matched Luna comparison are complete. See the [released training inputs and recipes](../../../reproducibility/e2b-1000/README.md) and the [completed aggregate benchmark report](../../../reproducibility/e2b-1000/benchmark/README.md). The exact evaluation panel cases remain private. For a game check without model inference, see the [native combat replay instructions](../../COMBAT-CHECKS.md).

The toy fixture checks scorer arithmetic on fabricated outcomes and runs without model inference. Keep the 12-case historical development anchor separate from the completed benchmark and any future confirmation panel. Group mechanical siblings and wording variants before splitting. Compare within the same panel and protocol. Keep confirmation cases out of training data, checkpoint selection and decoder tuning. Preserve the 500-example snapshot as the nested base for expansion.

The reference arm is the actual Luna game integration, not an inferred score. Bind a common frozen panel, native build revision, legal menu protocol, initial states and outcomes rubric. Freeze host rules and compare like decoder strata for Gemma. Record Luna's actual tools/provider protocol separately. Each arm has exactly one outcome per frozen start. A clarification without an authorized reply, rejection without recovery, disconnect or cutoff remains part of the denominator. Infrastructure failures are flagged and handled under a predeclared paired policy. No repaired references or rerolls.

For **playable** and **full wish** separately, report the absolute successes over all starts, the paired wins/losses/ties, and `100 × arm successes / Luna successes`. Luna is 100% when its count is nonzero. Ratios may exceed 100%; when Luna scores zero, the ratio for every arm including Luna is N/A. Report strict reference separately, with scorer disagreement visible. Use a pinned gameplay validation rubric beyond valid schema or accepted offer. Consumption and time are separate measures.

Measure elapsed time from opening native receipt to terminal native outcome across all starts with the same boundaries. Report generation debits separately from training, setup and evaluation compute. Retain actual meter receipts privately and label absent cost/timing fields unknown. Exact Luna overlap with the frozen panel must be verified from an archived comparison bundle before reuse. An unrelated historical Luna percentage has no place in this table. Run the scorer only on authorized, matched scores. Fresh hosted evaluation requires the approved scope and budget. This no-key fixture performs no Luna calls, native game replay or GPU training.
