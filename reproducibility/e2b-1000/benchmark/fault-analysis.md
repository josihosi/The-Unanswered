# Why did the local model miss wishes?
**Scope:** E2B DeepSeek1000 (rank 8), exact 1,000 admitted supervised training targets, fixed 69 primary benchmark wishes. The separate diagnostic is excluded. No new model calls, no tune against this panel.

## What was actually taught
The admitted corpus contains exactly **1,000 supervised Weave decisions**, not 1,000 complete wizard conversations. The only supervised operation was `weave` (135,858 labeled tokens). `illustrate` and `offer` were context-only; expert routing and detailed downstream decisions were not supervised. All 69 primary benchmark wishes initially took the Weave route; eight later invoked Expert. High native playability or valid syntax therefore does not imply the complete game request is understood.

## Coverage and failure
The locked independent review defined 209 requested atomic clauses. On this model, 28 were fulfilled, 178 missing and 3 unknown. The following counts are clauses, not proof of causal failure.

| Clause representation in the supervision surface | Fulfilled | Missing | Unknown |
|---|---:|---:|---:|
| Directly map to a coarse Weave feature | 13 | 57 | 0 |
| Approximate proxy: a related Weave feature but incomplete nuance | 5 | 33 | 0 |
| Specific state, timing, quantitative behavior or no direct field | 1 | 49 | 0 |
| Visual / art detail (not directly supervised) | 8 | 38 | 3 |
| Negative constraint, not counted as positive feature | 1 | 1 | 0 |

For **57 directly mappable missing clauses**:
- **47 (82.5%)** had a matching coarse feature conjunction in at least one exact training recipe.
- **8 (14.0%)** had all constituent feature groups individually in training, but not together in a recipe.
- **2 (3.5%)** had one or more requested feature groups absent from every training recipe.

Among the 47 covered-but-missing direct clauses, the first benchmark Weave selected none of the mapped requested values in 23 cases and only some in 7; 17 selected all the coarse requested feature groups but still failed the locked clause. Of the 30 not fully selected, 20 used a different non-default value for a missing field, whereas 10 left that field unfilled/default. The 17 with all coarse groups selected are **not** proven engine bugs: actor association, order, exact predicates, downstream decisions, native failure, or details of the requested behavior may still be wrong.

Among 68 wishes with at least one known missing clause, 41 had at least two mapped feature groups (including the separately marked approximations). Thirteen had the entire coarse mapped composition in one training recipe, 25 had all constituent groups seen but not their conjunction, and 3 had an absent constituent. Direct-only composition counting gives 8 same-recipe and 17 separate-only cases. 58/68 failure cases had at least one clause outside this positive-feature mapping. This is a conservative view of semantic coverage, not a count of tasks the game engine inherently cannot implement.

## Ambiguity
Post-outcome manual reading identified a material unresolved reference or trigger in 8/69 wishes, rather than counting unspecified numbers/colors as ambiguous. The remaining 61 were not flagged. Specific but difficult requests can fail even without ambiguity; a proxy mapping describes limits in this supervision surface, not language ambiguity. The three unknown grades concern absent evidence, not automatically ambiguous language. There was no second independent ambiguity rater.

## How to interpret
- The principal finding is **coverage alone was not enough**. Even the permissively covered direct clauses were frequently missed; selecting the right coarse feature is another challenge.
- Composition gaps are real: the constituent mechanics often occur individually but not jointly. Actor/recipient binding, trigger order and shared state matter more than bag-of-features coverage.
- This experiment directly trained the front-end Weave decision only. Visual fidelity, detailed Expert/state tools and subsequent repair/offer are separate capabilities.
- Do not infer causation or train against these specific protected wishes. The coarse composition-matched failure cases had a lower observed mean lower-bound score than the separately-seen group, a warning that coverage bins mix difficulty and partial-credit structure.
- No comparison to an untouched generalization set was made here. The mappings were assigned after outcomes and should be treated as descriptive exploratory annotations.

## Reproducible definitions
The script verifies the exact admitted token archive SHA-256, decodes only labeled spans with the pinned Gemma4 E2B tokenizer, parses canonical Weave tool calls, and flattens actor, motion, effects, support, traits, conditions, copies, start/group and child-trigger fields. For each frozen criterion clause, the custodian maps one or more allowed value groups or marks a visual, detailed-state, negative, or approximate clause. A recipe counts as covered only if it includes at least one member of every requested group, anywhere across its parts. This intentionally ignores actor-level pairing, order and exact numeric or semantic equivalence, so it is an optimistic coarse composition criterion. The first valid benchmark Weave is compared using the same feature extraction. Actual semantic grades remain unchanged. The source mapping and case-level artifacts remain in the private evaluator lane; only aggregate counts are released.
