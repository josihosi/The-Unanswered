---
name: design-principles
description: Guide game design, UI, art, onboarding, combat, and progression decisions for The Unanswered; use when proposing or implementing player-facing changes.
---

# Design principles

The game is a roguelite about asking for something impossible and seeing a real, surprising prayer take shape. Build a good game around that promise, rather than a showcase for a compiler.

- **Prayer first.** A player's ordinary natural-language wish should become a legal, expressive, independently working spell. New mechanics must deepen experimentation, not funnel every player into a predetermined build.
- **Consequences before presentation.** A map hazard, gift, enemy ability, upgrade, secret, or synergy must have an observable native effect. A label, animation, or mocked offer alone is not implementation. Preserve authority, cooldown, targeting, payment, and reward semantics.
- **Meaningful tradeoffs.** Give the player viable alternatives with a visible cost, benefit, and consequence. Make every realm's pressure and opportunities feel different. Optional danger should reward skill and curiosity; do not make busywork or grinding mandatory.
- **Discovery, not recipes.** Let unusual interactions emerge from compatible real mechanics. Signal what happened when it happens; don't make players memorize a hidden checklist or silently change their prayers.
- **Readability is part of gameplay.** Use the established palette, clear silhouettes and truthful telegraphs. One purpose per screen; one obvious next action, concise labels, no redundant headline/subtitle stack. Keep keyboard navigation and 150% typography usable. Teach controls where the player needs them.
- **Respect the run.** Offline authored material must be explicitly identified as authored. Don't pretend a mock or fixture is live model synthesis. Keep game-fidelity changes separate from the frozen Weave contract, reference benchmark, and training work unless the task specifically authorizes an engine change.

Before implementing: name the decision or feeling the change improves, and identify how to observe it in play. After implementing: demonstrate the real consequence and its counterplay; remove text or effects that merely duplicate information.
