# The Unanswered — prayerbound campaign

A single-player Godot roguelite. Choose from eight starting pilgrims and
three earned pilgrims, survive twenty
trials in each realm, and bind prayer-made weapons into six independently
working slots. Moonwell Cloister and Cinder Foundry are available from the
start; consecrate both to unlock Eclipse Observatory. Actual world altars,
three-second shrine vigils and discoverable relics shape the route.

This feature branch is a playable work in progress. The offline checks drive
real native combat with explicitly authored/scripted inputs. Passing those
checks does not establish that a live provider can design the same spells.
There is no bundled key, model or automatic download. The original benchmark
loop remains available with `-- --legacy`; the public main/training snapshot
is not changed by this branch.

## Play

Open `project.godot` in Godot Standard and press **F5**. For packages,
keep the executable and its matching PCK together. Use the
[player guide](docs/PLAY.md) for the beginner path, prayer, controls and
privacy. The [campaign design notes](docs/FIDELITY.md) describe map
activities, and [native playtest evidence](docs/FIDELITY-PLAYTEST.md) records
the measured controller outcomes.

Move with WASD or arrows. Choose **Begin** for the normal generated-prayer
campaign; Vesper's first attacking prayer costs zero offerings. All normal
prayers activate automatically or on their real conditions. At an earned XP
threshold, pause the same wave for a free three-option blessing. Defeat
ordinary enemies after the spawn timer ends, or defeat the Guardian. In the
interlude, approach the next-trial marker; the optional prayer altar and
separate market appear only when affordable. **Offline Practice** explicitly
uses curated native authored prayers and makes no live provider calls.
Six actual equipped icons show each cooldown. **Esc** pauses; Options include
borderless/windowed display, keyboard, text size, sound and reduced motion.

## Contributor skills

For repeatable design and engineering work, use the repository-local
[design principles](.agents/skills/design-principles/SKILL.md),
[project goals](.agents/skills/project-goals/SKILL.md), and
[empirical research](.agents/skills/empirical-research/SKILL.md) skills.

## How it works

* `scripts/WaveManager.gd` advances the fight at 60 Hz. The player, enemies,
  pickups, spells and projectiles share that clock. Contacts use swept motion and
  stable order. Enemies issue receipts for actual health loss and defeat.
* `scripts/prayer/` manages the audience, strict Responses function calls,
  cancellation, deadlines, stale replies and English/Russian offer cards.
  The game writes the displayed dialogue from validated information.
* The short route takes three decisions on a first pass. In `weave`, Luna
  cites the player's words as it chooses who acts, what starts the action,
  who it affects and what happens next. One actor can have up to three
  related parts. The compiler fills in technical IDs and graph connections,
  then prices only complete options. `illustrate` chooses a priced profile,
  articulated features and optional visual effects. The game runs twelve
  combat trials. `offer` compares the tested proposal with the original
  phrases and declares any further omissions. Luna can add a caveat.
  It cannot override a failed measurement.
* The original choice and citation stay locked through one `change_part`
  correction. A failed change or a loss of proven behavior restores the
  earlier tested version. Budget reductions are disclosed on the card.
  The detailed editors remain available via `expert` for linked actors,
  gates, channels and custom timing. These use `read_wish` for a separate
  interpretation before design. Neither route infers mechanics by searching
  the prayer for keywords. A test of the chosen actions can still miss what
  the player meant.
* `copy_parent_attack` adds the emitter's enemy effects to a child.
  `carry_parent_attack` moves them to that child. Both compile into ordinary
  effects with the same recipient rules, immunity checks and prices as
  individually specified effects. These are choices made at design time.
  They cannot steal abilities dynamically during a fight. A flash or gesture
  can be tied to an actual paid effect, including a particular one of two
  effects. A blocked effect cannot trigger that signal.
* The original legacy combat distinguishes losing player health from a normal
  weapon dealing damage. In the campaign, a positively attributed independent
  prayer hit can trigger a different reactive prayer; reactive cascades do not
  recursively retrigger themselves. Orbit
  measurements use the moving center and signed angular travel. A follow-up
  on the same enemy requires its identity to survive the first effect.
  Hero-relative and object-relative forces use distinct origins.
* `WishBinding.gd` applies compatible relational constraints to the assigned
  forms before pricing. Examples include the direction of a force, a full
  turn before release, a player's continuous stay inside a field, and the
  target of a handoff. It resolves a paid effect before offering a smaller
  alternative where the original would reverse the intended action. The
  game still prices every actor and asks for a decision on the adjustment.
  Unsupported actions and missing measurements remain
  visible on the offer. `WishMeasure.gd` compares the locked clauses directly
  with observed events, independently of the action plan.
* `ActionWitness.gd` records which spawned actor, target and event actually
  produced a consequence. `ActionProof.gd` checks the model's requested
  relationships against these observations. An attack that lands early
  cannot satisfy a promised effect on return. A paid hit from a different
  cast cannot fill a gap. One sampled timeline shows Luna the order and
  parent of the observed actions. A missing observation gives a specific
  repair hint when a change is possible. Trial coverage is finite. A human
  reviewer still needs to compare the interpretation with the original wish.
* A physical collector travels to loose drops before payment. A companion
  can remember and visit two nearby defeat sites. A moving carrier must travel
  with a live captive for the game to confirm transport. A pair of anchors
  can apply a paid effect between them. A cast can also require real walking
  distance, or choose one of two periodic reactions by a seeded draw.
  Extending melee reach can reset on a miss. Confirmation requires observing
  the next swing at its original reach.
* The drawing compiler fits geometric masks to individual articulated parts.
  These include openwork, overlapping lobes, segmented shapes, staggered
  courses and splayed tips. A transformation needs both a distinct opaque
  outline and a new motion or collider. Recognizability is for a viewer to
  judge. It cannot be inferred from a sprite ID or color change.
* `refine` changes up to four fields together. The game exposes only the part
  numbers on that proposal. A single field from the preceding correction can
  be undone while keeping the other edits. Every change goes through the full
  validator and battle trials. Pure artwork edits must keep the same mechanics.
  `open_composer` brings back the full grammar to add or remove pieces.
  Keeping the two tool lists separate bounds the size of a provider echo.
* Each compact part takes a short list of options. A delayed field can follow
  its first victim and ignore bystanders. A shot can fly, dwell and seek home.
  A child can carry an independent figure or palette. Combat events can change
  a pose and emit a visual cue without changing the price or collision shape.
  Each actual parent can emit a child on creation, make repeated drops
  along its path, or react to successful hits. A 50% bonus rolls once per paid
  hit. The game reserves the full cost even if every roll succeeds.
* Guided bodies can select by current distance or HP when pursuit starts.
  An optional lock ignores every other collision with enemies, including on the
  way out. Plain rebounds redirect once, guided rebounds continue steering.
  Reactions can keep or exclude the exact triggering enemy. A relay waits
  twelve ticks on each recipient before seeking an unvisited enemy.
* `SpellBindings.gd` applies typed constraints before the graph is priced.
  For an unambiguous carrier it can attach a named contact effect or connect
  a child to the emitter specified in the sketch. An incompatible sketch
  can fall back to the original composition only if it independently passes
  the same checks. Trial results flag the missing relationships. This code
  has no access to player text.
* `SpellGeometry.gd` samples a world point for arcing flights and drops.
  Ground contact begins on landing. Other placements include parallel rows,
  columns, paired closing blades and the midpoint of two ordinary enemies.
  Recovery of a dropped object requires leaving and approaching it again.
  A short veil diverts pursuit to a last visible location. Transformations
  preserve the existing foe's identity, health, immunity and reward path.
* A single cast can select a branch by seeded draw, cycle or player input. The
  compiler prices the most expensive full branch, limits each resource by its
  worst case, and rechecks the entire set after an upgrade. Pending actions
  keep their original branch. Conditional effects can use movement, current HP,
  nearby foes, the arena boundary or accepted hits against a real target.
  A forced enemy impact and a projectile reflection have separate triggers.
  Some forms can grow or gain speed from earned events within the current wave.
  A short player backtrack retraces walked positions without rolling back state.
* `SpriteLayout.gd` fits geometric parts to sockets. `SpriteEmphasis.gd`
  adjusts the relative dimensions and movement of the defining feature.
  Each pose must pass the raster checks, including any fallback placement.
  `SpellComposer.gd`
  derives valid paths, references, recipients and finite execution limits
  from each group. Neither reads player words or selects named recipes.
  A group commits together or returns a diagnostic without changing the draft.
  An affordable, complete graph still needs a measured effect in combat trials.
* `SpellEvidence.gd` checks essential features and exclusions against the graph.
  A conflict blocks the edit. Missing features make the card partial even when
  the provider reports no omissions. Trial receipts identify each body and
  payload separately. Effects the trials did not demonstrate are flagged.
  The provider still has to understand the request and identify its essentials.
  `SpellIntent.gd` follows each interaction through its actual producer and
  recipients. A missing interaction can prompt one correction. The game keeps
  the last tested draft if that correction loses a verified requirement.
  The provider must offer it explicitly, and the player still chooses whether
  to accept it.
* `scripts/spells/SpellContract.gd` defines closed data types. The compiler
  checks drawing geometry, handles and event producers. The budget prices all
  branches, bounds concurrent work and rejects feedback without finite progress.
  A cancellable worker compares a proposed spell on paired seeded arenas.
* `SpellRuntime.gd` interprets the compiled rules in both combat and simulation.
  Bodies, links, statuses and queued effects belong to a cast. A thread can outlive
  its maker. A transfer records a gap in a path. An enemy's defeat can fund a
  temporary ally only once.
* The **Try spell** button opens a 30-second practice room with the same
  checked spell, combat interpreter and renderer. A disposable battlefield
  owns the practice targets, projectiles, health and crystals. No inventory,
  binding authority, provider or reward channel is passed to the room.
* `SpriteCompiler.gd` builds articulated pixel art from bounded components.
  A compact figure has a 32-pixel canvas with independently sized and
  oriented details, articulated joints, aspect ratio and motion.
  Palette and pose are independent of collisions and damage. `SpellView.gd` reads
  combat events to draw cast cues. The renderer cannot award an effect.
* `Grimoire.gd` owns the run's binding, prior launch and upgrade choices. It
  checks the quoted version again at commit. Each XP threshold earns one
  pick. Settle the binding first, then spend these in order at the next shop.
  Going offline preserves the current run's equipped spell.
* `UpgradeEdits.gd` builds typed steps from the current bodies, rules and
  effects. Changes use the original part IDs. Extra pulses and new contacts
  fund their dependent actions in the same pick. Every pick recompiles and
  prices the full graph, including matching variants of art-only cycles.
  A run allows up to 19 edits on a spell. Each must fit the earned allowance.
* `UpgradeProof.gd` follows actual effects through delayed work and children.
  The trials compare the same inputs, observation window and random rolls.
  Every surviving edit must also pass its own normal combat evaluation.
  Automatic recovery checks two full returns to the start of its sequence,
  trailing payments and rolling credit expiry. A damage pick must change
  rounded HP. Dose strength and dose count are separate changes.
* `UpgradeDraft.gd` seeds each level separately, remembers the last two
  offered sets (including skips), and favors a repeat of a useful pick.
  A hand remains fixed while switching tabs or buying gear. See
  [combat checks](docs/COMBAT-CHECKS.md) for offline upgrade probes.

## Reproduce the Linux build

Use a clean checkout with Git, Bash, GNU coreutils, tar, zip and unzip. The tested
build uses the official Godot Standard 4.7.2 Linux x86_64 editor and matching
release template. Download both from the
[4.7.2 release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable).
Check them against its SHA-512 list before unpacking. Put the editor on PATH as
`godot` and install the matching export templates through Godot's template manager.
A minimal Linux install needs `linux_release.x86_64` under
`$XDG_DATA_HOME/godot/export_templates/4.7.2.stable/`, with the usual fallback to
`$HOME/.local/share` for the data directory.

```bash
godot --version
godot --headless --single-threaded-scene --path . --import
godot --path .
tools/export-linux.sh ../release
```

The export script uses the committed HEAD, an isolated environment and an
allow-list of source directories. It checks the template, exports, writes the engine
notices, inventories the game pack from an empty project, launches the release
headlessly and verifies checksums. The project preserves its text scenes in
the pack to avoid regenerating scene IDs on each binary conversion. The output
includes a Linux folder, ZIP,
SHA-256 and separate resource inventory. Keep local changes committed if they
belong in a build. Importing the project with a newer editor may rewrite local
import metadata. Generated caches and editor settings stay outside the package.

## Verify

Run the import step above before a first test. The following checks have no
network requirement.

```bash
tools/test.sh
tools/arena-check.sh ../checks
tools/test.sh -- Crowd
tools/test.sh -- Variety
tools/test.sh -- WishFlow EventFlow IntentRepair Outline
tools/check-replay.sh
godot --headless --path . --fixed-fps 60 res://tests/Journey.tscn -- --two-waves
godot --headless --path . --fixed-fps 60 res://tests/Journey.tscn -- --two-waves-open
```

The second command runs the ordinary suite at 30, 60 and 120 simulated FPS
and compares the combat digests for the original 23 cases, new spells and controls.
The isolated crowd check pairs identical late-wave lanes with and without a spell.
The separate Variety suite submits twenty distinct sets of scripted tool calls
through the prayer UI. It binds each resulting spell and measures its effects
in a controlled wave using the normal arena. The Compact suite compares request
counts and encoded bytes for the same spell in both editors. These offline
controls measure the interface and the game. They cannot measure language
understanding or provider cost.
The two short routes use synthetic tool responses. One exercises a question and
a counter that changes a chain reaction. The other exercises the general
offer, revision and cast path with a change of trigger. Both require a measured
effect during wave two. Neither interprets arbitrary player text offline.
For the rendered fixtures, open `tests/Showcase.tscn` and press **F6**. For a
normal-speed scripted playthrough, open `tests/Journey.tscn` and press **F6**.
They run the production Main scene and shop with an offline test transport.
For a continuous two-wave capture with original audio, enable Godot's Movie
Maker mode, open `tests/RawGameplay.tscn` and press **F6**. The recording scene
refuses command-line arguments and only uses the offline transport. The
movie goes to `.godot/raw-gameplay.avi`, screenshots to `.godot/journey/`
and the fixture frames to `.godot/arena-replay/`. Test scenes and the scripted
provider are excluded from the release.

### Optional live check

Only with explicit approval for paid OpenAI usage, a configured runtime credential
and Python 3 available, run `tools/verify-live.sh --live-smoke`. This uses the
production adapter to negotiate one branching web, request one change, bind an
offer, choose an upgrade and exercise it in wave two. It stops at a combined
16-request ceiling. For an independent prayer, use `tools/verify-live.sh --live-prayer`
instead. Type one fictional wish and one optional revision on separate lines.
Leave the second line empty for one wish with the normal 20-request ceiling.
An explicit revision starts a separate allowance of up to 20 requests.
The test pilot can accept up to two
editable suggestions in response to distinct clarification questions. In the
game, each message waits for the player to press Send.

Neither route retries a transport failure or substitutes another model. The
runner reports per-turn decisions, validated operation names, error categories,
HTTP status, byte counts, usage and estimated list cost for metered calls.
Missing usage and cache discounts make the estimate different from a bill.
It deliberately excludes entered text, raw provider output and authorization
data. Review the first result, including refusals, partial offers, timing and
actual combat effects. A technical pass alone cannot establish whether the
spell matched the player's idea. Default offline tests make zero provider calls.

For an independent review, have a writer who knows only the arena premise
prepare varied informal fictional wishes before seeing the editor or results.
Keep the wishes outside the build. Require twenty different successful live
creations. Check each requested appearance, action, condition and consequence
against the issued card and actual gameplay. Count partial fits, untriggered
conditions, refusals and failures separately. A change of color or damage
alone is insufficient variety. The runner reports simulated observations
under `TRIAL` separately from the actual next wave under `EVIDENCE`.

See [combat checks and replay](docs/COMBAT-CHECKS.md) for individual
regressions, the optional private combat record, exact offline replay,
alternate player inputs and rendering a short clip.

## Credits

The project preserves [Brotato Mini](https://github.com/BLXCKBXXST/brotato-mini)
by BLXCKBXXST at `ab52774144f321c5e68336f6a8bf4dbc2d56a734`, via
The Unanswered at `ba5df2d2e721514087f50ad84863f8242de72862`, with its Git
history. See the [original README](README.upstream.md), [MIT license](LICENSE),
[original CC0 credits](assets/CREDITS.md), [asset provenance](notices/ASSETS.md),
[runtime](notices/RUNTIME.md), [hosted service](notices/MODELS.md) and
[data notes](notices/DATASETS.md).
