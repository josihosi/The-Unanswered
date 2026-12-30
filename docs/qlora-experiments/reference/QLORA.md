# Repeating the 50-family QLoRA method

Use your own licensed, independently reviewed game transcripts. This companion reproduces the decision masking and batch plan offline and gives the training algorithm. The original corpus, evaluation prompts, trained adapter, infrastructure and private review records are omitted. Different inputs will produce different weights. The published reference is not a one-command GPU trainer.

## Offline check

Run from this directory with Python 3.12. The CLI uses the standard library. It reads local tokens and prints a plan without loading weights or decoding any text.

```sh
python test_plan.py
python qlora_plan.py decisions.jsonl > plan.json
```

Use one UTF-8 JSON object per decision, including masked decisions, in stable transcript order and then chronological turn order. These are the five fields of the reader-facing interchange format.

| Field | Meaning |
|---|---|
| `op` | Current native tool name |
| `repair` | Boolean. The last retained tool result was a rejection. |
| `supervise` | Boolean. This accepted action was explicitly cleared for loss. |
| `input_ids` | Integer array for the complete rendered context plus the current assistant action |
| `prompt_tokens` | Length of the separately rendered generation prefix in tokens |

The CLI checks shape and markers. The data producer must check rights, split isolation, vocabulary, exact template rendering, schema and native acceptance. Freeze the input file and record its digest. Keep related families and source lineages together within a split. Never feed evaluation outputs back into training.

## Constructing each decision

1. Recover the exact system and user messages, offered tools and retained assistant calls paired with the actual tool results by call ID. Use the state visible at that turn. Exclude future feedback and reference answers.
2. Use the model revision below and its chat template with thinking disabled. Pass each tool as a function declaration with the original name and a description formed by appending `"\nStrict JSON Schema\n"` and the full parameters schema to its original description. Serialize that schema with sorted keys, compact separators, UTF-8 characters and no nonfinite values. Preserve tool order.
3. Render history with `add_generation_prompt=True`, then history plus one assistant tool call with `add_generation_prompt=False`. Encode without extra special tokens. Require the prefix IDs to match the start of the full sequence exactly. Check the current call against the offered schema and round-trip accepted calls through the native parser and template. Check that adding the genuine tool result preserves the rendered call.
4. Require a single BOS (2), suffix opening 48, closing pair 49 and 50, and no 51 in the suffix. Reject overlength rows rather than truncating. All history is masked to −100. Supervise the entire cleared suffix including markers. Mask rejected or uncleared actions fully, retaining genuine feedback in later contexts where the game does so.

The original pass covered 151 decisions from 50 families. It supervised 50 weave, three illustrate and 50 offer calls. The other 47 illustrations and one rejected weave were masked. The 103 selected rows totaled 452,838 positions and 8,544 labels, with lengths 3,585–6,726. These figures describe the original run, not acceptance thresholds for another corpus.

## Model and runtime

[google/gemma-4-E2B-it](https://huggingface.co/google/gemma-4-E2B-it/tree/4adf15748de9e1a0097b6274cee9c15836c41c37), revision `4adf15748de9e1a0097b6274cee9c15836c41c37`. Use the matching tokenizer, template and configuration. The model.safetensors SHA256 was `2db5482b20d746879bb3ef79b5203e9075a2e2b98f54ec7c2f281c1477ddc550`.

The run used one NVIDIA A40, Linux x86-64, Python 3.12 and CUDA 12.8. Direct package versions follow. This list omits transitive packages and platform-specific wheel hashes.

```text
torch==2.10.0+cu128
transformers==5.27.1
tokenizers==0.23.3
accelerate==1.16.0
peft==0.22.0
bitsandbytes==0.49.2
safetensors==0.8.0
jsonschema==4.26.0
Jinja2==3.1.6
```

Seed PyTorch with 14627 before model construction. Start from the original base. Use local safetensors, remote code disabled, Hub kernels disabled and one CUDA device. Use BF16, SDPA for text and eager attention for audio and vision. Freeze the base and preserve BF16 embeddings and tied output weights.

Within `model.language_model.layers.<index>`, quantize only the attention q/k/v/o and MLP gate/up/down projections with bitsandbytes 4-bit NF4, double quantization and BF16 compute. Exclude all other linear layers. Verify 35 each of q, o, gate, up and down, and 15 each of k and v. Apply PEFT causal-LM LoRA only to names matching this full regular expression.

```text
model\.language_model\.layers\.\d+\.self_attn\.(?:q_proj|k_proj|v_proj|o_proj)
```

Use rank 8, alpha 16, dropout 0, bias none and FP32 trainables. Verify 200 trainable tensors totaling 2,678,784 parameters. Enable non-reentrant gradient checkpointing for training. Use AdamW with learning rate 0.0001, default betas and epsilon, zero weight decay, foreach disabled and no scheduler.

## One pass

The CLI drops fully masked decisions from optimization, shuffles with Python Random(14627), then moves the first longest row in shuffled order to the front. Next it promotes the first remaining repair, weave, illustrate and offer, in that sequence when present. The rest retain shuffled order. Keep the final partial batch.

Each plan step lists one-based source lines and integer weight numerators and denominator. Use the optional `decision_loss` helper in `qlora_plan.py` with the model prepared above. This is training pseudocode.

```python
model.train()
for step, batch in enumerate(plan["steps"], 1):
    optimizer.zero_grad(set_to_none=True)
    for line, n in zip(batch["lines"], batch["numerators"], strict=True):
        record = source_line(line)
        labels = mask(record)
        assert n == sum(y != -100 for y in labels)
        with torch.autocast("cuda", dtype=torch.bfloat16):
            ce = decision_loss(model, record["input_ids"], labels)
        assert ce.requires_grad and torch.isfinite(ce).item()
        (ce * (n / batch["denominator"])).backward()
    assert all(p.grad is not None for p in trainables)
    norm = torch.nn.utils.clip_grad_norm_(trainables, 1.0, error_if_nonfinite=True)
    assert norm.item() > 0
    optimizer.step()
    if step in checkpoint_steps:
        save_adapter_and_verify(step)
```

For supervised positions j, the helper requests logits at j−1 with caching disabled and computes mean cross-entropy in FP32 against labels at j. Each update averages over its actual target tokens. A long call can receive more weight than a short call.

The original 26 updates used 25 groups of four and a final group of three with 241 labels. Save the adapter at steps 13 and 26 for that schedule. For a different schedule choose midpoint rounded up and final step before training. Use safe serialization without embeddings. Record the config and tensor file digests. Disable gradient checkpointing, load the final adapter locally under a new name, select it, freeze it and compare its exported PEFT state without embeddings to the saved tensors. Require identical keys, shapes, dtypes and exact tensor equality on CPU. Adapter files alone cannot restore optimizer or RNG state.

Compare the base with adapters disabled and the reloaded final adapter on identical reserved starts and decoding settings. Report parsing, game acceptance, equipped offers and witnessed effects separately. A valid tool call alone does not establish that the requested mechanic worked.
