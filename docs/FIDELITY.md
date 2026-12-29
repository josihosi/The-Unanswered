# The Unanswered — prayerbound campaign (feature/game-fidelity)
**Work in progress; the original benchmark and model-training snapshot remain independent.**
The default game now leads into a campaign; launch with `-- --legacy` for
the inherited benchmark-facing loop. No generated model responses are shipped.

## Design direction
- **Every offensive implement is a prayer.** Six independent binding slots,
  their own cooldowns, authored offline Sunshard clearly labeled, free first
  generated prayer, then escalating prices. Full slots require explicit
  replacement. An attackless set cannot enter combat.
- **Spatial decisions, not only menus.** A safe, walkable interlude after each
  trial sends the pilgrim to an actual altar. During combat, holding a shrine
  for three seconds exposes the player to the crowd. Map clues reward detours.
  Earned blessings pause the same combat wave immediately; choose one of three checked
  options, then bargain for new prayers if desired.
- **Four chapters, twenty encounters, four guardians.** Each chapter has
  Opening, Pursuit, MEGAWAVE, Onslaught and Guardian. Real scheduled surges
  replace some ordinary cadence, flank warnings precede native birth markers,
  the chapter ladder and next encounter are compactly signposted; altar
  interludes are deliberate breathers. Hard vigils add an extra surge/pincer
  and earlier/more local specialists rather than blanket HP inflation.
  Ordinary waves stop spawning at their timer, then require actual foes
  cleared and a short collection phase. Guardian waves end on their defeat. No endless fresh enemy
  spawns after guardian overtime. Guardian trials use smaller realm-specific
  live budgets (26/32/38 including the guardian and its echoes, rather than
  55 survival enemies); once the guardian warning appears, reinforcement
  batches slow to one at a time to create a readable targeting opportunity.
  Shared runtime keeps real contacts and
  the deterministic compiler; no fabricated provider replies.

| Realm | Distinct encounter and activity | Progression |
| --- | --- | --- |
| Moonwell Cloister | Slate paths, green moonwells; hold two wells across the vigil to reveal the Mossbound Reliquary | Available |
| Cinder Foundry | Timed hot copper conduits with visible warning; step away or reach cooling valve; quench during warning or heat in two different chapters to reveal the Cinder Seal | Available, harder |
| Eclipse Observatory | Star atlas, active beacon rotates; complete each beacon across the vigil to reveal Missing Star | Unlock after consecrating both prior realms |

All maps stay within the native 1300×1300 rectangular arena, so generated
spell-wall/collision semantics do not change. Painted architectural lines
are not fake collision obstacles. New terrain effects use real combat health.
Progress is stored locally in `user://campaign-progress-v1.cfg`. The feature
project uses a distinct custom user-data directory, **The Unanswered - Fidelity
Playtest**, so the original release never shares its progress or logs.

## Visual language and focused selection

Shared interface palette: ink indigo `#141321`, panel `#1D1D30`, raised
surface `#28263A`, parchment text `#EFE7D8`, muted gold `#E5C17A`, muted text
`#B9AFC2`; mint for success, coral for danger, lavender for ritual effects.
Keyboard focus has a distinct pale expanded outline; selected state uses an
earned-gold border, disabled text remains readable. Fifty-seven opaque
sRGB contrast calculations met minimum 4.63:1 text and 3.01:1 focus/control
boundaries. These are design-token calculations, not a live accessibility audit.
Realm/mode selection and Pilgrim selection are separate focused pages with
pinned primary navigation, concise real lock conditions, and no title tagline
or provider wall. The actual altar explains offline and connected prayer use.
The altar changes focus with the live dialogue or offered binding; a separate
combat blessing presents earned free choices. Market cards show their actual
buying actions and costs without a prayer navigation bar. The
first vigil teaches movement, local altar interaction, then the first actual
paid prayer hit and earned blessing through contextual gameplay messages.
Only real positive spell hits and successful material claims generate the
throttled existing hit/chime cues; reduced motion avoids the HUD color pulse.
Pause and result use one actionable primary and real per-run stats, with
separate earned-reward notice only when a realm completion unlocks something.

## Controls
- WASD (or remap): movement
- E: interact with nearby world altar, valve, or revealed relic
- Q: invoke selected prayer
- R: switch its mode if present
- 1–6: select prayer slot
- Mouse: aim; UI buttons show actual equipped/upgrade options
- Esc: pause in the arena

Original role portraits, enemy sprites and relic icons are documented in
[asset provenance](../assets/FIDELITY_ART.md). Eleven pilgrims have distinct
silhouettes and real survivability, movement or materials tradeoffs: eight
starting roles and three earned through ordinary realm victories. Six
original realm enemies have real movement or telegraphed abilities and
map interactions, not inherited sprites dressed in different colors.

## Research inspirations (mechanical principles, not copied assets)
- [Megabonk official store](https://store.steampowered.com/app/3405340/) and
  [developer updates](https://steamcommunity.com/app/3405340/allnews/?l=english):
  spatial opportunities and recognizable interactable markers.
- [Brotato official store](https://store.steampowered.com/app/1942280/):
  readable encounter budgets and a predictable preparation window.
- [Vampire Survivors Adventures FAQ](https://poncle.games/adventures-faq):
  distinct chapter objectives and unlock conditions.
- [Risk of Rain 2 official developer updates](https://store.steampowered.com/news/posts/?appids=632360&enddate=1555083966):
  macro time/reward and readable objective progression.
- [Hades developer FAQ](https://www.supergiantgames.com/blog/hades-faq/):
  meaningful combinations and choice identity.

## Verification
Use a fresh isolated XDG config/data/cache directory in CI; never write fixture
progress into a real player's saves. After importing the project,
`tools/test-fidelity.sh` runs the five focused native fixtures serially
in separate disposable profiles with no forwarded provider credentials.
Equivalent individual headless commands (run each with an isolated profile):

```sh
godot --headless --path . --script res://tests/PrayerLoadout.gd
godot --headless --path . --fixed-fps 60 res://tests/PrayerCombat.tscn
godot --headless --path . --fixed-fps 60 res://tests/FidelityCampaign.tscn -- --fidelity-test
godot --headless --path . --fixed-fps 60 --script res://tests/run.gd -- Fields Control Choices Weaving BossRoute UpgradeRules
```

The campaign fixture uses production Main and native UI handlers as well as
real E input. Purpose-built setup controls place the player at selected map
features and invoke map completion for the persistence test; this is not
evidence of a full 20-wave win, graphical quality, or live LLM output.

## Disposable Windows playtest export

The feature branch includes a distinct `Windows playtest` export preset.
Use a clean checkout and a matching **official Godot Standard editor and
Windows x86_64 release template**. The inherited release pins Godot 4.7.2;
cloud native tests currently use Godot 4.8, so do not mix executable/template
or pack versions. Install the matching templates from Godot's official
[releases](https://github.com/godotengine/godot-builds/releases) if needed.

With the matching Godot console executable on your PATH, PowerShell:
```powershell
$build = Join-Path $env:TEMP "Unanswered-Fidelity-Playtest"
if (Test-Path $build) { throw "Use a fresh build directory." }
New-Item -ItemType Directory $build | Out-Null
godot --headless --path . --editor --import --quit
godot --headless --path . --export-release "Windows playtest" "$build\TheUnanswered.exe"
```
Keep the generated executable and pack together. Preserve the existing
normal-game executable, shortcut and saves. For automated tests use an
isolated profile; for a human smoke-test choose a separate Windows user or
disposable Godot user-data environment, start without an API key, walk to
explicit Offline Practice altar, bind Sunshard, hit an enemy in real combat, earn an upgrade and
choose one of the three blessings before the next trial. Do not replace
the normal release until that build has been verified graphically.
