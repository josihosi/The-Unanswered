# QLoRA experiments in The Unanswered

See the [community replication supplement](qlora-experiments/community/README.md) for a no-key scoring fixture, an allow-listed export recipe, and the matched Luna comparison protocol.
Can a small model turn a player's wish into a spell that works in combat? We tried
two changes separately and together. We trained a low-rank adapter on 50 verified
spell families. We also restricted generation to tool calls allowed by the game's
current menu.

Neither stock nor the 50-family adapter produced an offer with ordinary greedy
decoding. With constrained decoding, both produced 9 playable spells on the
same 12 development wishes. The 50-family adapter fulfilled the visible
mechanical request twice. Stock did so zero times.

A follow-up pass trained on 88 dialogues. Under the same constrained decoding
protocol, its final adapter produced 11 playable spells on those 12 starts.
Independent replay scored seven full player-visible requests and five strict
reference matches. See the [88-dialogue follow-up](#88-dialogue-follow-up)
for the measured training run and gameplay results.

## What the counts mean

A prayer is a sequence of decisions. A typical path is `weave` to describe the
interaction, `illustrate` to describe its appearance, then `offer` to propose it.
The game changes the menu after each turn. It can reject a legal-looking choice
because the required target, trigger or effect is unavailable.

| Model and decoder | Replies | Strict calls | Game accepted / rejected | First calls accepted | Playable | Full request | Strict reference |
|---|---:|---:|---:|---:|---:|---:|---:|
| Stock, greedy | 12 | 0 | 0 / 0 | 0/12 | 0/12 | 0/12 | 0/12 |
| 50-family adapter, greedy | 14 | 2 | 2 / 0 | 2/12 | 0/12 | 0/12 | 0/12 |
| Stock, constrained | 46 | 46 | 37 / 9 | 9/12 | 9/12 | 0/12 | 0/12 |
| 50-family adapter, constrained | 33 | 33 | 30 / 3 | 9/12 | 9/12 | 2/12 | 1/12 |

- **Strict call** means one canonical function call with arguments valid for
  that turn. Only parsed calls reached the game. Accepted calls include
  clarifications, declines and intermediate actions.
- **Playable** means the game issued an offer and the harness tried the spell,
  bound it, spent an earned upgrade and completed the next wave. The game
  harness supplied player controls after the offer. The model had to produce
  every design decision itself.
- **Full request** means the recorded behavior satisfied the mechanics stated
  in the player-facing wording. **Strict reference** also requires the
  predefined implementation and independent combat checks. We did not score
  artwork recognizability, enjoyment or exact tool-string equality as gameplay.

With greedy decoding, two tuned openings passed, then both emitted end-of-sequence
instead of choosing a follow-up tool. The other openings failed strict parsing or
validation. No reply reached the generation limit in any arm.

With constraints, stock had five rejected `weave` calls, three rejected
`compose` calls and one rejected `replace_parts`. It recovered from the last
one and reached an offer. Three episodes ended with a valid `ask` and no
scripted player reply. The tuned model took the three-call route nine times.
Its other three openings failed a game check and led to valid declines.
A request for clarification and a decline both count as no offer here.

### What happened in the two successful cases

These descriptions summarize behavior without reproducing the evaluation text.

- A manual sweep frightened an enemy and immobilized enemies in the impact
  area. The tuned spell passed both checks. Stock produced a playable spell
  without establishing that interaction.
- A damaging weapon hit triggered a projectile that charmed an enemy, followed
  by immobilization around the impact. Stock asked for clarification. The tuned
  projectile homed in. The wording allowed that behavior, but the reference
  specified straight flight. We kept the stricter failure.

Across the constrained arms, six wishes were playable in both, three only in
stock and three only in tuned. Only 12 wishes contributed to this comparison.
The four rows are repeated measurements of those same wishes.

## How we built the training set

We started with the mechanics because a persuasive description can hide an
impossible spell. We called this approach inverse generation.

1. Construct candidate spells with the game's own legal tools. Group variants
   by the defining actor, trigger, recipient, action, causal order and consequence.
   Changing the sprite or a numerical parameter alone does not create a new family.
2. Exercise the spell in the game. Check a positive case and a contrast in which
   the cause or eligible recipient is absent. Verify identities, timing and paid
   effects. A generic damage event cannot prove a particular chain.
3. Give a writer a plain description of the verified behavior, without schemas,
   tool names or reference calls. For a replication, write original wishes or
   use material explicitly licensed for this purpose. Keep a record of authorship
   and permissions. The experiment used separately authorized synthetic wording
   and game-derived targets. No redistribution rights are implied.
4. Start a fresh session with the exact final wording. Recompute references to
   the player's words. Capture the actual menu, selected call, call ID, game
   result and retained history each turn. Replay practice, binding, the earned
   upgrade and wave two. Check that the offer describes what actually happened.
   Preserve a rejection only when the game actually returned it.
5. Split before fitting. Keep siblings and shared mechanic roots together.
   Compare text and normalized mechanics across splits, review near-duplicates,
   and record distinct primary and confirmation runs. Keep evaluation cases,
   reference solutions and player data out of training.

The 50 training families yielded 151 decisions. We supervised 50 `weave`,
3 `illustrate` and 50 `offer` calls. The other 47 illustrations reused a neutral
placeholder and received zero loss. One rejected design also received zero loss.
The accepted correction saw the real error in context. The set therefore offered
very little direct practice in illustration, recovery or handling unusual requests.

## Hosted natural-language authoring

The authoring step is not the game decision teacher. Hosted text models drafted
original player wording from candidate-only descriptions of verified game facts;
training call targets and tool feedback were derived from the native game and
validated in actual replays. Original contributor-written natural drafts were
another source, distinct from hosted authoring.

The recorded 28 December 2026 hosted authoring experiment contains 154 candidate
response records across initial and retry batches (not 154 accepted examples,
unique calls or independent families):

| Draft author model | Requested OpenRouter endpoint | Candidate response records |
| --- | --- | ---: |
| `qwen/qwen4-35b-a3b` | `wafer/fp8` | 94 |
| `deepseek/deepseek-v4.1-flash-1214` | `wafer/us` | 60 |

Both batches recorded Wafer as the returned provider. Separately, a later
DeepSeek Flash authoring dispatcher recorded a six-call pilot and 99 standing
attempts, with the requested `wafer/us` route and no fallback. Those are attempt
counts, not corpus admissions. Endpoint-level enforcement was not independently
verified for that later record. Neither the counts nor the routes imply blanket
publication permission.

The earlier recorded requests explicitly selected the provider, prohibited
fallback, required supported parameters and distillable text, denied data
collection, and required zero data retention. Representative historical sampling
settings were temperature 1, top-p 0.95 and reasoning disabled/excluded.
This sanitized example is a reproduction template, not the original private prompt:

```json
{
  "model": "qwen/qwen4-35b-a3b",
  "messages": [
    {"role": "system", "content": "Write one original player wish from supplied observable game facts. Preserve all behavior; no unsupported effects, schemas or tool calls."},
    {"role": "user", "content": "<your independently cleared candidate-only fact card>"}
  ],
  "temperature": 1,
  "top_p": 0.95,
  "reasoning": {"enabled": false, "exclude": true},
  "provider": {
    "only": ["wafer/fp8"],
    "allow_fallbacks": false,
    "require_parameters": true,
    "enforce_distillable_text": true,
    "data_collection": "deny",
    "zdr": true
  },
  "stream": false
}
```

For the other recorded route, substitute the DeepSeek model identifier and
`wafer/us`. Check current endpoint availability and terms, and use your
own `OPENROUTER_API_KEY` environment variable; do not commit credentials.
Record date, requested and returned model/provider, sampling settings, source
lineage, digest, candidate disposition and rights privately. Independently
review material intent and natural phrasing before fresh game replay and
admission; a generated draft is not assumed correct. Preserve real game
feedback and failed-call masking, and verify both effects and real upgrade
outcomes. The offline reference below does not perform any hosted calls.

As checked on 31 December 2026, both
[Qwen4-35B-A3B](https://openrouter.ai/qwen/qwen4-35b-a3b) and
[DeepSeek-V4.1-Flash-1214](https://openrouter.ai/deepseek/deepseek-v4.1-flash-1214)
were listed in [OpenRouter's distillable-models collection](https://openrouter.ai/collections/distillable-models/).
See its [distillation guide](https://openrouter.ai/docs/cookbook/evaluate-and-optimize/distillation)
and [provider routing documentation](https://openrouter.ai/docs/guides/routing/provider-selection).
The published weight licenses are
[Qwen Apache-2.0](https://huggingface.co/Qwen/Qwen4-35B-A3B) and
[DeepSeek MIT](https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1214).
Weight licenses and distillation eligibility are not blanket rights to publicly
redistribute hosted outputs. Consult the applicable
[OpenRouter terms](https://openrouter.ai/terms),
[Wafer terms](https://www.wafer.ai/terms) and model-specific terms;
hosted output rights must be established separately from the weight license.

## Recreating the method

The [offline replication reference](qlora-experiments/reference/QLORA.md) includes a tested Python CLI for masking, deterministic batching and exact token-loss weights using your own decision rows. It is not a GPU trainer, and the optional GPU loss helper has not been separately run in the standalone reference.

### Public starting point

The public [game revision](https://github.com/josihosi/The-Unanswered/tree/a1c1d788ba4aa203889fcf030bc02db415346748)
has the prayer session, tool menus, gameplay and offline tests. On Linux with
Godot Standard 4.7.2 available as `godot` and GNU `timeout` on the path, run
these commands in a fresh checkout.

```bash
git clone https://github.com/josihosi/The-Unanswered.git
cd The-Unanswered
git checkout --detach a1c1d788ba4aa203889fcf030bc02db415346748
godot --headless --single-threaded-scene --path . --import
tools/test.sh -- WishFlow EventFlow IntentRepair Outline
```

Start with [PrayerSession.gd](../scripts/prayer/PrayerSession.gd),
[LunaWire.gd](../scripts/prayer/LunaWire.gd) and [Weave.gd](../scripts/prayer/Weave.gd).
The commands exercise the public game. They do not train or invoke Gemma.
The public `PROMPT_VERSION` constant is `forge-15.0`. Our frozen
experimental checkout used `forge-15.3` and a supplemental native verifier. The exact checkout, data,
training and evaluation harnesses, constrained decoder, raw traces and adapters
are private. The recipe below supports an independent replication with new
examples. Exact replay of our numbers requires those additional artifacts.

### Model and environment

We used [google/gemma-4-E2B-it at revision 4adf15748de9e1a0097b6274cee9c15836c41c37](https://huggingface.co/google/gemma-4-E2B-it/tree/4adf15748de9e1a0097b6274cee9c15836c41c37).
Use the same revision for weights, configuration, tokenizer and chat template.
The model card lists Apache-2.0. Check applicable terms for your own use.

| File | SHA-256 |
|---|---|
| `model.safetensors` (10,246,621,918 bytes) | `2db5482b20d746879bb3ef79b5203e9075a2e2b98f54ec7c2f281c1477ddc550` |
| `tokenizer.json` | `ab26b2add729e6f645bd869f228f14190a06615538f3be6f7786f33d13d78ad2` |
| `chat_template.jinja` | `0a2c8073c878ab1da004bee933a998606537bbb62016310352c7285c3f01c5b5` |

We used one NVIDIA A40 (48 GB) for the original pass and one NVIDIA H100 HBM3
(80 GB) for the follow-up. Both ran on Linux x86-64, Python 3.12 and CUDA 12.8
with these packages.

```text
torch==2.10.0
transformers==5.27.1
tokenizers==0.23.3
accelerate==1.16.0
peft==0.22.0
bitsandbytes==0.49.2
safetensors==0.8.0
jsonschema==4.26.0
Jinja2==3.1.6
```

Set `USE_HUB_KERNELS=NO` before importing Transformers. Load the verified local
snapshot with `AutoModelForCausalLM`, `trust_remote_code=False` and safetensors.
Use PyTorch SDPA for text. The versions above identify the main dependencies. Platform-specific
wheel hashes and transitive dependencies are omitted.

### Prepare a decision row

Use the pinned template with thinking disabled. Pass the system instructions,
current user state and only the history retained by the game. Pair each assistant
call immediately with its tool result by ID and name. Pass function arguments as
a mapping. To prevent the template from dropping schema constraints, each tool
declaration used its name and a description formed by appending
`\nStrict JSON Schema\n` and the entire compact, sorted JSON parameter schema
to the original description.

Render the inference prefix with `add_generation_prompt=True`. Render the same
messages plus the intended assistant call with that flag off. Require exact
token-prefix equality. Mask the entire prefix with `-100` and supervise just the
new suffix. Prior calls, errors, returned data and instructions receive no loss.
For excluded actions mask the entire row and keep the genuine history for later
decisions.

The [pinned template](https://huggingface.co/google/gemma-4-E2B-it/blob/4adf15748de9e1a0097b6274cee9c15836c41c37/chat_template.jinja)
produces a suffix that starts with `<|tool_call>call:` and ends with
`<tool_call|><|tool_response>` (opening ID 48, closing IDs 49 and 50).
The final marker opens the result slot. The game supplies the result.
Require one call, an exact parse/render round trip and strict validation against
the current schema. Reject a prefix mismatch or an overlong example rather than
truncating history. The configured text limit was 131,072 tokens. Our supervised
sequences ranged from 3,585 to 6,726, with median 4,518 and p95 5,146.

### Fit one pass

- Quantize only the text attention projections and MLP gate, up and down
  projections using bitsandbytes NF4, double quantization and BF16 compute.
  Keep frozen token and per-layer embedding tables in BF16. Verify the selected
  modules after loading. The snapshot had 5,104,297,504 parameters in total,
  of which 1,835,532,288 were quantized.
- Attach PEFT LoRA only to text self-attention `q_proj`, `k_proj`, `v_proj` and
  `o_proj` where present. We counted 35 query, 15 key, 15 value and 35 output
  projections. Rank 8, alpha 16, dropout 0, no bias training. Exactly 2,678,784
  FP32 parameters were trainable.
- Set the PyTorch seed to 14627 before model construction. Shuffle approved
  decision indices with Python `random.Random(14627)`. Move the longest first,
  then the first remaining example of each available category in order
  (repair, weave, illustrate, offer). Preserve the remaining shuffled order.
- Use BF16 autocast, non-reentrant gradient checkpointing, no training cache,
  one unpadded decision per forward pass, and four decisions per optimizer step.
  AdamW used constant learning rate `1e-4`, zero weight decay, default betas
  and epsilon, `foreach=False`, and global gradient norm clipping at 1.

The following is pseudocode for the loss. Each target at position `j` is
predicted at `j - 1`. Sparse projection avoids computing vocabulary logits for
the entire prefix.

```python
for batch in chunks(ordered_supervised_rows, 4):
    optimizer.zero_grad(set_to_none=True)
    denominator = sum(row.target_count for row in batch)
    for row in batch:
        j = nonzero_positions(row.labels != -100)
        with torch.autocast("cuda", dtype=torch.bfloat16):
            logits = model(input_ids=row.ids[None, :],
                           logits_to_keep=j - 1, use_cache=False).logits[0]
            loss = cross_entropy(logits.float(), row.labels[j], reduction="sum")
        (loss / denominator).backward()
    clip_grad_norm_(trainable_parameters, 1.0, error_if_nonfinite=True)
    optimizer.step()
```

The initial three-update smoke checked gradients, transfer and reload. We then
started fresh from the original base. The full pass processed **452,838 token
positions including repeated context**, with **8,544 target tokens** in
25 groups of four decisions and a final group of three. At steps 13 and 26 each
adapter tensor file was 10,744,440 bytes, plus a 1,163-byte configuration.
We reloaded the final adapter and checked all 200 trainable tensors for exact
equality. These adapter exports omit optimizer state and cannot resume AdamW
exactly.

On five separate fixed development decisions the reloaded adapter went from
zero to three valid calls, one matching the reference. That motivated testing
complete sessions. A correct first decision does not guarantee a usable offer.

### Compare the four arms

1. Freeze new development families and mechanical criteria before generation.
   Use independent game sessions with the same opening state in all arms. Our
   harness ran at 60 Hz with run seed `1811587497`. Feed only the current
   prompt and legal declarations to the model. Keep reference calls, controls
   and scoring criteria outside the model process.
2. Cross stock NF4 versus the reloaded step-26 adapter with ordinary versus
   constrained greedy decoding. Use one beam, no sampling, a 768-new-token
   limit per decision, stop IDs `[1, 106, 50]`, pad ID 0 and a 20-decision
   game limit. Record cutoffs separately.
3. For constrained decoding, rebuild a tokenizer-aware grammar for **every**
   menu. At each token allow continuations of any canonical call still possible.
   Our implementation covered closed all-required objects, bounded arrays,
   local acyclic references, `anyOf`, bounded integers, booleans and a restricted
   literal vocabulary. Fail the menu on unsupported schema features. This is a
   subset of JSON Schema. Validate the final suffix independently in both arms.
4. Dispatch each valid call through the game. Preserve rejects and return the
   real feedback on the next turn. Never inject a reference continuation, fix
   malformed text or reroll a failure. End an unanswered clarification as such.
   An early stock run stopped on a harness error after a native context change.
   The corrected evaluator checked the exact wording in both context formats.
   Only the complete rerun contributes to the table.
5. Replay the calls independently. Check the initiating event, actor, target,
   timing, follow-up and consequence in practice and after equipping. Compare
   two positive layouts with matching negatives such as withholding a trigger
   or removing an eligible target. Score visible requirements separately from
   stricter reference details. Keep the denominator at all starts.

## 88-dialogue follow-up

The follow-up started fresh from the original base. It retained the exact
original masks and added 38 reviewed three-decision dialogues. Some additions
share mechanics lineages, so the unit here is the dialogue. Related examples
stayed grouped during split checks. The fit used the same seed, quantization,
LoRA targets, optimizer and token-normalized objective described above.

| Training measure | 50-family pass | 88-dialogue pass |
|---|---:|---:|
| Supervised weave / illustrate / offer actions | 50 / 3 / 50 | 88 / 41 / 88 |
| Supervised actions | 103 | 217 |
| Target tokens | 8,544 | 27,718 |
| Input positions including repeated context | 452,838 | 1,030,206 |
| Longest supervised sequence | 6,726 | 6,872 |
| Optimizer updates | 26 | 55 |
| Optimizer time | 318.74 s | 222.17 s |
| Peak allocated / reserved CUDA memory during updates | 9.47 / 9.97 GiB | 9.62 / 12.64 GiB |
| GPU | A40 48 GB | H100 HBM3 80 GB |

The 55 updates comprised 54 batches of four decisions and a final batch of
one. We saved at steps 1, 28 and 55, verified the transferred files and
reloaded step 55 with identical adapter tensors. Token-weighted training
cross-entropy across all updates was 0.278. The sum of optimizer intervals was
222.17 s. The trainer took 309.84 s including model load, checkpoint transfer
and five paired greedy probes. Training loss measures fit to the supervised
suffixes.

The new corpus changed both the amount and composition of supervision. Across
updates, illustration's average share of the token-loss coefficients rose
from 5.55% to 38.79%. The other shares in the 88-dialogue pass were 44.77% for
weave and 16.44% for offer. Package pins were held fixed across runs, while
the GPU changed. These measurements do not isolate the effect of corpus size
or establish an A40-to-H100 performance comparison.

### Repeating the setup

Use the [offline planning CLI](qlora-experiments/reference/QLORA.md) with token
rows from your own licensed and verified transcripts, in stable session and
turn order. This example assumes an x86-64 Linux host with Python 3.12 and a
CUDA-capable GPU with native BF16 support.

```bash
python3.12 -m venv .venv
. .venv/bin/activate
python -m pip install 'torch==2.10.0+cu128' \
  --index-url https://download.pytorch.org/whl/cu128
python -m pip install 'transformers==5.27.1' 'tokenizers==0.23.3' \
  'accelerate==1.16.0' 'peft==0.22.0' 'bitsandbytes==0.49.2' \
  'safetensors==0.8.0' 'jsonschema==4.26.0' 'Jinja2==3.1.6'
python docs/qlora-experiments/reference/test_plan.py
python docs/qlora-experiments/reference/qlora_plan.py \
  /path/to/own-decisions.jsonl > /path/to/own-plan.json
```

For the actual run, we verified the local model snapshot against the hashes
above, installed from platform-specific wheel locks and disabled Hub kernels.
The H100 check required a single visible device with native BF16 support and
more than 72 GiB visible memory. Before fitting, record the snapshot,
transitive dependencies, corpus and plan digests. Run the GPU algorithm above
with the printed batch order and weights. This repository provides the
offline planner and training pseudocode. Exact reproduction of our numerical
results also requires the private corpus and harness.

### Repeated development panel

On five separate fixed greedy development decisions, the 88-dialogue adapter
produced 5/5 valid calls and 1/5 exact call matches. The paired stock model
scored 0/5 on both. These probes assess individual calls.

We then ran the final adapter with the existing constrained decoder and strict
parser on the same 12 starts used in the archived constrained runs. The native
game supplied every reply and rejection. The follow-up produced 41 valid calls,
35 accepted and six rejected. All 12 initial weave calls were accepted. Eleven
cases made an offer, bound the spell and reached wave two. The other case
encountered six rejections and declined. There were no parser failures or
generation cutoffs.

| Constrained model | Replies | Accepted / rejected | Playable | Full request | Strict reference |
|---|---:|---:|---:|---:|---:|
| Archived stock | 46 | 37 / 9 | 9/12 | 0/12 | 0/12 |
| Archived 50-family adapter | 33 | 30 / 3 | 9/12 | 2/12 | 1/12 |
| 88-dialogue adapter | 41 | 35 / 6 | 11/12 | 7/12 | 5/12 |

Independent replay decoded all 41 responses with zero cutoffs and reproduced
all 53 native states after excluding elapsed time. Of the 12 cases, seven
fulfilled the player-visible wording, four produced partial results, and one
ended in a decline. The two requests fulfilled by the 50-family adapter were
also fulfilled by the 88-dialogue adapter.

Six receipts carried the game's native match flag. Independent scoring reported
seven full requests and five strict reference matches. For example, one spell
demonstrated the requested movement, panic, delayed field and four poison
payments. Its first contact came before the minimum travel distance specified
by the frozen reference, so that case earned full-request credit only.

The follow-up used the context-handling correction from the completed stock
run. The archived models generated on A40 and the follow-up on H100. This is
a repeated development comparison, and the measured changes apply to these
12 starts.

Median time from the opening native receipt to the native receipt for an
accepted offer was 47.73 s across the 11 successful sessions. Median reply
latency was 8.54 s across all 41 replies. Both timings include harness and
transport overhead. Earlier timings used different boundaries, so a speed
comparison would require matched measurements.

The successful training allocation ran for roughly 16 minutes and the
follow-up evaluation allocation for roughly 21 minutes, including setup.
Recorded allocation debits were $1.1084 for training and $1.3537 for
evaluation. Both pods were deleted, the provider returned 404 for each, and
inventory checks showed zero active pods. Itemized billing was still pending
when we recorded the debits.

## Original run cost and the next experiment

The 26 updates took **318.74 seconds** in total. Peak PyTorch memory during
updates was **9.47 GiB allocated** and **9.97 GiB reserved**. The measured A40
rate was **$0.59/hour**. At that rate the updates account for about **$0.052**
and the successful full-pass allocation (about 712 seconds including setup,
probes and cleanup) about **$0.117**. These are time-based compute estimates.
They exclude other attempts, data preparation and separate evaluations. They
are not a reconciled project bill.

For the nine successful stock constrained sessions, the median time from the
first request to the reply that yielded an offer was 50.401 s (32.103–96.347 s).
The median through terminal game validation for those nine was 67.149 s.
These are harness timings including replay overhead. The tuned run lacked a
comparable clock, so we cannot claim a speedup.

**A 500-example mixed-curriculum pass is planned, not trained.** Cycling the recorded lengths for
one weave, illustration and offer per family projects 1,500 decisions,
6,998,486 positions, 195,494 targets and 375 updates. Linear extrapolation gives
about 82 minutes of updates or 89 minutes with setup, roughly $0.87 at the same
rate. Scaling update time by 0.8–1.3 gives 72–113 minutes including overhead.
That range is a sensitivity check, not a confidence interval.

The main uncertainty is what the larger run would teach. Averaging each tool's
fraction of target tokens across updates gives 66.20% weave, 5.55% illustration
and 28.24% offer in the measured run. The projection shifts those shares to
34.74%, 52.93% and 12.34%. It extrapolates from **three** approved illustrations.
These shares describe loss coefficients, not measured gradient contributions.
Recompute them on real approved data, check the longest rows on hardware and
freeze the objective before fitting. Evaluate on new families kept outside
training and model selection. The key question is whether the model preserves
the requested interaction more often once it can reliably finish a turn.

## Corpus and evaluation status (31 December 2026)

The earlier sections record completed experiments. The current larger corpus
is being assembled; no 500-example or 1,000-example adapter has been fitted.

| Corpus status | Dialogues / examples |
| --- | ---: |
| Natural dialogues in the completed historical run (included below) | 88 |
| Verified natural-language dialogues in the current training corpus | 270 |
| Verified mechanically explicit training examples in that corpus | 125 |
| **Current verified total** | **395** |

Only 88 dialogues have actually been trained to date. The 88 are included
in the 270; do not add them to the total. The next target is 500 examples
(375 natural-language and 125 mechanically explicit), followed by an evaluation
and then a 1,000-example run, even if the development panel reaches 12/12.
Both larger runs are planned, not results. The goal is to characterize the
learning curve and possible saturation, not merely to clear the small panel.

### Mixed curriculum

Continue to generate from legal, native mechanics first. Use natural requests
to teach the mapping from player language; use mechanically explicit examples
to cover precisely specified interactions, including less common combinations.
Both tracks need evidence of the actual behavior and the same strict
decision-row checks described above. Keep real intermediate tool feedback and
verify the complete journey, including the earned upgrade. Do not mask a
failed call as a successful target.

The units differ: a new wording or dialogue may share a mechanical lineage
with an existing example. This can be useful within the training split, but
does not by itself establish an independent family. Track language/source
provenance and mechanics signatures separately, keep related evaluation cases
out of training, and document uncertainty rather than inventing it away.

### Expanded evaluation ladder

The measured comparison is still the repeated 12-wish development panel
reported above. For subsequent runs, the comparison will be expanded:

1. Retain the same 12-case anchor; report playable, full request and strict
   reference outcomes separately at the same denominator.
2. Run a balanced 25-case expansion first (five from each benchmark category).
3. Expand to the 69 primary historical regression cases in the earlier
   70-wish community-inspired benchmark. One case is retained as a separate
   overlap diagnostic rather than contributing to the primary score. The
   audit found no exact or normalized text matches in the admitted corpus,
   but close interaction overlap, shared mechanics and limited historical
   provenance mean this is not clean independent testing.
4. Reserve a separately sourced and frozen 24-case blind confirmation panel.
   Do not use it to pick training data, checkpoints or decoding rules.

Compare stock E2B, the historical 50/88 checkpoints (with their earlier-run
conditions stated), the matched 500/1,000 checkpoints, and Luna on the same
paired cases. Report absolute playable and full-request counts (and strict
reference counts where the matched rubric applies), each as x/N. Within each
metric, report E2B as 100 × E2B count / Luna count; Luna is the 100% relative
reference only when its denominator is nonzero (otherwise N/A). This is
relative performance, not a claim that Luna solves every request. Report paired
case wins, losses and ties for each metric with the common denominator. Report
cost and latency against consistent observation boundaries and the small-sample
limitations or uncertainty intervals. Keep the 69-case regression, the separate
diagnostic and sealed 24-case confirmation distinct; do not disclose the sealed
case text or solutions or tune on its outcomes.

These are planned evaluations, not measured outcomes. The earlier community
benchmark has already influenced development, even when its wording is absent
from training. Report its results as regression, never as untouched held-out
generalization. For each model comparison, hold the game revision, legal
menus, decoding protocol, seed and observation boundaries fixed where possible;
record any deliberate changes. Re-run the game-confirmation path and assess
appearance separately rather than accepting schema validity as success.

The public reference remains an independent replication recipe using your own
authorized examples. The complete current research corpus is maintained outside
this public repository. No actual corpus or raw private dialogues, provider
transcripts, adapters, evaluation prompts or reference solutions are published
here. A future training-only dataset release requires exact per-row clearance,
source provenance, a dataset card and a separately designated data license;
only material with established redistribution rights can be released. The MIT
source license does not license hosted output or model weights. See the
[data notice](../notices/DATASETS.md) and [model notice](../notices/MODELS.md).
