# The Unanswered

Survive twenty waves in one arena. Collect the purple crystals and spend your materials
between waves. The Warden starts with extra health. Red warning rings mark incoming
enemies. On waves 5, 10, 15 and 20 the boss must fall.

## Start

Extract the whole archive on Linux x86_64. Keep `TheUnanswered.pck` beside
`TheUnanswered.x86_64`. Open the executable or run `./TheUnanswered.x86_64`
from the extracted directory. If an archive tool lost the executable bit, restore it
with `chmod +x TheUnanswered.x86_64`. The game uses OpenGL Compatibility.

## Controls

| Where | Keys | What happens |
| --- | --- | --- |
| Title | Tab, Shift+Tab, Enter | Choose a wanderer and begin |
| Title | F2 | Remap movement or casting, enlarge text, mute sound or reduce motion |
| Arena | WASD or arrows | Move. Guns fire at the nearest enemy in range |
| Arena | Mouse, Q | Aim directional spells and invoke an equipped manual spell |
| Arena | Esc | Pause or resume |
| Shop | F1, F2, F3, F4 | Weapons, training, relics, prayer |
| Pray | Ctrl+Enter, Esc | Send a prayer or cancel a pending request |
| Shop | Ctrl+N | Go to the next wave. Any pending request and unclaimed upgrade are lost |

## At the moon's altar

Prayer is optional. On the first visit you can always select **Pass & upgrade**.
Pick one of three free improvements, then make purchases in any tab. Keep an eye on
the six weapon slots. Combining identical weapon tiers can free a slot.

A connected game lets you describe what should appear, how it moves, when it acts
and what happens afterward. Try asking for an ally that catches one foe and leaves
a lingering mist. Read **What happens**, **When** and **Limits**. **Show timeline**
gives more detail. The card describes what the engine accepted. A damage limit is
a maximum, so an empty cast can still miss.

**Counter** revises a selected offer. Compare it with the earlier version, then
**Bind spell** to equip one. Later you can reshape it, keep it and upgrade, or
confirm its replacement. Replacing it also removes its spell-specific improvements.
A run has one spell slot. A new run starts empty. Watch the trigger and cooldown
in the arena. Some casts are automatic or require taking a hit.

## Connection and privacy

Offline play includes all twenty waves, purchases and free upgrades. A bound spell
keeps working for the rest of the run if the connection drops. Making a new one or
reshaping it needs OpenAI GPT-6 Luna. The game contains no key, model weights,
recorded answers or offline text generator.

To opt in, have your trusted environment provide an authorized OpenAI API credential
to the game process as `OPENAI_API_KEY`. If your vault uses another name, set
`LUNA_KEY_VARIABLE` to that variable's **name**. Never put a key in the game folder,
a prayer or a command line. The only service destination is
`https://api.openai.com/v1/responses`. The game supports an HTTP CONNECT proxy
through `HTTPS_PROXY` with an HTTP host and port. TLS verification stays enabled.

Open **Pray**, select **Enable Luna**, then **Send**. Enable alone sends nothing.
One submitted message can use up to 20 billable API calls. Your prayer, relevant
spell details and recent combat totals go to OpenAI. Keep personal information out.
The game requests `store=false`. Provider retention rules and current API pricing
still apply. Cancelling cannot undo charges for a request already sent.
A configured key alone does not establish that live spell synthesis works.

Source attribution is in `LICENSE`, `assets/CREDITS.md` and `notices/`.
