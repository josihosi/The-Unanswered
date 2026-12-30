# Development and research

This is the technical starting point for contributors and coding agents.
The root README is intentionally a short introduction for people curious
about the experiment, not a maintainer manual.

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
