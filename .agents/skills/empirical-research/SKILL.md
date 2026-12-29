---
name: empirical-research
description: Evaluate competing game-design or prayer-engine hypotheses, investigate failures, plan benchmarks, and verify claims with reproducible native evidence for The Unanswered.
---

# Empirical research

Read the actual source, previous measurements (including failures), and the task's pinned revision before proposing an experiment. Use primary developer sources for design research when relevant; derive principles rather than cloning content.

1. State a falsifiable problem and what result would change your mind. Example: guardian overtime is caused by surrounding target dilution, not insufficient spell damage.
2. Capture a baseline with the exact code revision, map, difficulty, seed, role, loadout, compiler/provider route, test configuration and scoring rubric as applicable. Record what was actually observed, not just what the design intended.
3. Change the narrowest causal variable that could address it. Preserve an unchanged comparison, and record differences in inputs or adaptive controller behavior. Use negative controls: invalid/stale purchase, skipped choice, interrupted shrine, blocked cast, different seed, or alternate role where relevant.
4. Verify native results at the proper layer. Unit/contract fixtures prove mechanics, native scene runs prove integration, full trajectories reveal economy/pacing, actual renderer captures reveal layout/art, and human runs establish experience. Static review and authored offline fixtures cannot establish live provider quality or human enjoyment. Never force a win, inflate health/currency, or call a scripted demonstration a natural run; clearly identify controlled fixtures and watchdogs.
5. Compare using meaningful measures: successful spells and observed effects (not just schema validity), per-slot contribution, enemy births/pressure, actual HP loss, choice/secret interaction, cost, latency, failures, and engine diagnostics. For model calls include retries and provider settings. Distinguish a missing capability, a model decision miss, a transport failure, and a balance failure.
6. Retain the proven baseline when a candidate fails. Check affected legacy/native regression suites and preserve frozen training/benchmark inputs. Convert recurring invariants into small executable tests rather than expanding this guide every time.

Finish with a compact record: hypothesis, revision/config, baseline → candidate measurements, uncertainty/negative results, and decision. Commit/push only the authorized feature scope after review, leaving main, unrelated work, private logs, credentials and player saves untouched.
