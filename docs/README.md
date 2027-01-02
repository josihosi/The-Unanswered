# Development and research

Start with the [player guide](PLAY.md) to see how a prayer works in the arena, or [run the game from source](DEVELOPMENT.md#run-from-source). For the model comparison, jump to [results and reproduction](#results-and-reproduction). If you’re working on the code, read the [branch and testing instructions](#for-coding-agents).

| Document | What it covers |
| --- | --- |
| [Player guide](PLAY.md) | Controls, prayer, local play and optional API setup on the default branch. |
| [Development guide](DEVELOPMENT.md) | Godot setup, reproducible Linux export, headless checks and optional metered live checks. |
| [Spell engine and prayer architecture](ENGINE.md) | Tool-call flow, bounded spell graphs, combat receipts, sprites, binding and upgrade validation. |
| [Combat checks and replay](COMBAT-CHECKS.md) | Native measurements, first-attempt evaluation and replay. |
| [Game design document](GAME_DESIGN_DOCUMENT.md) | The design and its development history. |
| [QLoRA experiments](QLORA-EXPERIMENTS.md) | Inverse generation of training data, masking and training specifications, measured model comparisons, and evaluation roadmap. |
| [Offline QLoRA reference](qlora-experiments/reference/QLORA.md) | Tested planning and loss-weight reference; not a complete GPU training harness. |
| [Asset](../notices/ASSETS.md), [model](../notices/MODELS.md), [runtime](../notices/RUNTIME.md) and [data](../notices/DATASETS.md) notices | Attribution and distribution boundaries. |

## Results and reproduction

The [final 22-arm report](../reproducibility/e2b-1000/benchmark/README.md#final-22-arm-closeout) compares how closely each spell matched the request, whether it was playable and how long the player waited. We tested each model on the same 69 wishes during development. A spell could work in combat and still miss the part the player cared about.

- **Compare runs.** See the [wish fidelity plot](../reproducibility/e2b-1000/benchmark/wish-fidelity-vs-dataset-size.svg), [aggregate scores](../reproducibility/e2b-1000/benchmark/final-aggregate.json), [changes on the same wishes](../reproducibility/e2b-1000/benchmark/README.md#same-wish-changes) and [failure analysis](../reproducibility/e2b-1000/benchmark/fault-analysis.md).
- **Recreate the inputs.** The [3,000 released rows](../reproducibility/e2b-1000/data/) cover the same 1,000 spells three times. DeepSeek, Mistral and Qwen supplied the wording through routes that permitted distillation. See [exact teacher models, providers and wording exceptions](../reproducibility/e2b-1000/README.md). The game supplied the accepted spell actions. [Rebuild the ordered splits](../reproducibility/e2b-1000/README.md#recreate-the-training-inputs) or inspect the [E4B token conversion](../reproducibility/e2b-1000/e4b/README.md).
- **Trace the training decisions.** Start with the [original E2B recipe](../reproducibility/e2b-1000/RECIPE.md), then see [rank comparisons, pilot settings and checkpoint selection](../reproducibility/e2b-1000/follow-up/README.md) and the [follow-up source files](../reproducibility/e2b-1000/follow-up/source/).

### Model downloads

[Gemma 4 E2B](https://huggingface.co/JosiHosi/the-unanswered-e2b/tree/a0c8734b4ec65ea5b2bb28ae217db9afbfc60da2) · [Gemma 4 E4B](https://huggingface.co/JosiHosi/the-unanswered-e4b/tree/af89d7a23c8ce57f3f9ebf32755b70abeae9459e) · [Selected E4B BF16 pilot adapter and config](https://huggingface.co/JosiHosi/the-unanswered-e4b/tree/af89d7a23c8ce57f3f9ebf32755b70abeae9459e/1000/deepseek-bf16-pilot)

The linked Hugging Face releases include **19 LoRA adapters** that require the matching Gemma base model. For inference in a compatible runtime, choose one of the **three merged Q4 GGUFs** in the [E2B downloads](https://huggingface.co/JosiHosi/the-unanswered-e2b/tree/a0c8734b4ec65ea5b2bb28ae217db9afbfc60da2/gguf) or [E4B downloads](https://huggingface.co/JosiHosi/the-unanswered-e4b/tree/af89d7a23c8ce57f3f9ebf32755b70abeae9459e/gguf).

The public game uses Luna for custom prayers. The [offline model demonstration](../reproducibility/e2b-1000/README.md#offline-game-smoke-test) used a separate integration patch. This branch cannot load a GGUF file directly.

## For coding agents

Read the appropriate guide and inspect the actual source on the branch that
you are changing before relying on behavior described in documentation.

- The public default branch is the original arena prototype. The developing
  [game-fidelity branch](https://github.com/josihosi/The-Unanswered/tree/feature/game-fidelity)
  contains a newer campaign and contributor skills:
  [design principles](https://github.com/josihosi/The-Unanswered/blob/feature/game-fidelity/.agents/skills/design-principles/SKILL.md),
  [project goals](https://github.com/josihosi/The-Unanswered/blob/feature/game-fidelity/.agents/skills/project-goals/SKILL.md)
  and [empirical research](https://github.com/josihosi/The-Unanswered/blob/feature/game-fidelity/.agents/skills/empirical-research/SKILL.md).
  See its [campaign design](https://github.com/josihosi/The-Unanswered/blob/feature/game-fidelity/docs/FIDELITY.md)
  and [native playtest evidence](https://github.com/josihosi/The-Unanswered/blob/feature/game-fidelity/docs/FIDELITY-PLAYTEST.md).
  Do not assume those features have reached the default branch.
- Prefer existing, typed spell and combat components. The game is the authority
  for validation, cost and effects; a model proposes decisions, not arbitrary
  executable code or damage awards.
- Test the actual player-facing route, including the equipped spell, not merely
  accepted tool calls. Keep offline/scripted evidence separate from live model
  ability and mark what native checks cannot establish, such as visual fidelity.
- Keep private player text, API keys, raw provider output, private training or
  evaluation artifacts and infrastructure details out of commits. Never use
  evaluation answers as training targets. Run paid tests only with explicit
  authorization and a known limit.
- Pin the commit and model/data revisions for experiment claims. Keep narrow
  changes independently reviewable and do not claim a development comparison
  proves generalization.

The game and reference material are research code, not a finished product.

## Attribution

The repository preserves [Brotato Mini](https://github.com/BLXCKBXXST/brotato-mini)
by BLXCKBXXST at commit `ab52774144f321c5e68336f6a8bf4dbc2d56a734`, via
The Unanswered at commit `ba5df2d2e721514087f50ad84863f8242de72862`, with its
Git history. The upstream [README](../README.upstream.md), [MIT license](../LICENSE)
and [CC0 credits](../assets/CREDITS.md) remain part of the repository.
