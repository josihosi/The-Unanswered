#!/usr/bin/env python3
"""Generate the original fidelity pixel artwork (no external image inputs).

The caller must supply an output directory. Existing files are protected
unless --overwrite is explicitly passed. Output paths mirror assets/.
Requires Pillow; tested against the committed art with Pillow 13.0.0.
"""

import argparse
from pathlib import Path
from hashlib import sha256
from PIL import Image, ImageDraw

# Original 24x24 authored pixel-scale world-object drawing primitives.
P={'ink':'#1a1428','shade':'#392944','steel':'#66566c','stone':'#a48b91','ivory':'#e6d3b6','shine':'#fff4d9','teal':'#307c8d','mint':'#59d5ce','ice':'#baffeb','bronze':'#b57b51','gold':'#e7b970','light':'#fff099','dull':'#48615f','green':'#87ad9a','pale':'#d0e7c2','rust':'#a74654','fire':'#ff7169','violet':'#7954a1','lavender':'#bc98ed','lunar':'#e3ceff','smoke':'#252237'}

def make(name):
 im=Image.new('RGBA',(24,24));d=ImageDraw.Draw(im)
 def color(v): return P.get(v,v) if v else None
 def poly(pts,c,o='ink'): d.polygon(pts,fill=color(c),outline=color(o))
 def rect(box,c,o=None):d.rectangle(box,fill=color(c),outline=color(o))
 def line(pts,c,w=1):d.line(pts,fill=color(c),width=w)
 def pt(x,y,c):d.point((x,y),fill=color(c))
 def ellipse(box,c,o='ink',w=1):d.ellipse(box,fill=color(c),outline=color(o),width=w)
 def ground(pts=((2,19),(5,17),(19,17),(22,19),(20,21),(5,21))): poly(pts,'smoke',None)
 def sparkle(x,y,c='shine'):
  line([(x-2,y),(x+2,y)],c);line([(x,y-2),(x,y+2)],c)
 def plinth(top='steel',face='shade',trim='stone'):
  poly([(5,17),(9,14),(16,14),(19,17),(19,20),(16,22),(8,22),(5,20)],face)
  poly([(5,17),(9,15),(16,15),(19,17),(16,19),(8,19)],top)
  line([(6,17),(9,16),(15,16)],trim);line([(8,20),(8,21)],trim);line([(16,20),(16,21)],'ink')
 if name=='world_altar':
  ground();plinth('bronze','shade','gold')
  poly([(9,7),(15,7),(15,17),(17,18),(14,20),(10,20),(7,18),(9,17)],'bronze')
  rect((10,8,11,17),'gold');rect((13,8,14,17),'shade');pt(10,12,'shine')
  poly([(4,7),(6,3),(10,3),(12,4),(14,3),(18,3),(20,7),(18,10),(6,10)],'gold')
  poly([(5,7),(9,4),(12,5),(12,8),(9,7)],'ivory')
  poly([(12,5),(15,4),(19,7),(15,8),(12,8)],'ivory')
  line([(7,6),(9,5),(11,6)],'shade');line([(14,6),(16,5),(17,6)],'shade')
  line([(6,9),(11,9),(12,8),(13,9),(18,9)],'shine');pt(12,10,'light')
  sparkle(3,3,'light');pt(20,2,'gold')
 elif name.startswith('world_moonwell'):
  live=name=='world_moonwell'
  ground(((1,18),(5,15),(18,15),(22,18),(21,21),(4,21)))
  poly([(2,10),(6,5),(17,5),(21,10),(21,16),(17,20),(6,20),(2,16)],'stone')
  poly([(2,10),(6,6),(17,6),(21,10),(17,15),(6,15)],'ivory')
  poly([(5,10),(8,7),(15,7),(18,10),(15,13),(8,13)],'teal' if live else 'shade')
  line([(2,11),(2,16),(6,19),(8,19)],'steel');line([(6,16),(6,19)],'ink');line([(11,15),(11,19)],'ink');line([(17,15),(17,19)],'ink')
  line([(3,10),(7,6),(16,6)],'shine');line([(7,14),(16,14),(20,11)],'stone')
  if live:
   poly([(10,8),(13,7),(12,9),(14,10),(12,12),(9,11),(8,10)],'ice',None)
   line([(6,11),(7,11),(8,12)],'mint');line([(14,12),(16,11)],'mint');pt(15,9,'shine');sparkle(12,3,'ice')
  else:
   line([(8,9),(10,8),(14,8),(16,9)],'steel');line([(8,11),(11,12),(14,12),(16,11)],'dull');pt(12,10,'stone')
 elif name.startswith('world_furnace'):
  live=name=='world_furnace'
  ground();plinth('bronze','shade','gold')
  poly([(5,18),(5,8),(7,5),(7,3),(10,3),(10,5),(14,5),(14,3),(17,3),(17,5),(19,8),(19,18)],'bronze')
  rect((6,7,17,17),'shade','ink');rect((7,7,8,17),'gold');line([(16,8),(16,17)],'steel')
  poly([(8,10),(9,8),(15,8),(16,10),(16,16),(8,16)],'ink')
  rect((9,11,15,16),'rust' if live else 'steel')
  if live:
   poly([(10,16),(10,13),(11,10),(12,13),(13,11),(15,14),(15,16)],'fire',None)
   poly([(11,16),(11,14),(12,13),(13,15),(14,14),(14,16)],'light',None)
   line([(10,12),(10,16)],'gold');line([(14,12),(14,16)],'bronze');pt(12,15,'shine')
   pt(11,2,'light');pt(12,1,'fire');pt(13,3,'gold')
  else:
   rect((9,10,15,16),'steel','ink');line([(10,11),(14,11)],'stone');line([(10,15),(14,15)],'shade');line([(11,12),(11,15)],'shade');line([(13,12),(13,15)],'shade')
  line([(5,18),(19,18)],'gold');line([(6,6),(18,6)],'bronze');pt(7,8,'shine')
 elif name.startswith('world_beacon'):
  live=name=='world_beacon'
  ground();plinth('steel','shade','stone')
  poly([(10,12),(14,12),(14,16),(16,18),(8,18),(10,16)],'stone')
  line([(10,14),(10,16),(9,17)],'shine');line([(13,14),(13,17)],'steel')
  poly([(11,0),(13,0),(13,3),(17,5),(20,4),(21,6),(18,8),(18,11),(21,13),(20,15),(17,13),(13,16),(13,18),(11,18),(11,16),(7,13),(4,15),(3,13),(6,11),(6,8),(3,6),(4,4),(7,5),(11,3)],'stone')
  poly([(7,7),(10,4),(14,4),(17,7),(17,11),(14,14),(10,14),(7,11)],'steel')
  poly([(8,7),(11,5),(14,5),(16,8),(16,11),(13,13),(10,13),(8,10)],'violet' if live else 'shade')
  line([(7,7),(10,4),(14,4)],'shine');line([(8,10),(10,13)],'lavender' if live else 'steel')
  if live:
   poly([(12,5),(13,8),(16,9),(13,10),(12,13),(11,10),(8,9),(11,8)],'lunar',None);pt(12,9,'shine')
   pt(5,2,'ice');pt(20,2,'lunar');pt(18,17,'lavender')
  else:
   line([(10,7),(12,6),(14,7)],'steel');line([(9,9),(15,9)],'stone');pt(12,9,'lavender')
 elif name.startswith('world_valve'):
  cool=name=='world_valve_quenched'
  ground();poly([(8,4),(16,4),(16,7),(15,7),(15,18),(18,18),(18,21),(6,21),(6,18),(9,18),(9,7),(8,7)],'bronze')
  line([(9,5),(15,5)],'gold');line([(10,8),(10,18),(7,19),(13,19)],'gold');line([(14,8),(14,17)],'shade')
  ellipse((3,1,20,17),'shade','ink');ellipse((4,2,19,16),'bronze','gold');ellipse((6,4,17,14),'ink','shade')
  if cool:
   line([(6,6),(16,12)],'gold',2);line([(16,6),(6,12)],'gold',2)
  else:
   line([(12,4),(12,14)],'gold',2);line([(6,9),(17,9)],'gold',2)
  ellipse((9,7,14,12),'teal' if cool else 'rust','ink');pt(11,9,'ice' if cool else 'fire');pt(12,10,'mint' if cool else 'gold')
  rect((3,7,4,10),'gold','ink');rect((19,7,20,10),'gold','ink');pt(9,3,'shine');pt(6,5,'shine')
  rect((11,18,13,19),'mint' if cool else 'rust','ink')
 elif name=='world_relic':
  ground();plinth('steel','shade','stone')
  poly([(7,15),(9,13),(15,13),(17,15),(16,17),(8,17)],'violet')
  poly([(12,2),(19,8),(12,15),(5,8)],'gold')
  poly([(12,3),(17,8),(12,13),(7,8)],'violet')
  poly([(12,4),(16,8),(8,8)],'lavender',None);line([(12,4),(12,8)],'lunar');pt(11,7,'shine')
  line([(9,11),(12,14),(16,10)],'bronze');sparkle(4,3,'lunar');pt(20,5,'light');pt(19,13,'lavender')
 elif name=='world_inlay':
  # Flat, quiet bevel, visually different from floating revealed relic.
  poly([(12,5),(19,8),(21,12),(18,16),(12,19),(6,16),(3,12),(5,8)],'shade','ink')
  line([(5,9),(12,6),(18,9)],'steel');line([(20,12),(17,16),(12,18),(6,15)],'smoke')
  poly([(12,8),(17,12),(12,16),(7,12)],'steel','ink')
  poly([(12,9),(16,12),(12,14),(8,12)],'shade',None);line([(11,11),(12,10),(13,11)],'violet');pt(12,13,'stone')
 else: raise ValueError(name)
 return im

names=['world_altar','world_moonwell','world_moonwell_dormant','world_furnace','world_furnace_dormant','world_beacon','world_beacon_dormant','world_valve','world_valve_quenched','world_relic','world_inlay']


def build_images():
    built = {f"sprites/{name}.png": make(name) for name in names}
    if len(built) != 11:
        raise RuntimeError("Unexpected world-object asset count")
    return built


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, required=True,
                        help="Explicit destination root for sprites/ and icons/")
    parser.add_argument("--verify-against", type=Path,
                        help="Compare decoded RGBA pixels against this existing assets directory")
    parser.add_argument("--overwrite", action="store_true",
                        help="Deliberately replace existing destination images")
    args = parser.parse_args()
    root = args.output_dir.resolve()
    ref = args.verify_against.resolve() if args.verify_against else None
    if ref == root:
        parser.error("--output-dir and --verify-against must be different directories")
    built = build_images()
    if not args.overwrite:
        existing = [str(root / name) for name in built if (root / name).exists()]
        if existing:
            parser.error("output already exists (use a fresh directory or --overwrite): " + ", ".join(existing))
    manifest = []
    for name, image in sorted(built.items()):
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        image.save(path, optimize=True)
        with Image.open(path) as decoded:
            if decoded.mode != "RGBA" or decoded.size != image.size or decoded.tobytes() != image.tobytes():
                raise RuntimeError(f"PNG round-trip mismatch: {name}")
            if set(decoded.getchannel("A").tobytes()) != {0, 255}:
                raise RuntimeError(f"PNG transparency mismatch: {name}")
            pixels = decoded.tobytes()
        if ref:
            with Image.open(ref / name) as original:
                if original.mode != "RGBA" or original.size != image.size or original.tobytes() != pixels:
                    raise RuntimeError(f"Reference pixel mismatch: {name}")
        manifest.append(f"{name} {sha256(pixels).hexdigest()}")
    digest = sha256("\n".join(manifest).encode()).hexdigest()
    action = "generated and pixel-verified" if ref else "generated and PNG-round-trip verified"
    print(f"{len(built)} images {action}. Decoded RGBA manifest SHA-256: {digest}")


if __name__ == "__main__":
    main()
