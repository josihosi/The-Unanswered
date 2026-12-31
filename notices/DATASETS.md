# Data

No training or evaluation dataset is bundled with the game. The source
repository includes synthetic game definitions, scenarios and test inputs
written for The Unanswered by its contributors at the build revision. They
are part of the MIT source distribution and excluded from the game pack.

A separate private research corpus contains original synthetic player wording
and native game-derived training targets. Hosted authoring provenance and
validation methods are described in [QLoRA experiments](../docs/QLORA-EXPERIMENTS.md).
The complete research corpus is not currently published in this repository.
Private player-submitted text and protected evaluation material are excluded
from the training corpus and public release.

A future training-only dataset release requires exact per-row redistribution
clearance, source provenance, a dataset card and an explicitly designated data
license. Only identifiable, rights-cleared original synthetic text and project-owned
engine-derived targets can be included. Hosted-generated wording is separately
provenance-tagged and cannot be redistributed solely because a model is
distillable or its weights carry an open license. The MIT source license does
not extend to such outputs or weights. Private research dialogues, raw provider
transcripts, private identifiers, protected evaluation text and solutions, and
credentials remain outside the public repository.

For the opt-in live game, prayers and live tool responses are excluded from
the release. The provider can process opted-in requests under its own terms.
The game keeps the current negotiation in memory for the active visit.
