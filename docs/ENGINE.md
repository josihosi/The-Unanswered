# Spell engine and prayer architecture

Technical reference for the public single-player arena prototype. For the developing campaign, see the [documentation index](README.md).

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
* The game distinguishes losing player health from a normal weapon dealing
  damage. Spell hits cannot trigger another normal weapon cast. Orbit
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
  [combat checks](COMBAT-CHECKS.md) for offline upgrade probes.
