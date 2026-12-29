# Campaign playtest evidence

This is **scripted, offline, native gameplay**, using actual Main scenes,
movement inputs, production compiler and checked authored prayer receipts.
It is not a human playtest, a visual screenshot review, or evidence of live
model synthesis. There are no forced kills, HP changes or wave skips.
The controller deliberately prioritizes shrine/relic tasks, safe movement,
real collected drops, and earned shop transactions.

## Baseline — Moonwell Cloister, Warden, seed 18027

Source revision `11563ff7d8cd5646c9978d12cdc5a525a62075d1`; Godot
4.8 standard, native physics 60 Hz. Exit 0; no engine errors. Actual
20th guardian defeated, local isolated campaign config saved
`completed=["cloister"]`. Five independently working slots, ten
actual one-of-three blessings (30 options), all three shrines and hidden
relic. 775 defeated enemies, 172/180 final HP, 980 final offerings.
Combat time 1,015.35 seconds; wall time 797.179 seconds including authored
proof/picks/interludes. Terminal book resets on victory; peak equipped
slots are measured before teardown (five), not the post-reset zero.

| Trial | Time (s) | Births | Defeated | Peak crowd | HP start → end | Offerings start → end | Slots |
| ---: | ---: | ---: | ---: | ---: | --- | --- | ---: |
| 1 | 23.00 | 16 | 13 | 5 | 130 → 130 | 0 → 38 | 2 |
| 2 | 28.00 | 21 | 17 | 5 | 130 → 135 | 14 → 52 | 3 |
| 3 | 34.00 | 52 | 37 | 15 | 135 → 145 | 10 → 111 | 4 |
| 4 | 38.00 | 31 | 26 | 6 | 145 → 150 | 51 → 124 | 5 |
| 5 | 32.35 | 28 | 16 | 13 | 150 → 134.4 | 99 → 156 | 5 |
| 6 | 26.00 | 22 | 15 | 7 | 134.4 → 155 | 123 → 216 | 5 |
| 7 | 31.00 | 56 | 31 | 25 | 155 → 155 | 175 → 249 | 5 |
| 8 | 37.00 | 96 | 44 | 54 | 155 → 158 | 199 → 276 | 5 |
| 9 | 41.00 | 77 | 23 | 55 | 158 → 158 | 218 → 270 | 5 |
| 10 | 96.48 | 96 | 74 | 55 | 158 → 162 | 204 → 414 | 5 |
| 11 | 29.00 | 62 | 19 | 43 | 162 → 162 | 339 → 413 | 5 |
| 12 | 34.00 | 76 | 24 | 53 | 162 → 162 | 330 → 363 | 5 |
| 13 | 40.00 | 88 | 33 | 55 | 162 → 170 | 272 → 315 | 5 |
| 14 | 44.00 | 86 | 32 | 55 | 170 → 170 | 215 → 263 | 5 |
| 15 | 254.97 | 211 | 209 | 58 | 170 → 175 | 263 → 703 | 5 |
| 16 | 32.00 | 77 | 25 | 55 | 175 → 174 | 703 → 740 | 5 |
| 17 | 37.00 | 87 | 33 | 55 | 174 → 168 | 740 → 779 | 5 |
| 18 | 43.00 | 90 | 35 | 55 | 168 → 167 | 779 → 817 | 5 |
| 19 | 47.00 | 80 | 25 | 55 | 167 → 177 | 817 → 848 | 5 |
| 20 | 67.55 | 96 | 44 | 55 | 177 → 172 | 848 → 980 | 5 |

### Findings

- Opening progression is fast: a free authored attack plus free first
  generated binding, three slots by trial 2, four by 3, five by 4, with
  every equipped slot actually paying positive damage. This enables the
  game's prayer fantasy; speed alone is not evidence that price is wrong.
- The second and third moonwells were consecrated in trials 6 and 11. The
  relic was reached through the actual interactable path in trial 6,
  restoring health and paying the disclosed reward.
- The later encounters are not empty: ordinary crowds reach 55 and
  guardians can require overtime. Guardian 10 took 96.48s versus 47s
  target; guardian 20 took 67.55s versus 53s.
- Guardian 15 is a genuine weak point for this route: **254.97s** versus
  50s target, 209 defeats including 164 fast births, max crowd 58,
  purse 263→703 while HP 170→175 (minimum 169). Source confirms guardian
  summoning bypasses the ordinary spawn cap and keeps yielding normal
  rewards in overtime. Repeated flat armor purchases also reduce many
  late hits to the one-HP floor. This is a risk of an uninteresting
  prolonged reward farm, not a difficulty challenge.
- Compare the same native controller on Cinder Foundry, and a
  starter-only run, before campaign-only balancing. Avoid blanket
  prayer-strength/price reductions or modifying the compiler schema.

The complete synthetic JSONL trace is preserved privately; no player
prayers, credentials, or live-provider responses are included here.

## Baseline — Cinder Foundry, Warden, seed 18027

Source revision `df847097ab3c52a1ec551defa3fefedb0db121e5`; same native
60 Hz controller, offline authored prayer candidates and default purchasing
policy; new telemetry includes observed HP swings and native combat-step
cost. Natural win, exit 0; no engine errors. Actual independent campaign
save contains Foundry completion. 508 defeats, 196/255 HP, 710 offerings, peak 5 prayers, 9 three-choice blessings, 3/3 shrines and secret. 126 offerings spent on bindings and 741 on body gifts. Combat 941.05s; wall 734.171s.

| Trial | Time (s) | Births | Defeated | Peak crowd | Observed HP loss | HP end | Offerings start → end | Slots |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: |
| 1 | 25.03 | 21 | 9 | 12 | 0 | 135 | 0 → 78 | 2 |
| 2 | 30.03 | 26 | 20 | 7 | 0 | 140 | 12 → 76 | 4 |
| 3 | 36.03 | 66 | 25 | 41 | 15 | 130 | 16 → 117 | 5 |
| 4 | 40.03 | 38 | 23 | 15 | 0 | 140 | 92 → 202 | 5 |
| 5 | 26.75 | 27 | 12 | 16 | 2 | 148 | 169 → 230 | 5 |
| 6 | 28.03 | 28 | 15 | 13 | 2 | 146 | 189 → 272 | 5 |
| 7 | 33.03 | 70 | 24 | 47 | 2 | 144 | 222 → 281 | 5 |
| 8 | 39.03 | 83 | 28 | 55 | 5 | 149 | 223 → 290 | 5 |
| 9 | 43.03 | 73 | 19 | 55 | 1 | 148 | 224 → 266 | 5 |
| 10 | 86.83 | 81 | 39 | 55 | 22 | 136 | 191 → 362 | 5 |
| 11 | 31.03 | 67 | 12 | 55 | 2 | 134 | 279 → 328 | 5 |
| 12 | 36.03 | 79 | 25 | 55 | 3 | 131 | 237 → 284 | 5 |
| 13 | 42.03 | 79 | 24 | 55 | 1 | 150 | 264 → 308 | 5 |
| 14 | 46.03 | 74 | 20 | 55 | 1 | 149 | 208 → 272 | 5 |
| 15 | 168.08 | 149 | 109 | 60 | 14 | 145 | 272 → 551 | 5 |
| 16 | 34.03 | 69 | 14 | 55 | 0 | 165 | 525 → 548 | 5 |
| 17 | 39.03 | 87 | 33 | 55 | 2 | 193 | 515 → 559 | 5 |
| 18 | 45.03 | 71 | 16 | 55 | 5 | 188 | 559 → 592 | 5 |
| 19 | 49.03 | 75 | 21 | 55 | 3 | 185 | 592 → 638 | 5 |
| 20 | 62.85 | 73 | 20 | 56 | 9 | 196 | 598 → 710 | 5 |

### Replicated and map-specific findings

- Foundry's first wave is mechanically distinct: 13 tanks versus
  Moonwell's one, peak crowd 12 versus five, fewer defeats (9 vs 13).
  Yet the valve and secret were claimed immediately before the furnace
  had time to threaten the controller. That early +35 reward gave
  78 offerings versus Moonwell's 38 and enabled four bound slots before
  wave 2 versus three. A harder realm deserves an earned detour, not
  an unexplained free power spike.
- Foundry wave 3 caused 15 observed HP loss, while Moonwell's Warden
  took none. The hazard/difficulty distinction exists. By guardian 15
  the Warden had armor 23; flat mitigation made extended combat
  almost harmless.
- Guardian 15 repeated the target-dilution/economy issue: 168.08s versus
  52.04s budget, crowd 60 despite ordinary cap 55, 109 defeats, offerings
  272→551, 14 observed HP loss and 10 gain. Actual guardian health
  stayed exactly 877.5 through 40s and had fallen only 27 by 50s.
  This corroborates the Moonwell result rather than relying on one route.
- The final guardian also exceeded the ordinary cap (56), and was
  defeated in 62.85s vs 55.04s budget with nine observed HP loss.
  These are natural terminal outcomes, not forced victories.
- Combat step p95 during guardian 15 was 9.536ms, measured inside
  the headless WaveManager step (not full rendering/frame rate).
  The map can be harder without flooding the runtime indefinitely.

### Applied narrow balance candidate

Generated prayer strength, pricing and the compiler remain unchanged.
The branch now enforces a strict total active-enemy budget including guardians, reduces
summon crowd dilution during overtime, stops summoned echoes yielding
farmable XP/crystals, preserves early armor protection but requires a
fraction of each damaging hit before wards, and stages the Foundry seal
behind visibly timed valve quenches across different chapters. Compare
the matched native route and a starter-only profile after these changes.
Native focused balance checks passed 17/17; actual campaign integration
39/39; expanded layout/three-choice checks 195/195. The matched Foundry full-run comparison follows.


## Matched post-balance Foundry route — complete win

Source revision `f82df9c2d6fa29706faaec740abf7567bf7e7ef5`.
Same Warden, seed 18027, native 60 Hz simulation, authored candidates and
default purchasing strategy. The controller adapts its path to the earned
valve warning windows and chooses defensive gifts using actual current HP;
this is the same profile, not an identical sequence of inputs. Both
runs ended in natural victory without engine errors. Actual isolated
campaign save contains Foundry completion.

| Metric | Baseline | Candidate |
| --- | ---: | ---: |
| Completed trials | 20 | 20 |
| Total combat seconds | 941.05 | 885.18 |
| Peak active crowd | 60 | 55 |
| Observed HP lost | 89.00 | 123.68 |
| Defeats | 508 | 415 |
| Offering balance at victory | 710 | 487 |
| Peak independently bound prayers | 5 | 5 |
| Actual generated-binding spend | 126 | 126 |
| Body-gift spend | 741 | 770 |
| Chosen three-way blessings | 9 | 8 |
| Foundry secret earned on trial | 1 | 6 |
| Timed valve credit trials | 1 (old immediate reveal) | 1, 6 |
| Guardian 15 duration (seconds) | 168.08 | 111.93 |
| Guardian 15 peak crowd | 60 | 55 |
| Guardian 15 defeats | 109 | 48 |
| Guardian 15 offerings gained | 279 | 167 |
| Guardian 20 HP loss observed | 9.00 | 19.93 |

The candidate preserves the exact same five bound prayers and prices while
making the route materially less lucrative and more vulnerable. Guardian
15 was 33% shorter, with eight explicitly tagged reward-free echoes;
the earlier trace cannot isolate echoes from ordinary fast enemy births.
The guardian's actual HP started falling before 30s instead of remaining
full through 40s. Total crowd never exceeded 55 in the candidate.
Guardian 15 still enters overtime (111.93s versus a 52.04s budget);
that is a remaining opportunity for human pacing review, not grounds
to alter automatic prayer targeting. Guardian 20 ended at 62.33s
with 19.93 observed HP loss versus 62.85s and nine loss before.

The foundry secret now requires earned warning-window interactions at
clock 4.85s in trial 1 and 4.83s in trial 6. The first quench cooled the
hazard without revealing or paying the secret. Trial 1 purse was 43
rather than 78, and three slots rather than four entered the second
trial; trial 2 HP loss increased from zero to four. The second quench
genuinely revealed the hidden inlay, and the controller reached and
claimed it in trial 6. The shrine and later reward remain intact.

The candidate ends with armor 15 instead of 23 and 281.32/375 HP
instead of 196/255, reflecting different defensive purchasing decisions
in response to pressure. A tank with good movement still wins;
one route does not establish human challenge or enjoyment. The native
step p95 during guardian 15 is 8.925ms versus 9.536ms before (headless
combat timing only, not Windows graphical frame rate).

Reproduce and compare synthetic native logs with
`tools/compare-fidelity-runs.py BASELINE CANDIDATE`.


## Starter-only Moonwell — natural first nine trials, controlled watchdog

Source revision `3583975b8ac91e38a4c69c46751475674beb6435`; default Pilgrim,
seed 18027, exactly one free authored Sunshard. No generated or additional
authored prayers and no binding spend. Actual input, earned blessings,
body gifts, shrine and secret. The fixture cleared trials 1–9 and stopped
on its documented six-minute guardian-10 watchdog, not death or victory.
No engine errors; exit 2 reports the watchdog. The legitimate prior Foundry
completion is unchanged; no Cloister completion was awarded.

- Wave 1: actual 11 defeats, first shrine, 34 offerings, zero observed HP
  loss, 14 casts and 153.53 damage. Real first blessing after wave 2.
- Guardian 5: defeated naturally in 93.30s (44s budget) with 76 casts,
  814.55 damage, 18 defeats, crowd 30, no HP loss.
- Guardian 10: actual boss HP still 485/500 at 120s after ordinary
  reinforcements ceased; by 360.0167s boss HP 125/500, player 110.7/125,
  crowd 19, 298 casts paying 4,101.60 damage largely to the surrounding
  crowd. Peak crowd 55, 45 defeats in the attempt, 24.3 observed HP loss.
  The result indicates low-slot auto-target dilution and lengthy clearing,
  not a broken starter, no-op spell or lethality barrier.

The starter is genuinely usable for an offline smoke and early game;
the long low-slot guardian suggests a targeted improvement to guardian
ordinary reinforcement budgets, distinct by realm, while leaving normal
survival pressure, prayer strength/prices/targeting, and guardian HP intact.

## Starter-only Moonwell — narrower guardian pacing, matched follow-up

Source `28da037ccb923f4a0c98465e527cd6480444ff20`, same Pilgrim, seed 18027,
same controller and free authored Sunshard. Ordinary waves retain the 55 live
cap; guardian windows use realm capacities (Moonwell 26, Foundry 32,
Observatory 38) with single, spaced reinforcements after warning. All
ordinary births stop on guardian overtime; limited no-reward echoes remain.
No changes to prayer strength, automatic targeting, binding costs or guardian HP.

- Guardian 5 cleared in 74.45s versus 93.30s before, 15 versus 30 peak
  crowd; actual 1.10 incoming HP loss. Guardian 10 cleared naturally in
  207.47s versus the prior watchdog at 360.0167s with 125/500 HP remaining.
  Candidate guardian-10 crowd peak 26 versus 55; 171 casts, 2,322 paid
  damage, 29 defeats, 18.38 observed HP loss, ending 106.62/120 HP.
- The candidate cleared trials 1–14, then stopped at its documented
  six-minute guardian-15 watchdog (not death or victory). Guardian HP
  342/750, player 124.42/130, peak crowd 26 and six enemies at the stop;
  71 defeats, 38 no-reward echo births, zero guardian-15 HP loss. The
  genuine targeting improvement at wave 10 does not prove a starter-only
  complete run. The controller took five checked blessings (15 options),
  all three shrines and the hidden relic, 172 defeats, zero binding spend,
  33.68 total observed HP loss and 153 offerings left. Total combat
  1046.93s including watchdog, 680.17 wall seconds. No engine errors.
- The actual save still records only Foundry completion. No debug skips,
  model calls or fabricated Cloister/Observatory unlock. This is a
  test of one authored spell and autonomous movement, not an instruction
  to restrict a player to that spell or a claim of human balance.

The starter is sufficient for a real first-run smoke and substantial early
campaign, not a demonstrated offline full campaign. A full multi-prayer run
is a better balance probe than further blanket nerfs to late guardians.

## Matched full Moonwell multi-prayer follow-up — real Observatory unlock

Source `2a135acc9a6c89a632b4d6ccf0b2d22f8d344ed8`, Warden, seed 18027
(native 2782374333), same adaptive controller as the original Moonwell run.
Five independently compiled authored prayers eventually equipped, no model
inference, wave skipping, HP injection or save editing. All 20 trials cleared
naturally again; actual isolated save before was `["foundry"]`, after is
`["foundry", "cloister"]`, so the Observatory title unlock is earned.

| Measure | Initial Moonwell | Current |
| --- | ---: | ---: |
| Trials cleared | 20 | 20 |
| Combat seconds | 1015.35 | 830.68 |
| Defeats | 775 | 566 |
| Offerings left | 980 | 737 |
| Peak live crowd | 58 | 55 |
| Guardian 5 seconds | 32.35 | 21.58 |
| Guardian 10 seconds | 96.48 | 68.62 |
| Guardian 15 seconds | 254.97 | 122.45 |
| Guardian 15 peak crowd | 58 | 26 |
| Guardian 15 defeats | 209 | 64 |
| Guardian 15 purse gain | 440 | 246 |
| Final guardian seconds | 67.55 | 54.03 |

Current guardian 15 still reached overtime, but ended over 52% faster;
15 actual violet no-reward echoes born. No HP loss on that window; the
controller purchased armor 23. Guardian 10 incurred 11.97 observed HP
loss, and the final guardian 10.65. Total observed loss 29.216 HP, ending
160.784/175. The easy realm remains deliberately forgiving for this
controller. The old telemetry predates observed HP-loss counters, so do not
claim a paired total loss change. Candidate 9 real checked blessings (27
options), five-slot cap reached, 126 binding spend, 622 body spend, three
shrines and secret at trial 6. 731.097 wall seconds. Median altar walk 129
simulation ticks, maximum 239 (2.15s and 3.98s at 60 ticks/s), so the new
physical navigation is useful without evidence for teleporting shops.

Same revision also passed 424 focused native checks: 67 inventory, 14
multi-prayer combat, 20 actual offline provider-envelope, 29 binding-intent
and confirmation, 34 pacing/balance, 43 campaign, and 217 accessible layout
and actual target/choice/focus checks. The original legacy Audience (212),
Choices (123), Weaving (567), BossRoute (131) and two harness checks passed
1,035/1,035 with no engine errors. Provider-context requests now reflect six
independent slots and no ordinary weapons; legacy envelope unchanged.
All tests are native headless/scripted, not human or Windows graphical
playtesting, and not a live generated-prayer quality assessment.

## First legitimately unlocked Observatory — third complete realm baseline

Source `4d09e2113cc82b94687a6c05956d37db794ed0c2` (runtime identical to
`2a135acc`, new note only). Warden, seed 18027, real same persistent profile
began `["foundry", "cloister"]`, title's Observatory no longer locked,
and reached natural win after all twenty trials. Save afterward records
`["foundry", "cloister", "observatory"]`. No seeded completion, extra
provider calls, or debug wave skips. Five independent authored prayers,
480 defeats, 162.328/175 HP, 633 offerings, 126 binding spend, 622 body spend,
9 checked blessings (27 options), 20 spatial altar visits. Three rotating
beacons consecrated in trials 1, 6, 11 (0, 2, 1 respectively); missing star
secret actually reached and claimed during trial 11. Observed HP loss 49.34,
combat 984.10s, wall 897.898s. Guardian15 183.5s, peak38 enemies, 83 defeats,
23 no-reward echoes, 1.10 incoming damage; final guardian56.783s (no overtime),
12.672 incoming HP loss. No engine errors. First complete ordinary-mode
trajectory across all three realms, before the next requested expansion
of local enemy ecology, chapters, earned character unlocks and Hard mode.
These are native scripted measurements, not human or graphical playtest.

## Expanded chapter, bestiary and Hard campaign comparison

Native scripted Warden, user seed `18027` / game seed `2782374333`, same
adaptive offline controller. Both routes began with genuine prior normal
victories in the isolated playtest profile, entered the actual realm/mode
and pilgrim selection, walked to real altars, used the production prayer
compiler/authority for explicitly authored fixtures (not a provider), and
won all twenty trials. Hard ran at `756ee994`, Normal at `87ae0057`
(the intervening source changes fix display layering and footer layout only).
The saved `hard_completed=["cloister"]` remained distinct from the existing
three normal clears after both runs. No wave skips or planted victories.
One authored candidate was rejected by the normal compiler in both routes;
no silent substitution was reported as an AI response.

| Metric | Normal | Hard |
| --- | ---: | ---: |
| Final HP (175 max) | 163.74 | 145.73 |
| Actual observed incoming HP loss | 25.63 | 50.27 |
| Defeats | 566 | 599 |
| Terminal offerings | 786 | 789 |
| Native combat seconds | 847.72 | 850.52 |
| Prayer slots / actual 3-card blessings picked | 5 / 9 | 5 / 9 |
| Distinct shrines consecrated / secret claimed in trial | 3 / 6 | 3 / 6 |
| Megawave warning/release groups | 8 | 12 |
| Actual directional surge births | 39 | 64 |
| Moon Wisp / Veiled Acolyte births | 227 / 67 | 308 / 91 |
| Sampled acolyte windups / hits | 28 / 1 | 40 / 9 |
| First Megawave peak live foes | 20 | 27 |
| All non-guardian peak live foes | 55 | 55 |
| Summoning guardian15 seconds / peak live foes | 130.82 / 26 | 137.73 / 26 |
| Final guardian seconds | 52.32 | 50.82 |

Hard's extra telegraphed pincer pulses and local enemy mix increase threat,
not simply HP multipliers. Both scripted routes still win with spare health;
Hard deals 1.96x observed damage under the same controller. One pair is not
an estimate of human balance, and the controller doesn't reason from all the
visual warnings. The substantial late reward and armor build-up remain worth
human feedback rather than a blanket prayer nerf.

## Actual Windows renderer and separate playable build

Official matching Godot `4.8.stable.official.6b1d9928d` Windows template/editor
verified against official digests. Native rendered QA of `756ee994` caught
two issues impossible to establish from headless assertions alone: opaque
legacy arena background covered the campaign floor/world objects; and
transient legacy footer captions caused actual button overlap at both fonts.
After targeted fixes, actual installed `87ae0057` standalone EXE/PCK replayed
on Windows Intel Arc OpenGL compatibility: 279/279 ordered native layout and
focus checks including measured nonoverlapping footer at 100% and 150%;
actual rendered Cloister stone paths, gilded E altar, moonwell sprites and
rings, warning circle, enemies/projectiles, pickups, and no-key prayer UI.
In a separate actual native graphical run with synthetic keyboard/mouse
inputs, 2 natural trials, 15 kills, 312.02 damage and level2 earned; normal
three-choice UI consumed exactly one real upgrade. No forced XP, wave skip,
live provider calls, or authored fake gameplay visuals. 36 actual viewport
frames captured over 3.6 seconds of silent combat. A first graphical boot
encountered an Intel OpenGL driver access violation (`igxelpgicd64.dll`);
repeat 200-frame graphical launch and full rendered run passed. No driver or
system changes were made. User's normal game, saves and shortcut were not
replaced. Actual human playtest is distinct from this repeatable native QA.

## Hidden campaign interaction: native consequence check

One bounded campaign-only hidden interaction was checked using real compiled
prayers, physical enemy movement and existing material drops. The controlled
identical revisit route had 10 damage, 3 XP, one defeat and two original drop
births in both conditions; one extra original crystal was physically collected
through the normal claim path only in the enabled route (wallet change 2 vs 3).
Native evidence includes 37 actual fixture checks and 20 exact receipt-gate
negative controls, including stale, unaccepted and secondary events. A separate
view and short nonmusical effect are paid only after actual physical consequence.
No hidden recipe or requirement is disclosed to the player. The unchanged legacy
spell compiler and Weave interface do not learn about this campaign discovery.

A second bounded hidden interaction was verified in 46 actual native checks
and the exact receipt suite expanded to 26. In a matched controlled route,
identical player inputs, 12 paid damage, surviving enemy HP 88, unchanged
player HP, kills, XP, offerings and drop count produced a roughly 32.8px
physical enemy-path difference. The consequence expires, rejects protected
orders and cancels when movement stops. Its in-world cues expose the result,
not the recipe. No additional damage or generated tool contract was introduced.

## First chapter: distinct authored builds and real earned choices

Revision `580401a47bc4ec7b6eabd9dfd738a7867f1ba0fa`, isolated no-provider
profile, Cloister/Warden/seed 18027 (native seed 2782374333). Three actual
first-five-trial routes use the production title, altar, combat and purchase
controls. They stop after the actual first guardian victory, **not** a full
campaign clear. The controller's policies differ, so this is not a causal
comparison of weapon strength or human fun.

| Actual first chapter metric | Solo close-range | Manual + close-range + utility | Ranged + utility / save for gift |
| --- | ---: | ---: | ---: |
| Natural combat duration (seconds) | 296.63 | 186.68 | 195.62 |
| Guardian time (seconds, budget44) | 173.63 | 63.68 | 72.62 |
| Defeats | 14 | 60 | 44 |
| First earned three-choice blessing | after trial3 | after trial1 | after trial1 |
| Actual choices consumed | 1 | 2 | 2 |
| Peak occupied slots | 1 | 3 | 2 |
| Earned offerings spent on authored additions | 0 | 24 | 0 |
| Earned offerings spent on optional utility | 0 | 24 | 24 |
| Earned offerings spent on gift | 0 | 30 | 0 |
| Earned offerings spent on body training | 0 | 25 | 0 |
| End offerings | 54 | 44 | 85 |
| End HP / max HP | 110.4/140 | 142.2/145 | 145/145 |
| Observed natural hidden physical consequences | 0 | 6 | 0 |

The matched cautious solo close-range route before the range guard and
shrine experience change cleared guardian5 in 199.2 seconds with 10 defeats
and only its first pending blessing after the guardian. Now that route has an
earlier actually consumed choice, 14 defeats and an earlier guardian finish,
while taking more meaningful damage. It remains a deliberately weak single-slot
route, not a balance target. The richer manual build bought its second actual
attack after trial1 and utility after trial2, with each slot independently
acting, and naturally discovered six bounded physical consequences during
trials3–5. The second build saved offerings rather than spending all available
currency; it could not afford a lasting gift until after this checkpoint.
The earlier controller did purchase a healing gift for only 4 missing HP,
which is an example of a poor scripted decision, not a recommendation to players.
No extra provider calls, fabricated offers, injected kills or forced waves.

A subsequent 30-pair native automatic-delivery comparison measured a real
shortcoming in the authored utility identity. Three variants produced 0/10,
8/10 and 9/10 bounded physical consequences respectively, all preserving
exact damage10, XP3, one kill, direct offerings2, and two original drops;
the stationary negative produced none in every condition. The chosen authored
utility delivery passed actual compiler and 12-sample measured-effect checks,
with zero damage and unchanged control duration, potency, cadence and price.
The 122-check fixture holds both native authority and original combat receipts
constant, and does not change any generated spell or the Weave interface.

The follow-up natural route used the same ranged utility profile and seed,
now at `fe8961426ec96882264a7c390f90cba52eb0eb6b`. The first five trials
produced 48 defeats instead of 44 and eight actual original-crystal transport
consequences instead of zero. It afforded and purchased a lasting 52-offering
chapter gift before the guardian, unlike the prior route. Guardian time rose
from 72.62 to 82.32 seconds and HP ended 144/145 rather than 145/145: this is
an earned build trade-off, not a blanket performance improvement. The
controller then continued one real trial, consumed its third three-choice
blessing, purchased a second distinct 44-offering gift in chapter2, completed
two shrines, revealed and claimed a real relic, and ended checkpoint6 at
133/133 HP and 55 total defeats. All ten bounded physical consequences through
trial6 moved original drops, physically collected through native claim;
combined measured transport was 2506.88px. No injected trigger, model request,
extra damage event or extra drop birth. Actual human fun remains unmeasured.

## Seeded route and optional Daring Vigil

Revision `856a07eb1e45fb9edecf0835a808246584771de3`. Nine authored layouts
passed 796 native geometry/seed checks (minimum anchor separation187.42px,
Foundry shrine full clearance100px) and 242 controlled native map-integration
checks through real altar input, ordinary shrine rewards and the actual realm
secret conditions. This establishes reachable/distinct geometry and matching
world/minimap authority, not a rendered or human playtest.

The optional Cloister challenge passed 39 pure and 46 native boundary/physical
checks: no opt-in leaves the regular well untouched, actual native warning,
movement and two sweeps, exact 360 ticks, ordinary damage on unsafe overlap,
no reward on leave/stale/transition, +6 XP once with no extra wallet, and a
real completed mark survives ordinary damage-driven terminal loss/reload
without a clear or Hard unlock. Both 100% and 150% HUD hint layouts passed.

Matched natural control vs optional route: Cloister variant1, Warden, seed
18027 (native seed2782374333) with the same two authored slots and purchases.
First two trials had the same kills, HP, offerings and paid effects. Both
naturally completed the actual trial3 megawave with eight warned arrivals.
The optional controller used actual E-equivalent world interaction at tick306
and real moving input, stayed inside the existing well with both sweeps safe,
and completed exactly360 ticks with no frozen foes or injected rewards.

| Outcome at completed trial3 | Normal route | Optional route |
| --- | ---: | ---: |
| Defeats through trial3 | 29 | 28 |
| Offerings | 50 | 47 |
| Remaining XP into level3 | 11 | 14 |
| Final HP / maximum HP | 138/140 | 140/140 |
| Optional objective earned | no | yes |

The chosen route trades one defeat and three offerings for a real optional
objective and three net XP in this matched scripted trajectory. It did not
increase damage taken in this sample; this is not evidence that the route is
universally dangerous or that the challenge is well balanced for a human.
Native failed controls verify real harm and forgone bonus when unsafe or
leaving; human play and harder-route evidence remain next checks.


## Full natural authored campaign — current candidate

Runtime revision `941a898119a9934dbc29b78128061be138b64924`, native Godot
60 Hz, Cloister variant1, ordinary Pilgrim, distinct seed18028 (native
2816318937), no provider and no debug wave skip. Real earned purchases use
only the shipped authored attacks and one optional utility. Actual native
combat resolved all twenty trials and reached terminal victory, exit0 with
no engine errors. Isolated native config persisted the actual normal realm
clear, 20 best trials, the winning Pilgrim, relic, optional vigil and only
the genuinely observed phenomenon (no Hard clear).

| Metric | Actual natural result |
| --- | ---: |
| Combat seconds | 1164.85 |
| Defeats | 393 |
| Peak occupied slots | 4 |
| Actual earned choices / options | 8 / 24 |
| Offerings spent: authored attacks / utility | 66 / 24 |
| Offerings spent: gifts / body | 166 / 522 |
| End offerings | 174 |
| End HP / max HP | 104.264 / 168 |
| Observed total HP loss | 87.41 |
| Natural bounded hidden physical consequences | 29 |
| Native consequence travel | 1115.75px |
| Shrines / relic / optional vigil | 3 / yes / yes |
| Max measured headless combat-step p95 | 15.331ms |

Guardian5/10/15/20 actual times were 42.63 / 167.88 / 294.90 / 95.43s and
actual HP losses 0 / 9.57 / 0 / 62.44 respectively, with active populations
never exceeding their configured caps. The cautious nearest-target controller
spent an unacceptably long harmless interval on guardian15 (723/750HP from
about 80s until 240s, then began doing sustained damage as crowd fell to
one or two). This is an observed pacing/target-opportunity problem for that
build and policy; it is not proof every human route stalls. A more deliberate
close guardian pursuit policy is a pending comparison, not a game rewrite.
The final boss provided actual prolonged damage pressure and the run won
without any forced outcome. Performance figure measures only native headless
combat steps, not rendered frame rate or human fun.

## Portable Windows internal candidate

Runtime revision `941a8981`, built from allow-listed committed game files
with a separate build-only user-data profile to protect the old install.
Official matching Godot 4.8 Windows x86-64 release template (embedded full
engine commit `6b1d9928daae3867beddb1110a99468b4b09cf34`) is retrieved over
official HTTPS byte ranges; member CRC and size verified, full archive digest
not recomputed. Exported EXE is byte-identical to that template. Native
resource inspection passed358 entries with expected game resources and no
tests/tools/logs/keys/training artifacts, and an actual native clean-profile
PCK launch passed with the matching Linux engine. Separate paired EXE/PCK
ZIP has complete game/engine notices, corrected historical scaffold MIT
notice and asset-specific provenance. ZIP SHA256
`4d8da427bf59267dedaad959dc0284a03dabedd5f16704e0b4a82026caab7874`.
The Windows executable itself and current visual output have not yet been
launched or inspected on Windows. The cloud has no usable graphical display.
This remains an internal candidate, not an offline-only Steam Playtest or
published release. Earlier verified Windows install and saves are untouched.

The complete clean committed-source campaign regression subsequently passed
all **30 native fixtures / 2,958 checks** (including authored compile and
purchase authority, hidden physical effects, progress migration, all nine
layouts, optional vigil, old campaign/ecology/encounter mechanics, both UI
font sizes and feedback). No failure, script error or leak warning was
observed. These remain native/headless checks, not graphical Windows QA.

## Earned choice pacing trial

Hypothesis: a standard connected opening should give a meaningful earned
choice before the initial crowd becomes overwhelming, and a legal existing
delivery transformation should be visible when its actual native proof
supports it. At standard connected levels 2, 4, 7 and every third level
thereafter, the existing draft prefers a funded structural edit (e.g. wider
ring/sweep, new paid leg/target/pulse), or an honestly proved ordinary spell
improvement if none is admissible, plus mobility and a defensive choice.
Other connected hands retain two available proved prayer edits and a
run-stat alternative. These are selection rules, not changes to the
compiler, proof, budget, source graph, provider or tool schema. Authored
practice and historical legacy drafting remain unchanged. Tiny cadence
is deprioritized, not removed from legal fallback. Standard connected XP
thresholds 20, 34, 50, 81, 113 then the original recurrence rejoin the
historical threshold by level four. Hard, authored practice and legacy
XP thresholds remain 30, 42, 58, 81, 113. A shrine's 18 XP alone is still
insufficient.

Controlled reproducible route: `tests/FidelityRunTelemetry.tscn -- --fidelity-test --normal-proof-fixture --map=cloister --role=<role> --seed=<seed> --starter=<fixture> --through=5`.
Real game movement, actual paid enemy contacts and clears, a single
native proof-admitted fixture prayer (not a generated provider response),
no market shopping, no planted XP, no damage/stat injection, no time skip.
Two role/seed/spell combinations and a second seed were deliberately
conservative single-prayer routes; they are not human difficulty estimates.

| Matched scripted route | Old first reward | New first reward | Old result | New result |
|---|---:|---:|---|---|
| Pilgrim, Moonring, 18027 | none | 649 ticks / 10.82 s | died trial 1, 26.42 s, 5 kills | died trial 1, 27.02 s, 5 kills |
| Warden, Moonring, 18027 | none | 660 ticks / 11.00 s | died trial 1, 28.68 s, 5 kills | died trial 1, 32.58 s, 8 kills |
| Warden, Sunshard, 18028 | 820 ticks / 13.67 s | 297 ticks / 4.95 s | cleared trial 1 in 35.03 s, HP45/135; died trial 2, 29 total kills | cleared trial 1 in 36.25 s, HP22/140; died trial 2, 24 total kills |

The old Moonring routes each earned 28 of 30 XP and had no first hand.
The new received a real proved damage7→8 or movement/armor fallback; the
controller chose armor. The new Sunshard first hand contained actual proved
projectile radius5→13, movement or max HP. The controller chose movement,
then armor in its second legitimately earned hand during trial 1. Old
Sunshard selected damage both times; its second hand was during trial 2.
Consequently the comparisons include different chosen builds: this measures
earlier agency and the actual observed outcome of one scripted policy,
not an isolated survival effect or a guaranteed win. None of these
single-prayer routes reached the first guardian, so guardian survival
effects are explicitly unmeasured.

Separate controlled native fixture `CampaignDraftMilestones` passed 25/25:
a deliberately affordable auto annulus actual native proof offers outer
96→128 first, next to mobility and defense. In matched actual automatic
runtime casts the near target takes 2 HP both before and after; the farther
target changes from 0 to 2 HP paid. The original source and topology
remain identical, quote stays within budget, and actual chosen upgrade
spends exactly one earned credit with duplicate denial. The trial verifies
actual standard/Hard/practice/legacy threshold separation, not generated
provider or human play. Human evaluation of game feel is next.

## Combat presentation receipt pass

One campaign-only world canvas replaces generic per-enemy sparks/death
particles; the existing actual damage number and sprite flash remain.
Positive nonlethal native spell payments choose distinct neutral, venom,
ember or storm glyphs by actual payload family; no marks on zero, stale,
unpaid or duplicate within a volley. Only the real enemy defeat authority
creates ordinary/elite/echo/guardian dissipation. Actual guardian
enrollment creates its distinct arrival, and its real defeat mark expires
during the interlude without delaying or changing wave authority. Existing
realm attack geometry and warning timing remain unchanged. Boss windup
shape markers distinguish readiness of dash/shoot/summon, not predictions
of an uncommitted target. Reduced motion uses non-moving geometry, with
camera offset cleared; standard campaign shake is capped at three pixels,
ordinary defeats no longer shake. A single indexed 24-mark cap preserves
priority guardian marks, coalesces repeated enemy impacts, retires all
stale generation effects, and idles when empty.

Native focused controls pass 798 checks, including actual live automatic
paid impacts at both motion settings, familiar venom on left/right and
opposed target setups, 140 receipt/expiry/cap/guardian transition controls,
real damage/loot equality, no duplicate reward, existing enemy and
encounter scheduler/clear tests, existing presentation/settings/audio
controls. Representative unchanged legacy Fields, UpgradeView and
BossRoute pass 352 checks.

Whole-route native headless measurement, one serial same-cloud baseline
(63bf49b archived source, no alternate branch) and exact final source,
same Warden/Sunshard seed18028 controlled connected/one-prayer route:
both clear trial1 at36.25s with16 defeats/HP22, then die trial2 at31.583s
with7 more defeats, total23. Combat step p95 baseline→final 596→575µs
(trial1) and 1903→1821µs (trial2); worst observed step 10.6→8.9ms and
10.2→21.1ms respectively. An earlier unindexed implementation had
diverging outcomes and p95 616/2248µs, so do not equate that with the
final matched route. These are native CPU step times, not renderer FPS
or a guarantee against longer-tail frame stalls.

An isolated alternating presentation-only paid-receipt load replays
the exact 30 already accepted contact facts per batch, no new HP or
reward mutation. Disabled/active indexed median 33–37/365–446µs across
two runs, active p95 0.782–3.272ms (variable cloud scheduling); before
index active median685µs and p95 1.014ms. The cap remains24 and a
retired generation rejects all requests. Windows renderer/audio output
and human aesthetic impressions remain unverified: the recovered cloud
has no display or installed virtual framebuffer. No synthetic gameplay
screenshots or claimed visual FPS are supplied.
