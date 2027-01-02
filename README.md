# The Unanswered

**Imagine a roguelite where your build starts with a prayer.**

The Unanswered is an experimental arena survival game built in Godot. Rather
than just choosing a spell from a fixed list, you describe what you want to
happen. The idea is to turn that wish into something you can actually use
in combat, complete with its own behavior, appearance and upgrades. An optional
AI connection interprets the request, while the game's spell and combat engines
run locally.

**Public local model releases** · [Gemma 4 E2B](https://huggingface.co/JosiHosi/the-unanswered-e2b/tree/a0c8734b4ec65ea5b2bb28ae217db9afbfc60da2) · [Gemma 4 E4B](https://huggingface.co/JosiHosi/the-unanswered-e4b/tree/af89d7a23c8ce57f3f9ebf32755b70abeae9459e) · [Selected E4B BF16 pilot adapter and config](https://huggingface.co/JosiHosi/the-unanswered-e4b/tree/af89d7a23c8ce57f3f9ebf32755b70abeae9459e/1000/deepseek-bf16-pilot)

[Reproduce the E2B and E4B experiments](reproducibility/e2b-1000/README.md) or read the [final 22-arm benchmark and closeout](reproducibility/e2b-1000/benchmark/README.md#final-22-arm-closeout).

The release contains **3,000 training rows** across three matched wording sets
for the same 1,000 spells. See the [datasets and teacher model/provider provenance](reproducibility/e2b-1000/README.md),
[training methods and checkpoint selection](reproducibility/e2b-1000/follow-up/README.md),
and [benchmark plots and detailed scores](reproducibility/e2b-1000/benchmark/README.md#final-22-arm-closeout).

[![Observed wish fidelity by dataset size on the fixed development panel](reproducibility/e2b-1000/benchmark/wish-fidelity-vs-dataset-size.png)](reproducibility/e2b-1000/benchmark/README.md#final-22-arm-closeout)

*Points are midpoints of incomplete-evidence bounds. Each BF16 pilot used 900 training and 100 validation rows from the 1,000-row pool. Several settings changed between the NF4 rank-8 and BF16 rank-32 recipes.*


## Five prayers

[![Five Prayers: a look at the game's spell creations](docs/media/five-prayers-poster.png)](docs/media/five-prayers.mp4)

[Watch the video (MP4)](docs/media/five-prayers.mp4)

*An edited visualization of five spells from recorded, tested replays.*

## What if you could make your own magic?

- Ask for a familiar, a projectile, a spell that changes on impact, or an unusual combination of effects.
- Try the resulting creation in combat, refine it and decide how to upgrade it.
- Experiment with different builds while surviving increasingly difficult waves.

The interesting question is not whether AI can write a convincing description
of a spell. It is whether it can create a **real mechanic** that works inside a
game with consistent rules.

**This is very much a work in progress.** The current public prototype is
playable, but prayer results can be incomplete or wrong. A larger campaign
and revised prayer-first progression are being developed on
[feature/game-fidelity](https://github.com/josihosi/The-Unanswered/tree/feature/game-fidelity);
they are not part of the default branch yet. There is no bundled AI model or
API key.

## Want to explore or contribute?

See the [player guide](docs/PLAY.md) for the source prototype. For contributors
and coding agents, all the technical material is in the
[development and research documentation](docs/README.md), including the engine,
setup, tests, training data and model experiments.

## Credits

Built on the MIT-licensed [Brotato Mini](https://github.com/BLXCKBXXST/brotato-mini)
by BLXCKBXXST, preserving its Git history. See the [original README](README.upstream.md),
[MIT license](LICENSE), [CC0 asset credits](assets/CREDITS.md) and
[third-party asset notices](notices/ASSETS.md).
