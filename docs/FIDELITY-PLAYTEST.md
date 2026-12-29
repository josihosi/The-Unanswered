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
