#!/usr/bin/env python3
"""Original realm-specific enemy sprite art for The Unanswered; CC0 asset terms.

Requires Pillow; no inputs, network or downloads. Output directory mirrors assets/.
The authored 16x16 designs use the fidelity palette and hard alpha, 1px primitives.
"""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
from PIL import Image, ImageDraw

C={'o':'#1a1428','s':'#392944','m':'#66566c','n':'#a48b91','w':'#e6d3b6','h':'#fff4d9','c':'#307c8d','t':'#59d5ce','b':'#baffeb','g':'#b57b51','a':'#e7b970','y':'#fff099','r':'#a74654','e':'#ff7169','v':'#7954a1','p':'#bc98ed','z':'#e3ceff','k':'#48615f','u':'#87ad9a','l':'#d0e7c2'}
NAMES=('moon_wisp','veil_acolyte','kiln_ram','cinder_vent','astral_watcher','beacon_moth')

def render(name):
    im=Image.new('RGBA',(16,16)); d=ImageDraw.Draw(im)
    def poly(pts,c,out='o'):
        d.polygon(pts,fill=C[c],outline=C[out] if out else None)
    def rect(b,c,out=None):
        d.rectangle(b,fill=C[c],outline=C[out] if out else None)
    def line(pts,c,width=1): d.line(pts,fill=C[c],width=width)
    def dot(pt,c): d.point(pt,fill=C[c])
    if name=='moon_wisp':
        # Crescent spirit with a distinct side-peeling, forked vapor tail.
        poly([(6,1),(8,0),(7,3),(7,5),(10,7),(13,6),(15,4),(14,9),(11,12),(7,12),(4,10),(2,8),(2,5)],'c')
        poly([(6,2),(5,5),(6,8),(9,9),(12,8),(13,7),(11,10),(7,11),(4,8),(3,5)],'t',None)
        line([(5,4),(5,6),(7,8),(9,8)],'b');dot((7,7),'h')
        # asymmetric detached stream and hollow crescent, not a humanoid.
        poly([(4,8),(7,10),(7,12),(5,14),(1,15),(3,12),(2,10),(0,9),(3,9)],'c')
        line([(3,10),(5,11),(5,12),(3,13)],'t');dot((5,11),'b')
        dot((13,2),'t');dot((14,1),'b');dot((1,5),'u')
    elif name=='veil_acolyte':
        # A long ceremonial pointed hood, split mask and visible pulse charm.
        poly([(7,0),(10,3),(11,6),(11,8),(13,12),(14,14),(10,14),(8,13),(6,15),(1,14),(3,11),(4,8),(3,6),(4,3)],'v')
        poly([(7,2),(9,4),(10,7),(8,8),(5,7),(4,5)],'p',None)
        poly([(6,4),(9,4),(9,7),(8,9),(6,7)],'w')
        line([(7,5),(8,5)],'o');dot((7,6),'e');dot((8,7),'o');dot((6,5),'h')
        poly([(5,9),(7,8),(9,9),(11,13),(9,12),(7,14),(4,13)],'s',None)
        line([(4,10),(3,13)],'p');line([(6,11),(6,13)],'m');line([(10,11),(11,13)],'p')
        poly([(13,2),(15,4),(13,6),(11,4)],'v')
        dot((13,3),'z');dot((13,4),'t');line([(13,6),(13,13)],'o');line([(13,7),(13,11)],'a');dot((11,9),'w')
    elif name=='kiln_ram':
        # Heavy angular quadrant body; profile ram horn projects clearly right.
        poly([(2,4),(5,2),(10,2),(12,4),(13,6),(15,7),(15,9),(12,10),(11,13),(9,13),(9,10),(6,10),(5,14),(2,14),(2,10),(0,8)],'g')
        poly([(3,4),(8,3),(10,5),(9,8),(3,9),(1,7)],'a',None)
        line([(3,4),(5,3),(7,3)],'y');line([(3,8),(7,8)],'r')
        poly([(10,4),(12,5),(13,7),(12,9),(10,9),(9,7)],'s')
        line([(11,6),(12,6)],'e')
        # bright horn curling out and forward, independent of body
        poly([(9,3),(11,1),(13,2),(14,4),(13,6),(11,6),(11,4),(12,4),(12,3),(10,4)],'w')
        line([(11,2),(12,2),(13,3)],'h');dot((14,8),'a')
        line([(3,11),(3,13)],'a');line([(10,11),(10,12)],'a')
        rect((2,14,5,14),'o');rect((9,13,12,13),'o')
        dot((2,6),'w')
    elif name=='cinder_vent':
        # Soot-and-brass walking furnace: broad barrel, chimney, central grate.
        poly([(5,0),(10,0),(10,2),(9,3),(9,4),(12,5),(14,8),(14,11),(12,12),(12,14),(9,14),(9,12),(6,12),(6,14),(3,14),(3,12),(1,11),(1,7),(4,5),(5,4),(5,2)],'g')
        rect((5,1,9,2),'m','o');line([(6,1),(8,1)],'w')
        line([(6,3),(6,5)],'a');line([(8,3),(8,4)],'s')
        poly([(3,6),(11,6),(12,8),(12,11),(3,11),(2,9)],'s')
        rect((4,7,10,10),'r','o')
        poly([(5,10),(5,8),(6,9),(7,7),(8,9),(9,8),(9,10)],'e',None)
        dot((7,9),'y');dot((8,10),'a');line([(4,11),(11,11)],'a')
        dot((3,7),'w');dot((11,7),'w');line([(4,13),(5,13)],'a');line([(10,13),(11,13)],'a')
        dot((11,1),'e');dot((13,0),'a') 
    elif name=='astral_watcher':
        # Floating geometric frame around horizontal eye aperture, not a robe.
        poly([(7,0),(9,2),(9,3),(12,4),(15,7),(12,10),(9,11),(9,13),(7,15),(5,13),(5,11),(2,10),(0,7),(2,4),(5,3),(5,2)],'v')
        poly([(7,2),(8,4),(11,5),(13,7),(11,9),(8,10),(7,13),(6,10),(3,9),(1,7),(3,5),(6,4)],'s')
        poly([(2,7),(5,5),(9,5),(13,7),(9,9),(5,9)],'w')
        poly([(7,5),(9,7),(7,9),(5,7)],'c',None)
        dot((7,6),'b');dot((7,7),'o');dot((7,8),'t');dot((9,6),'h')
        line([(4,4),(6,3)],'p');line([(8,11),(10,10)],'p');dot((7,1),'z');dot((7,14),'z')
        dot((1,3),'p');dot((13,3),'p');dot((1,11),'p');dot((13,11),'p')
    elif name=='beacon_moth':
        # Symmetrically swept wings and antennae, luminous seeker thorax.
        poly([(1,2),(4,3),(7,6),(8,6),(11,3),(14,2),(15,5),(14,8),(12,9),(13,12),(11,14),(8,12),(7,12),(4,14),(2,12),(3,9),(1,8),(0,5)],'v')
        poly([(1,3),(4,4),(6,7),(4,8),(2,7)],'p',None)
        poly([(14,3),(11,4),(9,7),(11,8),(13,7)],'p',None)
        poly([(4,9),(6,9),(6,11),(4,12),(3,11)],'m',None)
        poly([(11,9),(9,9),(9,11),(11,12),(12,11)],'m',None)
        line([(2,4),(4,6)],'z');line([(13,4),(11,6)],'z')
        poly([(7,4),(8,4),(9,7),(9,11),(8,13),(7,13),(6,11),(6,7)],'g')
        line([(7,6),(7,10)],'a');dot((8,7),'y');dot((8,8),'h')
        line([(7,4),(6,2),(5,1)],'o');line([(8,4),(9,2),(10,1)],'o')
        dot((5,1),'z');dot((10,1),'z');dot((5,8),'t');dot((10,8),'t')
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
    files=[f'sprites/enemy_{name}.png' for name in NAMES]
    if not args.overwrite:
        existing=[str(out/f) for f in files if (out/f).exists()]
        if existing: parser.error('existing files: '+', '.join(existing))
    made=[]
    for name,f in zip(NAMES,files):
        im=render(name)
        assert im.size==(16,16) and im.mode=='RGBA'
        assert set(im.getchannel('A').getextrema())=={0,255}
        if ref:
            with Image.open(ref/f) as old:
                assert old.mode=='RGBA' and old.size==im.size and old.tobytes()==im.tobytes(),f
        p=out/f
        p.parent.mkdir(parents=True,exist_ok=True)
        im.save(p)
        with Image.open(p) as check:
            assert check.mode=='RGBA' and check.tobytes()==im.tobytes()
        made.append((f,sha256(im.tobytes()).hexdigest()))
    assert len(set(d for _,d in made))==6
    digest=sha256(''.join(f'{f} {d}\n' for f,d in sorted(made)).encode()).hexdigest()
    print(f'{len(made)} exact RGBA sprites; manifest SHA-256 {digest}')

if __name__=='__main__': main()
