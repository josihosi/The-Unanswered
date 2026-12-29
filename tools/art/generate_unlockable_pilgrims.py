#!/usr/bin/env python3
"""Original unlockable pilgrim pixel artwork for The Unanswered; CC0 asset terms.

Authored from 16x16 native-resolution shapes with transparent, hard-alpha edges.
Requires Pillow; no external inputs. Output directory mirrors assets/.
"""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
from PIL import Image, ImageDraw

C={'o':'#1a1428','s':'#392944','m':'#66566c','n':'#a48b91','w':'#e6d3b6','h':'#fff4d9','c':'#307c8d','t':'#59d5ce','b':'#baffeb','g':'#b57b51','a':'#e7b970','y':'#fff099','r':'#a74654','e':'#ff7169','v':'#7954a1','p':'#bc98ed','z':'#e3ceff','k':'#48615f','u':'#87ad9a','l':'#d0e7c2'}
NAMES=('moonward','ash_courier','starbound')

def render(name):
    im=Image.new('RGBA',(16,16)); d=ImageDraw.Draw(im)
    def poly(pts,c,out='o'):
        d.polygon(pts,fill=C[c],outline=C[out] if out else None)
    def rect(b,c,out=None):
        d.rectangle(b,fill=C[c],outline=C[out] if out else None)
    def line(pts,c,width=1): d.line(pts,fill=C[c],width=width)
    def dot(pt,c): d.point(pt,fill=C[c])
    if name=='moonward':
        # Wide silver-capped mystic; asymmetric crescent-shaped cloak clasp.
        poly([(6,2),(9,2),(11,4),(11,6),(13,8),(14,12),(13,14),(10,15),(9,14),(6,14),(5,15),(2,14),(1,12),(2,8),(4,6),(4,4)],'k')
        poly([(6,3),(9,3),(10,5),(10,6),(8,8),(6,7),(5,5)],'w')
        line([(6,4),(9,4)],'h');rect((6,5,9,6),'s');line([(7,5),(8,5)],'b');dot((8,6),'c')
        poly([(4,7),(6,8),(8,9),(10,8),(11,7),(13,10),(13,12),(11,13),(9,12),(7,13),(4,12),(3,10)],'u',None)
        line([(4,8),(3,10),(4,11)],'l');line([(11,8),(12,10)],'l')
        poly([(7,8),(9,9),(8,12),(6,11)],'s',None);dot((7,9),'t')
        # Clear crescent pendant, broad protective cloak, silver boots.
        poly([(10,8),(12,9),(12,11),(10,12),(9,11),(9,9)],'w')
        line([(10,9),(10,10),(11,11)],'b')
        line([(3,13),(5,13)],'w');line([(10,13),(12,13)],'w')
        # Halo crescent above head, deliberately integrated with silver cap.
        line([(5,0),(4,1),(4,2),(5,3),(7,3)],'h');dot((5,1),'w')
    elif name=='ash_courier':
        # Slender traveler leaning into motion, copper face wrap and trailing scarf.
        poly([(6,1),(9,1),(11,3),(11,6),(10,7),(11,9),(11,11),(13,13),(12,15),(10,13),(9,12),(7,14),(5,15),(4,14),(5,11),(4,9),(5,7),(4,5),(4,3)],'g')
        poly([(6,2),(9,2),(10,4),(9,5),(6,5),(5,4)],'a',None)
        line([(6,2),(8,2)],'y')
        rect((6,4,10,5),'s');dot((7,4),'w');dot((9,4),'t');line([(6,6),(10,6)],'w')
        poly([(5,7),(10,7),(10,9),(8,11),(5,10)],'m',None)
        line([(6,7),(9,8),(8,10)],'a')
        # Buckled satchel and windswept scarf give a distinct courier silhouette.
        poly([(4,7),(6,7),(7,8),(6,10),(3,9)],'a')
        dot((5,8),'h')
        poly([(10,6),(12,5),(15,5),(13,7),(14,8),(10,8)],'r')
        line([(11,6),(13,6)],'e')
        line([(6,11),(5,13)],'w');line([(10,11),(11,13)],'a')
        dot((5,14),'w');dot((12,14),'w')
    elif name=='starbound':
        # Astral scholar's broad cap and luminous constellated mantle.
        poly([(6,1),(9,0),(10,2),(10,3),(13,4),(13,5),(11,6),(11,7),(13,9),(14,13),(11,15),(9,14),(6,14),(4,15),(1,13),(2,10),(4,7),(4,6),(2,5),(2,4),(5,3)],'v')
        poly([(7,2),(9,1),(9,3),(11,4),(4,4),(6,3)],'p',None)
        line([(3,5),(12,5)],'m')
        rect((6,6,9,7),'s');dot((7,6),'b');dot((8,6),'z')
        poly([(4,8),(6,8),(7,10),(9,10),(10,8),(12,9),(13,13),(11,14),(8,12),(7,13),(4,14),(2,13)],'s',None)
        line([(4,9),(3,12)],'p');line([(11,9),(12,12)],'p')
        poly([(7,8),(10,9),(8,11),(6,10)],'p',None)
        dot((8,9),'z');dot((7,10),'h')
        # Readable constellations across the star mantle, no same silhouette as Seer.
        dot((4,10),'z');line([(4,10),(5,12),(4,13)],'v');dot((5,12),'h')
        dot((10,11),'z');line([(10,11),(11,12),(11,13)],'v');dot((11,13),'h')
        dot((9,2),'h');dot((8,3),'z')
        line([(5,14),(6,14)],'m');line([(9,14),(10,14)],'m')
    else: raise ValueError(name)
    return im

def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('--output-dir',type=Path,required=True)
    parser.add_argument('--overwrite',action='store_true')
    parser.add_argument('--verify-against',type=Path,help='Optional directory containing the reference sprites/ folder')
    args=parser.parse_args()
    out=args.output_dir.resolve()
    ref=args.verify_against.resolve() if args.verify_against else None
    if ref==out: parser.error('reference and output directory must differ')
    files=[f'sprites/player_{name}.png' for name in NAMES]
    if not args.overwrite:
        existing=[str(out/f) for f in files if (out/f).exists()]
        if existing: parser.error('existing files: '+', '.join(existing))
    made=[]
    for name,f in zip(NAMES,files):
        im=render(name)
        assert im.size==(16,16) and im.mode=='RGBA'
        assert set(im.getchannel('A').get_flattened_data())=={0,255}
        if ref:
            with Image.open(ref/f) as old:
                assert old.mode=='RGBA' and old.size==im.size and old.tobytes()==im.tobytes(),f
        p=out/f
        p.parent.mkdir(parents=True,exist_ok=True)
        im.save(p)
        with Image.open(p) as check:
            assert check.mode=='RGBA' and check.tobytes()==im.tobytes()
        made.append((f,sha256(im.tobytes()).hexdigest()))
    assert len(set(d for _,d in made))==3
    digest=sha256(''.join(f'{f} {d}\n' for f,d in sorted(made)).encode()).hexdigest()
    print(f'{len(made)} exact RGBA sprites; manifest SHA-256 {digest}')

if __name__=='__main__': main()
