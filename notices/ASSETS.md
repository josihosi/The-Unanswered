# Asset provenance

| Material | Source and author | Changes and distribution |
| --- | --- | --- |
| Original player, enemy and boss PNGs (historical scaffold) | Kenney, [Tiny Dungeon](https://kenney.nl/assets/tiny-dungeon), via Brotato Mini | CC0 1.0; campaign branch replaces these with original artwork |
| Campaign entity sprites and relic/upgrade icons | Original authored pixel art for The Unanswered; see [FIDELITY_ART.md](../assets/FIDELITY_ART.md) | 46 original 16 × 16 and 19 original 24 × 24 RGBA PNGs |
| Kenney fonts | Kenney, [Kenney Fonts](https://kenney.nl/assets/kenney-fonts), via Brotato Mini | Imported without changes. CC0 1.0 |
| Weapon and shop icons, bullets and floor texture | BLXCKBXXST, Brotato Mini, generated with Pillow | Original files retained. CC0 per upstream credits |
| Application icon | Original campaign eclipse sigil (historical scaffold icon: Brotato Mini, CC0) | New authored SVG for The Unanswered feature branch |
| Sounds | Brotato Mini AudioBus and original deterministic campaign foley/sound effects ([asset notes](../assets/sfx/fidelity/README.md)) | Historical runtime tones retained; 34 original CC0 audio assets generated from filtered noise and inharmonic transients, no music, recordings or third-party samples |
| Deity portrait (assets/ui/deity.png) | Original AI-generated artwork created for The Unanswered and supplied for this game | Original 1086 × 1448 PNG. The engine scales and gently frames it for the prayer screen |
| Spell frames, poses, character icons, arena markings, pickups and interface ornaments | The Unanswered contributors at the revision recorded in BUILD.txt | Original MIT renderer and authored shapes. Generated in memory from palettes, geometry and motion parameters |

The import is [Brotato Mini](https://github.com/BLXCKBXXST/brotato-mini)
at `ab52774144f321c5e68336f6a8bf4dbc2d56a734` via The Unanswered
at `ba5df2d2e721514087f50ad84863f8242de72862`. The shipped
`assets/CREDITS.md` retains the original credits in Russian.
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/legalcode) permits
reuse, modification and redistribution without attribution. The original MIT
notice for code is in `LICENSE`.

The rendering code never downloads art. A familiar uses bounded in-game
primitive drawings. Player and
provider contributions remain subject to their own rights and applicable terms.
No rights in those inputs or blanket license for their outputs are asserted.
The release contains no player prayers or captured model responses.
