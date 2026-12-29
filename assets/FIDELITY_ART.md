# Fidelity branch pixel art

The fidelity update replaces the visible 16×16 entity textures from the inherited Kenney Tiny Dungeon tile selection with original artwork designed specifically for **The Unanswered**. The player, four enemy classes and four boss textures share one hand-authored occult fantasy palette. Each role avatar uses the same canvas, nearest-neighbor filter and render-scale assumptions as the original entity textures; the pilgrimage silhouette is the default. Enemy eye/core clusters, limb profiles and armor distinguish the classes independently of color. The final boss uses an eclipse and crown silhouette instead of another horned knight.

The following assets were generated from newly authored pixel matrices and crisp Pillow vector primitives (no tracing, sampling, image downloads, asset redistribution or scaling of third-party artwork):

- `sprites/player.png`: base pilgrim.
- `sprites/player_{pilgrim,warden,emberbound,seer,penitent,nomad,thorn,fateweaver}.png`: separate role avatars.
- `sprites/enemy_{fast,light,tank,elite}.png` and `sprites/boss_{dash,shoot,summon,final}.png`: hostile entities.
- `icons/acc_*.png`, `icons/upg_*.png`, and `icons/coin.png`: 20 original, cohesive accessory, upgrade and material glyphs.

These are 37 original 16×16 RGBA transparent PNGs, generated for this project with AI-assisted hand-authored pixel designs and the existing procedural art workflow; intended for distribution under the project's existing CC0 asset terms. The old weapon glyphs, projectile sprites, floor texture, font and deity art are not changed here. The runtime-generated prayer sprite renderer is entirely untouched.

The entity and UI contact sheets were reviewed at high integer zoom and realistic in-game-scale previews to check edge contrast, distinct silhouettes and readability against dark neutral and tinted arena backgrounds. Boss-specific extreme color modulation should be disabled on the fidelity route to preserve intentionally authored color contrasts; the original benchmark route may retain old modulation for visual parity. No mechanical collision shape or runtime damage calculation was changed by these assets.
