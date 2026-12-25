# The Unanswered

A single-player arena game in Godot. Choose one of eight wanderers. Survive twenty
waves with up to six weapons and a single spell that you can renegotiate between
fights. The arena, purchases, upgrades, familiars and spell effects run locally.
New natural-language prayers use the opt-in GPT-6 Luna adapter.

This is a playable prototype. The offline checks drive real combat with explicitly
scripted tool inputs. Passing those checks does not establish that a live provider
can design the same spells. There is no bundled key, model or automatic download.

## Play

Open `project.godot` in Godot Standard and press **F5**. For a packaged Linux build,
extract the archive and launch `TheUnanswered.x86_64` beside its PCK. See
[the player guide](docs/PLAY.md) for controls, prayer, privacy and API setup.

Use WASD or the arrows to move. Weapons fire automatically. After the first wave,
press **F4** in the shop. **Pass & upgrade** works offline. With authorized API
access, **Enable Luna** lets you send a prayer. Ask what should appear, how it
should move, and what should trigger its effect. Read the offer, counter it if
needed, bind it and choose a free improvement. Press **Ctrl+N** to continue.
Invoke a manual cast with **Q**. Pause with **Esc**.

## How it works

* `scripts/WaveManager.gd` advances the fight at 60 Hz. The player, enemies,
  pickups, spells and projectiles share that clock. Contacts use swept motion and
  stable order. Enemies issue receipts for actual health loss and defeat.
* `scripts/prayer/` manages the audience, strict Responses function calls,
  cancellation, deadlines, stale replies and English/Russian offer cards.
  The game writes the displayed dialogue from validated information.
* `scripts/spells/SpellContract.gd` defines closed data types. The compiler
  checks drawing geometry, handles and event producers. The budget prices all
  branches, bounds concurrent work and rejects feedback without finite progress.
  A cancellable worker compares a proposed spell on paired seeded arenas.
* `SpellRuntime.gd` interprets the compiled rules in both combat and simulation.
  Bodies, links, statuses and queued effects belong to a cast. A thread can outlive
  its maker. A transfer records a gap in a path. An enemy's defeat can fund a
  temporary ally only once.
* `SpriteCompiler.gd` builds articulated pixel art from bounded components.
  Palette and pose are independent of collisions and damage. `SpellView.gd` reads
  combat events to draw cast cues. The renderer cannot award an effect.
* `Grimoire.gd` owns the run's binding, prior launch and upgrade choices. It
  checks the quoted version again at commit. Each shop visit offers at most one
  free upgrade. Going offline preserves the current run's equipped spell.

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
godot --headless --path . --import
godot --path .
tools/export-linux.sh ../release
```

The export script uses the committed HEAD, an isolated environment and an
allow-list of source directories. It checks the template, exports, writes the engine
notices, inventories the game pack from an empty project, launches the release
headlessly and verifies checksums. The output includes a Linux folder, ZIP,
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
godot --headless --path . --fixed-fps 60 res://tests/Journey.tscn -- --two-waves
```

The second command runs the ordinary suite at 30 and 120 simulated presentation
rates and compares the ordered combat digests for all 23 cases and their controls.
The isolated crowd check pairs identical late-wave lanes with and without a spell.
For the rendered fixtures, open `tests/Showcase.tscn` and press **F6**. For a
normal-speed scripted playthrough, open `tests/Journey.tscn` and press **F6**.
They run the production Main scene and shop with an offline test transport.
Recordings stay in `.godot/arena-replay/` and `.godot/journey/`. Neither test
scene is the release entry point.

### Optional live check

Only with explicit approval for paid OpenAI usage, a configured runtime credential
and Python 3 available, run `tools/verify-live.sh --live-smoke`. This uses the
production adapter to negotiate one branching web, request one change, bind an
offer, choose an upgrade and exercise it in wave two. It stops at a combined
16-request ceiling. No automatic rerun or fallback model is used. A failed
structural check or a missed collision needs review. The smoke is a narrow
integration test and does not measure generalization. The default offline tests
make zero provider calls.

## Credits

The project preserves [Brotato Mini](https://github.com/BLXCKBXXST/brotato-mini)
by BLXCKBXXST at `ab52774144f321c5e68336f6a8bf4dbc2d56a734`, via
The Unanswered at `ba5df2d2e721514087f50ad84863f8242de72862`, with its Git
history. See the [original README](README.upstream.md), [MIT license](LICENSE),
[original CC0 credits](assets/CREDITS.md), [asset provenance](notices/ASSETS.md),
[runtime](notices/RUNTIME.md), [hosted service](notices/MODELS.md) and
[data notes](notices/DATASETS.md).
