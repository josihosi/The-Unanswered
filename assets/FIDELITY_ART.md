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
