# Development and verification

## Run from source

Open `project.godot` in Godot Standard and press **F5**. For a packaged Linux build,
extract the archive and launch `TheUnanswered.x86_64` beside its PCK. See
[the player guide](PLAY.md) for controls, prayer, privacy and API setup.

Use WASD or the arrows to move. Weapons fire automatically. After the first wave,
press **F4** in the shop. Each level earns a choice you can spend offline. With authorized API
access, **Enable Luna** lets you send a prayer. Ask what should appear, how it
should move, and what should trigger its effect. Read the offer, counter it if
needed, choose **Accept spell** and spend any earned picks. Press **Ctrl+N**
to continue. A clarification keeps the accepted parts of the draft. Suggested
answers stay editable until the player presses **Send**.
Invoke a manual cast with **Q**. Use **E** to switch modes on two-mode spells.
Pause with **Esc**.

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

See [combat checks and replay](COMBAT-CHECKS.md) for individual
regressions, the optional private combat record, exact offline replay,
alternate player inputs and rendering a short clip.
