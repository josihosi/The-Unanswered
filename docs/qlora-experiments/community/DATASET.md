# The Unanswered community training subset

This training-only subset contains 149 examples from the 395 retained dialogues in the verified research snapshot. The project had historically trained adapters at 50 and 88 dialogues. At this snapshot, 88 was the latest completed training count. This subset records candidate training material. It does not establish that the 149 examples were used in a training run. The 500- and 1,000-dialogue experiments and matched Luna comparisons are future work.

| Opening provenance | Rows | Target provenance |
| --- | ---: | --- |
| Original synthetic wishes from the project's offline authoring workflow | 24 | Stock native tool actions |
| Deterministic project renderer instructions | 125 | Stock native tool actions |
| **Total** | **149** | **447 retained actions** |

All 149 openings and retained actions were reconciled with their archived TRAIN records and independently checked against 298 original native receipts, one at each recorded rate per row. The archived release lineage ties each deterministic opening to its project renderer or frozen renderer job. The independent review reproduced 68 deterministic openings from the original renderer and TRAIN227 inputs. The other 57 match archived deterministic request records and paired native actions. Complete upstream generation inputs for those 57 were unavailable to the review.

## Format and use

Each JSONL row has a release-local `row_id`, an opening `wish`, and three `steps`, in chronological order. A step contains the original tool name and arguments, a minimal `public_result` carrying only permitted acknowledgement and local drawing or proposal handles, and the original `supervise` flag. Use the release-local ID to reference rows inside this dataset. A wish is input prose. The game-validated actions are the supervision targets.

This curated projection omits the full private dialogue and tokenization state. Reconstruct legal menus, prior messages, and training masks by replaying your own approved scenarios using the pinned game and the repository's QLoRA workflow. The presence of an action does not establish compatibility with another game revision or arbitrary tool menu. This subset is useful for examining the shape of training examples and for source-controlled reproduction work with your own inputs.

The remaining 246 dialogues were withheld. This subset excludes hosted completion text, protected evaluation inputs and answers, private player text, raw provider records, account identifiers, and credentials. Two offline examples retain historical wording overlap with other original project training examples. These are provenance diagnostics and do not provide independent evidence for data splitting or evaluation.

For public tooling, project provenance, and the matched Luna metric methodology, see the [community replication supplement](README.md).

## Integrity and license

The exact 149 JSONL rows use UTF-8 and LF line endings. Verify the digest using the adjacent export manifest. Review applies to these exact bytes. If a downstream pipeline normalizes or reorders the records, document that transformation and record its own checksum.

The project owner dedicates these exact 149 project-owned training projections to the public domain under **CC0 1.0 Universal**. Attribution is optional. The software remains MIT. See the [dataset notice](NOTICE.md) and the [CC0 legal code](https://creativecommons.org/publicdomain/zero/1.0/legalcode).

Independent origin, field-minimization, primary material, and protected-overlap reviews covered all 149 exact rows. Reviews compared wording, native action inputs and receipts, and the allowed projected fields. The records include 24 synthetic offline authored openings and 125 deterministic renderer openings. No private review materials are bundled.
