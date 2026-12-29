# The Unanswered — prayerbound campaign

Choose the realm where you will keep your vigil. Moonwell Cloister is the easier
opening, Cinder Foundry is a harder trial, and finishing both unlocks Eclipse
Observatory. Survive four chapters of five trials (twenty encounters): Initiation,
Trials, Ordeal, and Ascendance. Each chapter follows Opening → Pursuit →
MEGAWAVE → Onslaught → Guardian. Megawaves have two actual warned flank
bursts on Normal and three on Hard, with a split-direction pincer. Their
three-second directional warning is followed by the normal red birth
indicator; an arena already at its live limit holds a burst. Hard also
introduces local specialists earlier and more often and intensifies pursuit
and onslaught cadence, without removing attack warnings or increasing the
55 ordinary enemy ceiling. Guardians of waves 5, 10, 15 and 20 must fall. Defeat a guardian even if its timer runs out. Its warning opens
a thinner reinforcement phase; follow the hollow double diamond on the map
to keep the guardian within prayer range. Red warning rings mark incoming
enemies, and ordinary reinforcements stop when a guardian enters overtime.

Each realm selects one of three authored route layouts from the run seed.
Its actual altar, shrine and relic positions match the world and minimap.
The Chronicle remembers earned best progress, real clear records and observed
discoveries even if you lose; it never grants permanent combat stats or
explains undiscovered interactions.

## Quick start

1. On the Realm page choose **Moonwell Cloister** on Normal and select
   **Choose pilgrim**. Choose **Pilgrim** (or Warden for extra health), then
   select **Begin vigil**.
2. Walk to the marked golden altar and press **E** nearby. You begin without
   ordinary weapons. Choose one free, clearly labeled authored starter:
   **Sunshard** (automatic ranged projectile), **Moonring** (automatic burst when a foe is nearby) or **Thorn Wisp** (manually invoked pursuing familiar). Alternatively a
   configured provider can create your first generated prayer, still free.
   The game requires at least one
   independently damaging prayer before entering a trial.
3. Continue the vigil. Automatic prayers cast when their conditions are met;
   select slots with **1–6** and press **Q** for a manual invocation. The HUD keeps all six cooldowns visible alongside the selected prayer’s actual trigger. Move,
   collect purple crystals (your offerings) and survive.
4. During combat, remain near an available moonwell for three seconds to
   claim its offerings and XP (18 XP for your first consecration, six for
   later ones). The reward is earned once per shrine, at most one per chapter.
   On Cloister megawaves, an optional **Daring vigil** can be accepted with E
   while near a moonwell during a real surge warning. Stay inside the ring,
   follow its indicated safe-side sweeps and earn a small XP bonus, or simply
   ignore the challenge. Ordinary moonwell rewards remain independent.
   Earned level-up blessings appear at the next altar.
   Select which equipped prayer receives the blessing before choosing one of
   three checked improvements, or explicitly skip that credit.
5. After a wave, follow the gold arrow and altar distance to the new
   golden altar and press **E** again.
   Bargain for new prayers, improve your pilgrim and continue. The Gifts tab
   offers three seeded choices for the next five-trial chapter. Pick at most
   one gift per chapter; each is unique to this run. Gifts spend the same
   offerings as prayer bindings, and some have real tradeoffs. You can skip
   a gift and save your offerings.

The authored starters are real compiled, practice-verified game content, not model responses.
After choosing an authored starter, the two remaining authored attacks can be
added once each for 24 and 42 offerings, through the same proof and binding
checks. They need a free slot; they never replace a generated prayer. The
first custom-generated prayer still costs zero offerings. After binding an
attacking prayer, you may also buy one authored utility companion for 24
offerings: **Rain Bead** slows enemies, or **Knell** pushes nearby enemies.
Neither deals damage. The choice is once per run and uses a normal prayer
slot; it does not change the price of generated or other authored attacks.
Creating prayers from your own words requires a configured provider.
Six slots run independently. The first generated prayer is free; later
bindings cost 24, 42, 60 and progressively more crystals. When the slots are
full, a new prayer needs explicit replacement confirmation. You cannot
replace the last independent damaging prayer with a utility-only prayer
if that would leave the loadout unable to attack.

## Map opportunities

- **Moonwell Cloister:** hold two available wells across different chapters to
  reveal a hidden reliquary. Follow the violet inlay to claim the secret.
- **Cinder Foundry:** copper lanes display a visible warning band before they
  become hazardous. Leave the lanes or reach the valve and press **E** to
  cool them temporarily; the valve has a recharge period. Quench during a
  red warning or hot interval in two separate five-wave chapters to earn the
  Cinder Seal. Idle cooling helps survival but never earns a seal mark.
- **Eclipse Observatory:** follow the rotating active beacon and complete all
  three across the vigil to reveal the missing star. The panel counts down
  its next shift, a hollow square marks the next unconsecrated star, and a
  late-entry warning tells you when the current three-second hold cannot finish.

Each realm has two native local enemies. Moon Wisps weave sideways and
Veiled Acolytes pause before a marked vow pulse; leave the ring. Kiln Rams
lock a visible charge lane; move perpendicular. Cinder Vents emit a
warning pulse only in a live copper warning lane; cooling the valve cancels
it, but the living enemy can still deal ordinary contact damage. Astral
Watchers telegraph a fixed line (not a projectile) and Beacon Moths pursue
an active beacon while you try to keep the vigil. These creatures still
obey prayer slow, displacement, immobilization, charm, hold and hit rules.
Hard vigils introduce the realm's specialists sooner and more often.

Only one shrine belongs to each five-wave chapter. The map panel shows your
progress and available goals. Your unlocked realms save locally. Clear a realm on Normal to earn its own
Hard vigil and a new pilgrim (Moonward, Ash Courier, or Starbound). Hard is
opt-in on the title screen, resets to Normal when changing realm, and has
separately recorded mastery. All eight starting pilgrims remain available. Violet guardian echoes do not yield
experience or offerings; clear them to create an opening to strike their
guardian. Armor reduces incoming harm, but at least 22% of a hit remains
before prayer wards.

## Start

For a Linux release, extract the whole archive and keep
`TheUnanswered.pck` beside `TheUnanswered.x86_64`. Open the executable or
run `./TheUnanswered.x86_64` from the directory. If necessary use
`chmod +x TheUnanswered.x86_64`. The game uses OpenGL Compatibility.
This feature project stores progress and logs in its own **The Unanswered -
Fidelity Playtest** user-data directory. A Windows build, when separately exported and verified, runs from its
own extracted folder with its corresponding pack. Do not mix files from
different revisions.

For source testing on Windows, use the matching official Godot Standard editor:
open `project.godot` from the checked-out feature branch, import the project,
and run its main scene. Use an isolated test user-data directory or separate
disposable build; leave the normal release/shortcut and player saves untouched.
The acceptance smoke follows the quick start above without an API key,
observes an actual damaging combat hit, earns a level and verifies the visible
three-choice altar UI before continuing with the bound prayer intact.
Headless fixture checks are not a substitute for graphical Windows review.

## Controls

| Where | Keys | What happens |
| --- | --- | --- |
| Title | Tab, Shift+Tab, Enter | Choose a realm and pilgrim, then begin |
| Title | F2 | Remap controls, enlarge text, mute sound or reduce motion |
| Arena | WASD or arrows | Move |
| Arena | E | Interact with a nearby altar, valve, revealed relic or offered optional vigil |
| Arena | Mouse, Q | Aim directional prayers and invoke the selected manual prayer |
| Arena | 1–6 | Select a bound prayer slot |
| Arena | R | Switch A/B on the selected two-mode prayer, sharing its own cooldown |
| Arena | Esc | Pause or resume |
| Altar | F1, F2, F3, F4 | Prayer slots, body improvements, run gifts, prayer |
| Pray | Ctrl+Enter | Send the current message |
| Pray | Esc | Cancel a request or replacement confirmation; when idle, go back |
| Altar | Ctrl+N | Begin the next trial only when a damaging prayer is bound and all earned picks are settled |

## At the moon's altar

Each level grants 5 maximum HP and restores up to 10 HP immediately. You also
earn a free upgrade choice for the next altar: choose one of three improvements
(or explicitly skip). An earned blessing opens automatically. Upgrades to the
pilgrim last for the run, while replacing a prayer removes only its own
upgrades. Choose a slot to target that prayer, and use **Pray again** after a
settled visit to bargain for another prayer if you can afford it.

When an area is too crowded for a complete search, the spell indicator
shows a warning. An automatic cast will retry. For a manual cast, move
out of the crowd and press your cast key again. A blocked launch costs no
cooldown. A spell already in flight keeps its original cooldown.


A helper can gain another shot, your sword can swing in a wider arc, and a
returning bolt can fly farther before turning back. One choice pays for the
whole change. A third shot also needs enough hits left for it to land.
You may see another chance to improve a favorite part alongside new choices.
If the spell has run out of useful changes that fit, you can still improve
your character or skip.

Damage shows HP on a full hit, including any required marks. A shared hit
divides that total among its recipients. Damage per dose changes the amount
on each scheduled tick of fire or poison. It keeps the same timing. A larger
burst can reach farther from the impact. Contact radius changes the edge that
touches enemies. A wider bolt may hit earlier and move the burst. A helper's
orbit is the path it follows. Its target search controls how far it can look
for an enemy. The small edge around a moving spell stays visible with reduced
motion. An upgrade to a spell with alternating looks applies to every look.
On a spell with different modes, check the letter. The panel shows the last
choice once you've spent your credits.

Each prayer has its own cooldown and upgrade options. Automatic healing respects the same rolling
limit after an upgrade. For a spell that only heals automatically, the game
checks when each dose actually lands. It leaves out a shorter cooldown if
you would fall behind on healing during its sustained injury test.
For repeating spells, the test waits for the first step to come around
twice more. It includes delayed doses and time spent waiting for healing
to become available again.

A connected game lets you ask for magic in your own words. Try asking for an
ally that catches one foe and leaves a lingering mist. You have 400 characters
for a new wish and 240 for a follow-up. When Luna asks a question, write your
own answer or select **Suggest a reply**. You can edit that suggestion before
pressing **Send**. Your draft stays available while you switch shop tabs.

You can specify details that change the fight. Tell Luna whether a spell
should start when you lose health or when another independently cast prayer actually harms an enemy.
For a chain, say if the next effect should hit the same enemy or a different
one. A helper can deliver an attack itself, send it with a projectile, or
keep a copy. You can ask for a visual cue when the effect actually lands.

A spell that costs too much may fit with smaller doses or a shorter dash.
When the game picks the travel distance, it can shorten that distance
before dropping a requested action. The offer shows how far you will
move and **Details** lists all the changes. You can ask to keep a
particular effect strong, or choose whether to accept the proposed trade.
A partial offer lists requested features that changed or were left out.
An unconfirmed effect appears in the design, but the short combat trials
couldn't verify the whole interaction. For example, a projectile might hit
on its way out while you asked for a hit on the way back. Try it or ask
for a change before accepting.
When the deity asks which part to keep, describe the most important action.
The same wish keeps its earlier restrictions through follow-up questions
and redraws. **Options → New** starts a separate wish. Your previous offer
stays closed after a new request or refusal. Choose **Review previous wish**
to read and try that spell again without using a call.

To revise a spell, send another message while its card is open. You can change
one part, then undo just one detail from that correction. For example, ask to
change both the color and speed of the second shot. Then ask for the old speed
back while keeping the new color. Compare the last two cards before accepting.

Choose **Try spell** to fight a practice group without binding the offer.
Movement, mouse aim, casting and switching modes use your normal controls.
Use **Change group** for a swarm, column, boss or wall, and **Reset** for a
fresh attempt. These short fights use practice opponents, simulated damage and
test crystals. You keep no rewards. A waiting escape prayer explains when there is no safe route; find nearby danger and invoke again. **Esc** returns to the same card. Practice
doesn’t send any requests or change the run.

Spells can cycle between forms, select a form at random, or let you change modes
yourself. A choice lasts for the entire cast, including delayed effects. A projectile
can rebound off an arena wall or seek a new enemy after impact. These are separate
behaviors. Check **Details** for timing, conditions and the effects of each mode.
An extra effect can also roll a 50% chance on each successful hit. It can miss
several times in a row. A shot hitting a wall and a foe being pushed into a wall
are separate events. Bosses resist forced movement.

A familiar can lag behind you, carry a field or drop separate pools along its
route. Magic can react to charging toward a foe or retreating. Some forms
grow or accelerate after actual hits, returns, blocks or collections within
one wave. The card gives the trigger and the limit. A melee weapon can gain
reach on consecutive hits. With a streak, an empty swing resets the next one.
For walking triggers, a step is 48 pixels of travel. Magic can wait for every
third or fifth step. Steps during recharge can be skipped.

For an arcing attack, point at the place where you want it to land. A circle
shows the destination, up to 480 pixels away. You can also ask for a drop
over an enemy, a row of allies or an orbit that expands while you run.
To recover a dropped form marked with a gold ring, move more than 44 pixels
away and come back within 24 pixels before it expires.

Homing can start after a delay or midair pause. Ask for the nearest, farthest,
healthiest or weakest foe when pursuit starts. With a target lock, the spell
passes through bystanders. A short ring marks the foe it picks. A spell can also fly to a foe before
entering orbit. A follow-up can wait for a complete turn.
When a shot splits, its children can keep the original direction or pick
a new target. Keeping a strongest-foe aim carries its cost into the split.
An attack that spends charges earned on contact still pays for the hits
that built up those charges. Two charges per attack means seven one-charge
hits can fund three attacks and leave one spare charge.
Follow-up attacks can be restricted to the original enemy or sent to a
different one. A relay pauses on each recipient before seeking another.
You can also ask for a response when an enemy approaches, a burst where two
moving forms meet, or a bonus on every third cast. Tell the deity which
object should move and where. A push away from the spell's center can send
an enemy toward you. A push away from you uses your position instead.

Utility spells can be useful without dealing damage. A barrier pays the remaining
incoming damage after dodge and armor until its capacity runs out or its source
expires. You and your helpers can recover up to eight HP from spells in any
three seconds, even across waves. A healing spell can wait for that
allowance to return. If every part of an automatic heal starts at half
health or below, the spell can space casts three seconds apart to make
room for both immediate and delayed recovery. It checks your health again
before it casts. If you see the recovery warning on a manual spell,
press your cast key again when the warning clears. A mixed spell can
still attack while healing is unavailable. Check **Details** for advice
on spacing your casts.

A field locked to one enemy can hit it once or keep hitting it, depending
on the spell. Reapplying a shared burn or poison refreshes its timer.
Only independent sources can run separate doses of that effect on the
same enemy. Overlapping slows use the strongest active slow. Bosses take
half the slow and resist stuns.

A dash takes six physics ticks and leaves you vulnerable. Exchanges skip bosses. Collectors
take existing loose crystals, and each crystal can pay out only once.
A fetching familiar flies to a drop and looks for another if you get
there first. A familiar can also remember two nearby places where ordinary
foes fell, fly to them and trigger a new effect on arrival.
An evasive dash checks nearby enemies before it moves. It can stay put if
none of its short paths improves your position. You can still take a hit.
Backtracking retraces up to one second of your recent walk. You can still be hit.
Your health, crystals and the passage of time stay in the present.
Steering lets you turn during a glide. A grapple pulls you toward the
enemy you actually hit and stops if it disappears. Intercepting a shot
requires an enemy that fires. A barrier also works against contact damage.

Recoil pushes you opposite the launch direction. A glide carries you for
0.8 seconds. A rechargeable barrier can use actual crystal pickups to recover
up to four protection points at a time. A veil sends a few ordinary enemies
toward your last visible position. You must stay inside, and enemies can
still hurt you on contact. If a spell needs a boss or shots that won't appear
in the next wave, the card warns you.

Fear can send a foe away from you or from a summoned object. A lure draws
up to three ordinary foes toward its source. A line between two posts can
stun or shove enemies that cross it. You can still walk through it.
Poison and burning deal damage over time. Panic makes a foe change direction repeatedly.
Charm temporarily recruits one living enemy per application for up to one
six-damage attack against another ordinary foe. Your prayers skip allies until
they turn back. Bosses resist all three effects. Spreading a spell across
more targets or copies shortens these effects. Check **Details** for the
duration of each one. Shrinking halves an ordinary enemy's size and speed
and prevents attacks briefly. Transfiguration replaces its appearance with
the striking form and leaves it motionless and harmless for a moment. Both
wear off. The same enemy keeps its remaining health. A vulnerable companion has a
visible HP bar and can be destroyed by ordinary enemies or incoming shots of
up to 16 damage. Reaching the end of its lifetime is a separate trigger.

Read the card for the trigger, cooldown, effects and any parts left out. Select
**Details** for the timeline, limits and comparison. On a long card, use
**Page Up**, **Page Down**, **Home** or **End** to read the conversation,
then **Tab** to reach the buttons. These keys keep their usual editing
functions while typing. An upper damage limit
assumes successful hits. A spell can still miss. By default, the game picks
an affordable recharge between 1.5 and 6 seconds for a new simple design.
Repeated hits can refresh a single ongoing burn or poison on the same enemy.
An extra hit can still trigger its own follow-up attack. Power is a ceiling
on the priced effects. It does not predict how much damage enemies will take.
If a conditional effect never appeared in trial fights, the card warns you.
To change an offer, describe
the change and press **Send**. Use **Earlier** and **Latest** to compare.
Choose **Accept spell** to equip one. Use **Options** to begin a new prayer,
reshape an equipped spell or go offline. Replacing a spell needs a second
confirmation and removes its spell-specific upgrades.
A run has six independently executing prayer slots. A new run starts empty; choose a free authored starter or create a prayer at the first altar. Watch the trigger and cooldown
in the arena. Some casts are automatic or require taking a hit.

## Connection and privacy

Offline play includes all three realms subject to normal unlocks, twenty waves, purchases, three alternative free authored starters and checked free upgrades. A bound prayer
keeps working for the rest of the run if the connection drops. The remaining
curated authored attacks can still be purchased once each if you chose a starter.
Creating or reshaping a custom prayer needs OpenAI GPT-6 Luna. The game contains no key, model weights,
recorded answers or offline text generator.

To opt in, have your trusted environment provide an authorized OpenAI API credential
to the game process as `OPENAI_API_KEY`. If your vault uses another name, set
`LUNA_KEY_VARIABLE` to that variable's **name**. Never put a key in the game folder,
a prayer or a command line. The only service destination is
`https://api.openai.com/v1/responses`. The game supports an HTTP CONNECT proxy
through `HTTPS_PROXY` with an HTTP host and port. TLS verification stays enabled.

Open **Pray**, select **Enable Luna**, then **Send**. Enable alone sends nothing.
The short route takes three calls when it works on the first try. Luna
selects the actions and their appearance. The game runs twelve trial fights
before Luna compares the result with your request. Check any warning on
the card and try the spell before binding. The game can verify a hit or
a completed orbit, but only you can judge whether the shape looks right.
One wish and its clarifications share a limit of 20 billable API calls. A new
wish or a change to an issued offer starts another allowance. The header shows
the remaining calls and a Disconnect button while connected. Two identical
rejections without a change in the draft or available actions stop the request.
Luna uses medium
reasoning by default. Each call allows up to 4,096 output tokens including
reasoning. This can increase wait time and cost. For a controlled comparison
set the process variable `LUNA_REASONING` to `none`, `low` or `medium`. Any
other value uses medium. The limit stays the same in each setting.
Your prayer, replies
for the current draft, relevant spell details and recent combat totals go to
OpenAI. Keep personal information out. Closing the visit clears the conversation.
If a reply fails after testing, the game can keep the checked draft during
the visit. **Retry tested draft** asks for the same spell and spends another
call from the same allowance. Choose **New wish** to enter changes instead.
Only an offer you accept can equip the spell.
The game requests `store=false`. Provider retention rules and current API pricing
still apply. Cancelling cannot undo charges for a request already sent.
A configured key alone does not establish that live spell synthesis works.

Source attribution is in `LICENSE`, `assets/CREDITS.md` and `notices/`.
