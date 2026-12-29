# Fidelity branch pixel art

The fidelity update replaces the visible 16×16 entity textures from the inherited Kenney Tiny Dungeon tile selection with original artwork designed specifically for **The Unanswered**. The player, four enemy classes and four boss textures share one hand-authored occult fantasy palette. Each role avatar uses the same canvas, nearest-neighbor filter and render-scale assumptions as the original entity textures; the pilgrimage silhouette is the default. Enemy eye/core clusters, limb profiles and armor distinguish the classes independently of color. The final boss uses an eclipse and crown silhouette instead of another horned knight.

The following assets were generated from newly authored pixel matrices and crisp Pillow vector primitives (no tracing, sampling, image downloads, asset redistribution or scaling of third-party artwork):

- `sprites/player.png`: base pilgrim.
- `sprites/player_{pilgrim,warden,emberbound,seer,penitent,nomad,thorn,fateweaver}.png`: separate role avatars.
- `sprites/enemy_{fast,light,tank,elite}.png` and `sprites/boss_{dash,shoot,summon,final}.png`: hostile entities.
- `icons/acc_*.png`, `icons/upg_*.png`, and `icons/coin.png`: 20 original, cohesive accessory, upgrade and material glyphs.

These are 37 original 16×16 RGBA transparent PNGs, generated for this project with AI-assisted hand-authored pixel designs and the existing procedural art workflow; intended for distribution under the project's existing CC0 asset terms. The old weapon glyphs, projectile sprites, floor texture, font and deity art are not changed here. The runtime-generated prayer sprite renderer is entirely untouched.

The entity and UI contact sheets were reviewed at high integer zoom and realistic in-game-scale previews to check edge contrast, distinct silhouettes and readability against dark neutral and tinted arena backgrounds. Boss-specific extreme color modulation should be disabled on the fidelity route to preserve intentionally authored color contrasts; the original benchmark route may retain old modulation for visual parity. No mechanical collision shape or runtime damage calculation was changed by these assets.

## Realm interactables

The realm set adds eleven original 24×24 RGBA transparent sprites for the existing altar, shrine, valve and concealed-relic interaction markers. They are drawn from original pixel-scale polygons, ellipses, rectangles and line clusters using the same palette and hard alpha as the entity set; use nearest-neighbor filtering and a centered 48×48 draw rectangle for crisp integer 2× scaling. These use distinctive silhouettes and explicit dormant/active state changes, not merely recoloring. None of the icons changes interaction radii, collision, encounter scheduling or the reward ledger.

| Asset | Visible role and pose |
| --- | --- |
| `world_altar.png` | Gilded lectern with an open manuscript, gold glint. |
| `world_moonwell.png`, `world_moonwell_dormant.png` | Cloister's stone octagonal water basin, luminous crescent vs still dark pool. |
| `world_furnace.png`, `world_furnace_dormant.png` | Foundry's brass and ash furnace, open fire chamber vs shut metal grate. |
| `world_beacon.png`, `world_beacon_dormant.png` | Observatory's silver astrolabe, four-point illuminated star vs dim aperture. |
| `world_valve.png`, `world_valve_quenched.png` | Foundry's recognizable brass pipe and wheel, vertical handle vs rotated diagonal spokes. |
| `world_relic.png`, `world_inlay.png` | Hidden discovery, floating violet seal vs engraved flat dark floor inlay. |

The world-object contact sheet was visually reviewed at integer 4× zoom, representative arena-background 2× render size, and grayscale 2× silhouette comparisons before saving. Every image was re-opened and validated against its original generated pixel bytes, binary alpha, nonempty footprint and exact dimensions. These are additional original procedural assets for the project under the same intended asset terms above.

## Reproducing the source art

The fully reproducible authored source is checked into `tools/art/generate_fidelity_entities.py` (37 entity and UI-icon PNGs) and `tools/art/generate_fidelity_world.py` (11 realm objects). Both scripts use only Python and Pillow, contain the original palette and drawing definitions, and have no external image, network, workspace-path or credential dependencies. The generators were verified with Pillow 13.0.0; another Pillow release may encode PNGs differently, so compare decoded pixels as shown below.

From the repository root, generate a fresh copy without overwriting tracked game assets:

```sh
OUT=$(mktemp -d)
python3 tools/art/generate_fidelity_entities.py --output-dir "$OUT" --verify-against assets
python3 tools/art/generate_fidelity_world.py --output-dir "$OUT" --verify-against assets
```

`--output-dir` is required. Existing destination files are refused unless `--overwrite` is explicitly supplied; the reference directory cannot equal the output directory. `--verify-against assets` checks every regenerated image against its committed counterpart by exact decoded RGBA pixels and reports a deterministic manifest digest. All 48 images were independently regenerated to a fresh directory and verified against Git's committed PNG bytes as well as decoded pixels using the recorded Pillow version. No engine import or network access is required.

## Realm fauna and earned pilgrims

Nine additional original 16×16 RGBA transparent sprites, independently
regenerated to identical pixel and PNG bytes with hard alpha. Each has a
unique shape, not a generic recolor: Moon Wisp (crescent vapor), Veiled
Acolyte (masked staff bearer), Kiln Ram (angular horn), Cinder Vent (chimney
and grate), Astral Watcher (geometric eye), Beacon Moth (winged silhouette).
The three earned pilgrim avatars are Moonward (green-silver crescent cloak),
Ash Courier (copper messenger with scarf and satchel), and Starbound (violet
astral scholar). They use the existing render scales and original CC0 asset
terms, without any copied or externally downloaded art.

Reproduce the six creatures with `tools/art/generate_realm_enemies.py` and
the three pilgrims with `tools/art/generate_unlockable_pilgrims.py`, each
with an explicit `--output-dir` and optional `--verify-against` path.
The entire fidelity entity/icon/world-marker set now has 57 original PNGs:
46 16×16 and 11 24×24. Existing prayer renderer and native hit geometry are
not modified by source artwork.

## Chapter gift icons and Cloister presentation

Eight additional original 24×24 RGBA hard-alpha pixel icons distinguish Wind
Sandals, Iron Rosary, Moth Silk, Alms Seal, Pilgrim Balm, Mercy Lantern, Eclipse
Bell and Amber Heart. Original procedural CC0 asset terms, no external art.
Reproduce with `python3 tools/art/generate_campaign_gifts.py --output-dir "$OUT"
--verify-against assets`. Independent pixel and PNG-byte replay validated the
full set; decoded manifest SHA-256
`43fc3ba55cc9ac2de2a31347d3049c5c5b690dbd12a65ac2970152306e1fbb7d`.
The fidelity set now contains 65 original PNGs (46 16×16, 19 24×24).
The Cloister's worn stone, boundary foundations, quiet garden beds, mosaics and
plinths are separately authored deterministic visual-only draw commands, not
new collision. Actual paid cast, hit and death marks have a restrained original
visual treatment; both new short synthesized SFX are non-musical one-shots.
