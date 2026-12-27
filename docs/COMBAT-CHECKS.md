# Following a spell from the prayer screen into combat

The offline tests send synthetic function calls through the prayer editor.
The live runner uses the game's own connected provider. Both launch the same
Main scene, buy and equip through the shop, and use player inputs in the arena.
Keep the original request, first attempt and independent judgment together
outside the repository.

## What counts as a working creation

1. An independent writer gives the player a wish before seeing any tools or
   results. Record the defining action, its recipient and its trigger.
2. Require an authenticated Luna response, a checked offer using the returned
   handles, a deliberate binding, the expected weapon identity in the next wave
   and a cast. The runner reports request counts and metered usage.
3. Compare the card and the observed wave. For a conditional reward look for both
   the cause and the effect in the same cast. Different actors doing unrelated
   things can create the same totals. An untriggered condition stays unverified.
4. Judge fidelity against the original wish. The interaction fields are the
   model's interpretation, which can itself be mistaken. Report partial offers,
   omissions, unresolved visual questions, defeats and outright failures.
5. Group the successes by what the player can actually do with the weapon.
   A color change or slightly different numbers do not add another mechanic.
   Keep the first-attempt denominator. Separate fresh requests from retries.

## Record and replay

Recording is opt-in and limited to the two-wave Journey test. Normal play
does not write these files. Choose a fresh label of 1–48 letters, digits,
underscores or hyphens. A reused label fails before the first API call.

```bash
export LUNA_KEY_VARIABLE=UNANSWERED_OFFLINE_TEST
UNANSWERED_COMBAT_LABEL=control01 godot --headless --path . --fixed-fps 60 \
    res://tests/Journey.tscn -- --two-waves-open
receipt="$PWD/.godot/journey/combat/control01.json"
godot --headless --path . --fixed-fps 60 --script res://tests/CombatReplay.gd -- "$receipt"
tools/check-replay.sh
```

These commands use no inference. For an **already authorized paid** Journey
test, set `UNANSWERED_COMBAT_LABEL` on its normal verifier command in a
separate session configured according to [the guide](PLAY.md). Run each
wish once. Preserve the logs, commit ID and checksums outside the checkout.
The label can be a neutral trial number. A bound weapon gets a record even
when the pilot loses the wave or never triggers a conditional effect.

The recorder attaches as soon as the shop closes. It refuses to save if a
physics tick is missing, including the first or last tick. The check script
records at 30 FPS, replays at 120 FPS, then independently changes the event
count and aim digest. Both altered records must fail. The physics rate stays
at 60 Hz.

Open prayers use one common route. After a seven-second opening in wave two,
the pilot alternates between keeping distance, standing still, approaching
and withdrawing. It does not inspect the wish or the spell. It supplies a
world-space point directly at the same input boundary as the physical mouse.
This keeps camera shake from changing the trajectory on another display rate.

The private JSON includes the game-owned checked design, selected upgrade,
seed, route, model label, paid request count, combat totals, observed events
and bounded samples. It excludes user messages, credentials, provider IDs,
raw calls and provider responses. The first 12 occurrences per kind are
sampled, up to 256 total. Vector coordinates in the samples use thousandths
of a pixel. Format 4 stores separate digests of ordered combat facts,
positions, and world aim including cursor distance. Older receipts require
their original checkout. Preserve the original live log for provenance.
A local JSON file alone cannot authenticate its origin.

On the action route, inspect the following records in sequence.

* `WISH` records the first interpretation before design choices. Each
  of up to five items cites the original word span with one-based inclusive
  indices. The host normalizes each event into a subject and action. `via`
  identifies the physical carrier. `reference` identifies the center, target
  or direction. Check all four independently against the private prompt.
  Compare the reading with the player’s words before considering later
  choices. A missing action or a different subject here is a reading error.
  For each prohibited effect in `avoid`, check the separate word span in
  `exclusions`. A valid span can still point at the wrong phrase.
* `RESOLVED` gives the game’s normalized action list, parents, conditions,
  trigger, declared limits and priced profiles. Compare each revision with
  the independent criteria. A wrong actor or missing verb here is already
  a fidelity problem even if the rest of the run is flawless.
* The `assigned` array gives each clause's intended part in reading order.
  Zero records an unavailable part. `relations` shows game adjustments before
  pricing. A same-turn amendment has to preserve observed properties and
  improve at least one. On a tie or loss, `KEPT_PROPOSAL` restores the
  earlier offer number. A deliberate player revision starts a new comparison.
* `COMPARISON` separates the model's judgments from the engine's measurements.
  Neither a self-assessment nor a card is a combat result. During authoring,
  `example_cast` summarizes a single trial cast with parent indices and first
  event ticks. It is a repair aid. Inspect each actual wave for the timing
  and all alternate branches.
* `EVIDENCE wish_payoffs` checks the original clauses in wave two, including
  explicit negative controls, event order and actor identities. Read the
  underlying trace for contradictions, omissions in the interpretation,
  and effects that changed after the upgrade. A `next_swing_reset` follows
  the miss on the same weapon only when its next live swing uses base reach.
  `carried_live` requires at least 12 pixels of movement with the same captive.
  A release requires a living enemy to be restored. Expiring fear cannot meet
  that condition. A `replacement` requires a new collider or path and less
  than 85% intersection over union between opaque idle silhouettes normalized
  to 32 pixels. The threshold distinguishes a recolor from a substantial
  outline change. It cannot identify what the sprite represents.
* `CHECKED` includes the selected profile and the action evidence from paired
  trial fights. Look at any missing part and the reason before accepting a
  proposed trade. Effects seen only in trials remain unverified in the wave.
* Compare trial `coverage` with `EVIDENCE graph_coverage` for the final
  equipped graph. Form numbers start at one and include edited children.
  `unseen` lists forms that never appeared. `requires_foe` identifies
  targeted launches and `missed_search` records failed searches. A failed
  search can coexist with a successful launch on a different cast.
  `shot_radii_px` gives minimum and maximum collision radii at launch and
  first contact. Later growth cannot establish a large starting projectile.
  An orbit that requires an approach needs `approached_orbit` as well as
  the angular extent. For a stationary lure, look for the foe's pursuit.
  For item retrieval, count material serials separately from the carriers.
* `EVIDENCE causal_payoffs` applies the same checks to the equipped spell in
  the actual wave. The guard mask records whether a condition passed (1),
  failed (2) or did both (3). Check reversed movements and unverified parts.
  Success here only covers the declared actions. A missing request cannot be
  detected by a checker that never saw it.

The other routes use the available binding and event checks. Compare
the sketch's requested interactions and
signature against `unverified_in_wave`, the checked graph and observed hits.
For target choices, check foe serials and HP at acquisition. For flight, check
the landing location, timing and the source of the follow-up. For walls or
close-up attacks, inspect the actual displacement. These diagnostics cannot
tell whether Luna understood the original prayer. Evaluate that separately
against the criteria recorded before the live run.

The following focused tests run without a provider. They exercise synthetic
decisions, the real editor, measured fights and negative controls.

```bash
tools/test.sh -- ActionFlow ActionCorrections ActionProbes SpatialActions Directions Relations Movement
```

Use the same source revision and Godot Standard 4.7.2. The offline replayer
validates the file, recompiles the design, runs the paired trials, generates
the upgrade choices again and reconstructs the original fight. It fails on
mismatched identities, costs encoded in those identities, combat totals,
events or paths. The original effect can be examined under different
movement without buying another request.

```bash
godot --headless --path . --fixed-fps 60 --script res://tests/CombatReplay.gd -- "$receipt" contact
godot --headless --path . --fixed-fps 60 --script res://tests/CombatReplay.gd -- "$receipt" shuttle
godot --headless --path . --fixed-fps 60 --script res://tests/CombatReplay.gd -- "$receipt" perimeter
```

These offline probes walk toward the nearest foe, alternate approach and
retreat, or head around the boundary. They change only player inputs. They
are additional experiments and must stay separate from the recorded result.
A successful probe exit means the simulation finished. Read the resulting
HP, displacement, control, collections, blocked damage and events.

For a three-second silent excerpt, use a display-capable Godot session with
an empty absolute output directory. Frame generation uses the original
presentation, drawing each third physics tick for playback at 20 FPS.

```bash
frames=$(mktemp -d)
godot --path . --fixed-fps 60 --disable-render-loop --audio-driver Dummy \
    --script res://tests/CombatReplay.gd -- "$receipt" "$frames" 240 420
ffmpeg -v error -framerate 20 -i "$frames/%04d.png" -c:v libx264 \
    -pix_fmt yuv420p -movflags +faststart "$frames/encounter.mp4"
```

Use the clip only after `REPLAY MATCH`. Label it as a replay and state whether
the original design came from a live or scripted run. The two tick numbers
select a half-open interval within wave two, up to 540 ticks. For continuous
play with game audio, see the Movie Maker instructions in the README.

## Replaying earned choices

The hand generator uses `earned-7.0`. An archived prayer is still a source
design, but a replay using a different hand policy can select a different
operation. Keep the old hand and original assertion when comparing journals.
For a changed pick, record the chosen part, branch, price and new identity
separately. Compare its playback at two frame rates.

```bash
tools/test.sh -- UpgradeClock UpgradeHands UpgradeGraph UpgradeRoutes UpgradeView
tools/test.sh -- UpgradeRules UpgradeRecovery UpgradePackets UpgradeLabels
tools/test.sh -- UpgradeOrdinals UpgradeRecipients UpgradeSelectors UpgradeContributions UpgradeChannels UpgradeSeedReplay
tools/test.sh -- Audience Advancement
```

The first group checks signal and expiry gates, dependency budgets,
earned choices, ordinary combat effects and the frame data used to draw
contact edges. The second checks healing, branch equivalence, integer
rounding and labels. The third follows individual timed actions through
payments to distinct targets and checks that repeated seed results stay
exact. The last group drives the prayer and shop controls. Inspect the
rendered game separately for visual legibility.

For timing changes, test a group between search radii and give the far
enemy more health or a different size. A narrow mark and a broad one can
look identical if every enemy is nearby. Follow the last useful mark into
the hit or its delayed result. Check both sides of a same-tick tie, then
repeat after spending another credit. A different nearest target can
still be a valid recipient. The game compares paid capacity per cast,
firing and consequence, and leaves the actual selection to combat.

When several searches supply the same mark or counter, place rivals in
multiple distance bands at once. Test a foe just one contribution short
of the gate. Use both identical and overlapping groups, change the doses,
and include a hit that tests its subject before scheduling a delayed
bonus. A spend on delivery can still use a mark earned during the delay.
Verify both scenarios in the runtime and repeat with rotating enemies.

When a single hit needs multiple marks, test a foe who gets every
required mark but one before the last pulse. Its missing mark should
arrive between the two candidate hit ticks. Keep the sibling spell with
the mark just in time. Repeat after the first upgrade, with tests split
between the attack and a delayed listener on the same target, and with
a mark consumed on delivery. Inspect the actual HP loss of each enemy
and verify that the paid echo still comes from the right hit.

The trial generator treats a shared target as one set of ranks across
all required channels. It tracks each minimum and spend separately,
including the checks along a chain of hits on that target. Alternative
hit origins, branches and fresh area searches receive separate checks.
A shared counter cannot stand in for a mark on the selected enemy. If
a combined requirement has no identifiable ranked origin the checker
withholds the timing edit. Other upgrades still compete for the slot.

Identical searches share a ranking decision while retaining their
separate amounts and opportunities. It can reserve rivals for several
searches at once. Its static rank calculation assumes a common center
and stable priorities. Filters, motion, expiry and simultaneous effects
still depend on the real combat simulation. These encounters can veto
an edit. They cannot establish a gain on their own. If the search would
exceed the per-root pair allowance in extra layouts, or that allowance
times the rule limit in partial assignments, the game omits that timing
edit. A cancelled search discards its results. The runtime spell and
damage budgets stay unchanged.

## Regression coverage from the preliminary audit

The following cases address the findings against `7ffa398d`. Each has a
focused offline control in the repository. The checks cover the identified
failure modes. They do not establish creative accuracy on fresh prayers.

| Finding | Required behavior | Main regression |
| --- | --- | --- |
| 1. Mixed links | Reserve all reachable compatible endpoints and edges. A later cast must still work. | Transactions |
| 2. Invalid action order | Reject use of retired handles and aliases. Keep a second guard during preparation. | Transactions |
| 3. Lost exclusions | Preserve declared prohibitions through clarification, redraw, binding and reshape. A new wish resets them. | Negotiation |
| 4. Inert spell | Require a realized combat benefit for either editor and a verified report at issue. | ProofGate |
| 5. Consecutive hits | Deliver already due damage reactions while retaining the next hit across consecutive ticks and pause. | CastIntegrity |
| 6. Timer follow-up | Give each paid hit a fresh receipt, independent of the delivery that caused it. | Transactions |
| 7. Position swap | Transfer attachments and history across a discontinuity without sweeping through bystanders. | CastIntegrity |
| 8. Healing and piercing | Require a funded returning channel and a real payout. Prove piercing with distinct victims of one shot. | ProofGate |
| 9. Ineligible cast | Find eligible targets before spending a cooldown or writing a launch to history. | CastIntegrity |
| 10. Incorrect counter | Recompute inferred omissions, preserve declared ones and identify actual targeting changes. | Negotiation |
| 11. Lost question | Retain benign context, skip answered axes and clear refused content. | Negotiation |
| 12. Full-health practice | Offer a full-health opening for a spell that needs one. | CastIntegrity |
| 13. Finishing hit | Settle the actual final boss HP loss before the synchronous wave summary. | CastIntegrity |
| 14. Coincident shapes | Keep line and rectangle, triangle and wedge, and round capsule and ellipse distinguishable across poses. | Art |

```bash
tools/test.sh -- Transactions CastIntegrity ProofGate Negotiation Art
tools/test.sh -- Movement Consequences Choices Intent Receipts
tools/test.sh -- WishFlow EventFlow IntentRepair Outline
tools/arena-check.sh ../checks
```

The last command checks the original 23 mechanical cases and the new combat
traces at 30, 60 and 120 presentation frames per second. It compares receipts,
HP, enemy positions and state on the same 60 Hz simulation clock.
