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

1. On the animated main menu choose **Begin**, then Moonwell Cloister on
   Normal, **Choose pilgrim**, and Pilgrim (or Warden for extra health).
   Choose **Begin vigil**.
2. Follow the golden arrow to the altar and press **E** nearby. Speak to
   **Vesper** using a configured provider. The first generated prayer costs
   zero in-game offerings; provider fees are separate. Ask for an attacking
   prayer: an attackless first binding cannot consume your free slot.
3. Try the checked offer in practice if you wish. Its compact card gives
   its real form, effects, activation and cooldown. **Details** exposes
   limits, omitted requests and uncertain test results. Bind it, then
   **Leave altar** and approach the mint-green next-trial marker. Press E
   to begin. Normal campaign attacks act automatically or on real conditions;
   there is no manual cast button or active-weapon switching. The six cell
   thumbnails show the actual bound spells and their independent cooldowns.
4. Move, gather offering crystals and survive. When a normal trial's timer
   expires, no additional ordinary enemies spawn. Defeat the remaining
   original foes (temporarily controlled foes must return to the fight),
   then you have a short collection grace. Guardians still must fall.
   When XP earns a level, a dedicated, free three-choice blessing pauses
   the same fight. Choose a target prayer and an improvement, then resume
   the same wave; extra earned choices are presented one at a time.
5. In an interlude, walk to the next-trial marker whenever ready. The gold
   prayer altar appears only when the actual binding price is affordable;
   the separate market appears only when there is an affordable purchase.
   Leave either without advancing the wave. Gifts compete with prayer
   bindings for the same offerings; at most one run-only gift per chapter.

Six slots run independently. After the free first custom prayer, bindings
cost 24, 42, 60 and progressively more offerings. The price is checked before
any provider request. Full slots require explicit replacement confirmation.
The last damaging prayer cannot be replaced by an attackless one. Normal
campaign manual-cast requests are adapted before compilation where legal,
with the actual behavior tested and any changed timing or target described
in Details. Unavailable manual controls cannot secretly be installed.

**Offline Practice** is a distinct, explicitly selected test/dev route, not
an automatic fallback from a missing provider. It permits curated authored
Sunshard, Moonring or Thorn Wisp, with the two remaining attacks costing 24
and 42 offerings, and one optional Rain Bead or Knell companion for 24.
It makes no real provider requests. These authored weapons are real compiled
content, never presented as generated answers. Its manual-control examples
are retained for legacy/native testing only; the normal game is automatic.

## Map opportunities

- **Moonwell Cloister:** hold two available wells across different chapters to
  reveal a hidden reliquary. Follow the violet inlay to claim the secret.
- **Cinder Foundry:** copper lanes display a visible warning band before they
  become hazardous. Leave the lanes or reach the valve and press **E** to
  cool them temporarily; the valve has a recharge period. Quench during a
  red warning or hot interval in two separate five-wave chapters to earn the
  Cinder Seal. Idle cooling helps survival but never earns a seal mark.
- **Eclipse Observatory:** follow the rotating active beacon and complete all
  three across the vigil to reveal the missing star. A hollow square marks the next unconsecrated star; local progress and
  arena cues show when to move. The optional small map is available via F3.

Each realm has two native local enemies. Moon Wisps weave sideways and
Veiled Acolytes pause before a marked vow pulse; leave the ring. Kiln Rams
lock a visible charge lane; move perpendicular. Cinder Vents emit a
warning pulse only in a live copper warning lane; cooling the valve cancels
it, but the living enemy can still deal ordinary contact damage. Astral
Watchers telegraph a fixed line (not a projectile) and Beacon Moths pursue
an active beacon while you try to keep the vigil. These creatures still
obey prayer slow, displacement, immobilization, charm, hold and hit rules.
Hard vigils introduce the realm's specialists sooner and more often.

Only one shrine belongs to each five-wave chapter. The arena uses local
shrine progress rings and object interaction cues, not a floating dashboard. Your unlocked realms save locally. Clear a realm on Normal to earn its own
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
The offline acceptance smoke selects **Offline Practice** explicitly, observes
an actual damaging combat hit, earns a level and verifies the dedicated
combat blessing before resuming the same wave. The separate normal scripted
protocol fixture does not establish a live-model result.
Headless fixture checks are not a substitute for graphical Windows review.

## Controls

| Where | Keys | What happens |
| --- | --- | --- |
| Main menu | Tab, Shift+Tab, Enter | Navigate Begin, Chronicle, Options and Quit |
| Menu | F2 | Display, text, sound, reduced motion and keyboard settings |
| Arena | WASD or arrows | Move (prayers activate themselves) |
| Arena | E | Nearby world altar, next trial, market, valve, relic or offered vigil |
| Arena | F3 | Toggle the small map |
| Arena | Esc | Pause or resume; return to realms or quit with confirmation |
| Prayer | Ctrl+Enter | Send the current wish when affordable and enabled |
| Prayer | Esc | Cancel the pending request or return to the arena |
| Blessing | Tab, Enter or click | Pick a target and one of three free improvements |

Borderless fullscreen is the normal desktop default; Windowed is available
under Options. Text size, sound, motion, display mode and compatible key
bindings are saved. Abandoning a run cannot award a clear or discovery.

## At Vesper's altar

The altar scene follows the actual prayer request. Vesper's chamber
weaves three seals for form, movement/cadence and effect. They begin
unknown and light only when a real priced proposal or canonical graph
provides that category. The checking scene depicts the real compiled
candidate; the tested-candidate beat means the native tests completed,
not that every wish clause was fulfilled. A checked offer reveals its actual sprite;
Try spell and Bind are immediately available, even during the short visual
flourish. Cancel remains available while the request is active. Reduced
motion shows the same stage and offer without animation.
The normal Try spell arena uses the same automatic targeting as the live
run, not the mouse cursor. A declared movement or cardinal direction still
works as designed. The offer describes the actual emission origin and
repeat cadence where relevant, so a familiar's child shots can be checked
before binding. An illustrated shape is not proof of an intended effect.


Each earned level adds 5 maximum HP and restores up to 10 HP immediately.
The free blessing is separate from the offerings-based altar. It pauses
combat and offers three checked choices without provider calls. If a changed
prayer is selected, its existing casts retire safely and its remaining
cooldown is retained; the other bound prayers and the wave continue.
Permanent Chronicle entries record only earned outcomes, not power bonuses.

When an area is too crowded for a complete search, the spell indicator
shows a warning. An automatic cast will retry. In the normal campaign automatic casts retry; manual controls are confined
to explicit old practice/legacy fixtures. A blocked launch costs no
cooldown. A spell already in flight keeps its original cooldown.


A helper can gain another shot, your sword can swing in a wider arc, and a
returning bolt can fly farther before turning back. One choice pays for the
whole change. A third shot also needs enough hits left for it to land.
You may see another chance to improve a favorite part alongside new choices.
If the spell has run out of useful changes that fit, you can still choose
a verified character improvement.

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
ally that catches one foe and leaves a lingering mist. You have 1,000 characters
for a new wish or when reshaping a spell, and 240 for a follow-up. When Vesper asks
a question, write your own answer or select **Suggest a reply**. You can edit that
suggestion before pressing **Send**. Your draft stays with the current ritual.
Leave altar retires that visit.

You can specify details that change the fight. Tell Vesper whether a spell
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
Normal-mode practice uses the same automatic activation and movement.
Manual aim/casting examples below describe the explicit offline/legacy tools.
Use **Change group** for a swarm, column, boss or wall, and **Reset** for a
fresh attempt. These short fights use practice opponents, simulated damage and
test crystals. You keep no rewards. A waiting escape prayer explains when there is no safe route; find nearby danger so the automatic trigger can retry. **Esc** returns to the same card. Practice
doesn’t send any requests or change the run.

Spells can cycle between forms or select a form at random. Manual mode
switching exists only in explicit old practice/legacy fixtures. A choice lasts for the entire cast, including delayed effects. A projectile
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

Normal arcing attacks need an automatic target or fixed placement that the
actual compiler can support. Explicit cursor placement is not offered in
normal mode. You can also ask for a drop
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
before it casts. Recovery-limited automatic spells retry once their actual healing conditions
are met. A mixed spell can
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
If a conditional effect never appeared in trial fights, Details describes the
limit or uncertainty.
To change an offer, describe
the change and press **Send**. Use **Earlier** and **Latest** to compare.
Choose **Bind prayer** to equip one. Use the relevant New, Reshape or Refine
action; the connection control can disconnect a provider. Replacing a spell needs a second
confirmation and removes its spell-specific upgrades.
A normal run starts empty and your first attacking prayer is generated free
of in-game offerings. The six independent icons represent equipped prayers.
Real automatic conditions include taking a hit or moving.

## Connection and privacy

Explicit Offline Practice includes the three realms subject to normal unlocks,
curated authored prayers, purchases and checked free upgrades. It is not a
connected live run and no actual provider request is made. A normal bound
prayer keeps working for the rest of its run if the connection drops; there
is no automatic authored fallback.
Creating or reshaping a custom prayer needs OpenAI GPT-6 Luna. The game contains no key, model weights,
recorded answers or offline text generator.

To opt in, have your trusted environment provide an authorized OpenAI API credential
to the game process as `OPENAI_API_KEY`. If your vault uses another name, set
`LUNA_KEY_VARIABLE` to that variable's **name**. Never put a key in the game folder,
a prayer or a command line. The only service destination is
`https://api.openai.com/v1/responses`. The game supports an HTTP CONNECT proxy
through `HTTPS_PROXY` with an HTTP host and port. TLS verification stays enabled.

Open the altar, select the displayed connection control, then **Pray**.
Enabling alone sends nothing. The player-facing deity is Vesper; the technical
provider model remains OpenAI GPT-6 Luna.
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
