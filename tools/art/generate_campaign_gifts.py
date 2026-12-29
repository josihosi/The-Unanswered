#!/usr/bin/env python3
"""Original campaign gift artwork for The Unanswered; CC0 asset terms.
Native 24x24 transparent, hard-alpha pixel art. Pillow only; no external inputs.
"""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
from PIL import Image, ImageDraw

C={'o':'#1a1428','s':'#392944','m':'#66566c','n':'#a48b91','w':'#e6d3b6','h':'#fff4d9','c':'#307c8d','t':'#59d5ce','b':'#baffeb','g':'#b57b51','a':'#e7b970','y':'#fff099','r':'#a74654','e':'#ff7169','v':'#7954a1','p':'#bc98ed','z':'#e3ceff','k':'#48615f','u':'#87ad9a','l':'#d0e7c2'}
NAMES=('wind_sandals','iron_rosary','moth_silk','alms_seal','pilgrim_balm','mercy_lantern','eclipse_bell','amber_heart')

def render(name):
    im=Image.new('RGBA',(24,24));d=ImageDraw.Draw(im)
    def poly(pts,c,out='o'):d.polygon(pts,fill=C[c],outline=C[out] if out else None)
    def rect(b,c,out=None):d.rectangle(b,fill=C[c],outline=C[out] if out else None)
    def ellipse(b,c,out='o'):d.ellipse(b,fill=C[c],outline=C[out] if out else None)
    def line(pts,c,width=1):d.line(pts,fill=C[c],width=width)
    def dot(pt,c):d.point(pt,fill=C[c])
    if name=='wind_sandals':
        # Two leather footwear profiles with wind-feather motif.
        poly([(3,3),(7,3),(9,6),(10,9),(14,10),(15,12),(15,14),(3,14),(1,12),(3,8)],'g')
        poly([(4,4),(6,4),(7,8),(10,10),(13,11),(13,12),(3,12),(4,8)],'a',None)
        line([(3,13),(13,13)],'w');line([(6,5),(8,7),(5,9)],'w')
        poly([(9,10),(13,10),(15,13),(17,16),(20,17),(22,18),(22,21),(9,21),(7,19),(9,15)],'g')
        poly([(10,11),(12,11),(13,15),(16,17),(20,18),(20,19),(9,19),(10,15)],'a',None)
        line([(10,20),(21,20)],'w');line([(12,12),(15,15),(11,17)],'w')
        poly([(14,4),(20,1),(18,5),(21,4),(18,8),(15,9),(12,8)],'c')
        poly([(14,5),(18,3),(16,6),(18,6),(15,8),(13,7)],'t',None)
        line([(1,17),(5,17)],'t');line([(0,20),(5,20)],'u');dot((2,16),'b')
    elif name=='iron_rosary':
        # Solid iron loop with individual silver facets and lunar pendant.
        loop=[(11,2),(15,3),(18,5),(20,9),(20,13),(17,16),(13,17),(9,17),(5,15),(3,11),(4,7),(7,4)]
        line(loop+[loop[0]],'o',3);line(loop+[loop[0]],'m',1)
        for i,(x,y) in enumerate(loop):
            ellipse((x-2,y-2,x+2,y+2),'m')
            dot((x-1,y-1),'w');dot((x,y-1),'n');dot((x+1,y+1),'s')
        line([(11,17),(11,20)],'a',2)
        poly([(11,18),(14,20),(11,23),(8,20)],'g');dot((11,19),'y');dot((11,21),'w')
    elif name=='moth_silk':
        # Silky folded ribbon, swept edges and woven embroidered moth.
        poly([(2,3),(8,1),(14,4),(20,2),(22,6),(20,10),(22,15),(19,21),(13,22),(8,19),(3,21),(1,16),(3,11),(1,7)],'v')
        poly([(3,4),(8,3),(13,6),(19,4),(20,6),(18,10),(20,15),(18,19),(13,20),(8,17),(4,19),(3,16),(5,11),(3,7)],'p',None)
        line([(4,5),(8,4),(13,7),(18,5)],'z');line([(4,17),(8,15),(13,18),(18,16)],'m')
        poly([(7,7),(10,9),(11,11),(12,11),(13,9),(16,7),(18,9),(16,13),(14,13),(15,16),(12,15),(11,15),(8,16),(9,13),(7,13),(6,10)],'s')
        line([(7,9),(10,11)],'z');line([(16,9),(13,11)],'z');line([(11,10),(11,14)],'y')
        dot((8,5),'h');dot((15,18),'h')
    elif name=='alms_seal':
        # Stamped brass medallion with wax ribbon and offering crystal intaglio.
        poly([(5,13),(10,15),(8,22),(5,19),(1,20),(3,14)],'r')
        poly([(14,13),(19,13),(22,19),(18,18),(15,22),(13,17)],'r')
        line([(4,16),(6,17)],'e');line([(17,15),(19,17)],'e')
        ellipse((2,1,21,19),'g')
        ellipse((4,3,19,17),'a')
        ellipse((6,5,17,15),'s')
        poly([(11,5),(16,10),(11,15),(7,10)],'g')
        poly([(11,7),(14,10),(11,13),(9,10)],'y',None)
        line([(6,5),(9,4),(12,4)],'h');dot((16,12),'w')
        line([(8,16),(15,16)],'g')
    elif name=='pilgrim_balm':
        # Broad squat mint apothecary jar, tied parchment label and cork.
        poly([(7,1),(16,1),(17,4),(16,6),(18,8),(21,12),(21,18),(18,21),(5,21),(2,18),(2,12),(5,8),(7,6)],'c')
        rect((8,2,15,4),'g','o');line([(9,2),(14,2)],'a')
        rect((7,5,16,6),'w','o')
        poly([(5,10),(19,10),(19,17),(17,19),(6,19),(4,17)],'t',None)
        line([(5,10),(5,16),(7,18)],'b');dot((7,11),'h')
        poly([(8,9),(15,9),(17,12),(16,17),(7,17),(6,12)],'w')
        rect((10,11,12,15),'k');rect((8,13,14,14),'k');dot((10,11),'u')
        line([(7,7),(15,7)],'a')
    elif name=='mercy_lantern':
        # Open angular lantern, pale flame and a small crescent window.
        ellipse((8,1,15,7),'s');ellipse((10,3,13,6),'m',None)
        poly([(7,5),(16,5),(19,8),(20,17),(17,21),(6,21),(3,17),(4,8)],'g')
        poly([(6,9),(17,9),(18,16),(16,18),(8,18),(5,16)],'s')
        poly([(11,8),(13,11),(14,14),(12,17),(9,16),(8,13),(10,12)],'a',None)
        poly([(11,11),(12,13),(12,15),(10,15),(10,13)],'y',None);dot((11,14),'h')
        line([(6,9),(7,18)],'a');line([(17,9),(16,18)],'a')
        line([(5,8),(18,8)],'w');line([(6,19),(17,19)],'w')
        dot((11,6),'z');dot((16,11),'w')
        dot((1,12),'u');dot((21,11),'u')
    elif name=='eclipse_bell':
        # Bell with dark umbral dome and bright silver-gold flared rim.
        poly([(9,2),(14,2),(15,5),(17,8),(17,13),(20,17),(21,19),(2,19),(3,17),(6,13),(6,8),(8,5)],'g')
        poly([(9,5),(14,5),(16,8),(16,13),(18,16),(5,16),(7,13),(7,8)],'v',None)
        line([(8,8),(8,13),(6,16)],'p');line([(15,8),(15,12)],'m')
        ellipse((8,7,15,14),'a')
        ellipse((10,6,16,13),'s',None);dot((9,9),'y');dot((10,13),'w')
        line([(3,17),(20,17)],'a');line([(4,18),(19,18)],'w')
        poly([(9,19),(14,19),(13,22),(10,22)],'g');dot((11,20),'y')
        dot((21,6),'p');dot((2,8),'w')
    elif name=='amber_heart':
        # Faceted amber gemstone, unmistakable heart silhouette.
        poly([(3,3),(8,2),(11,6),(15,2),(20,3),(22,7),(21,12),(16,18),(11,22),(6,18),(1,12),(1,7)],'g')
        poly([(3,6),(8,4),(11,8),(15,4),(19,5),(20,8),(19,12),(15,17),(11,20),(6,16),(3,11)],'a',None)
        poly([(3,6),(8,4),(11,8),(6,11),(3,10)],'y',None)
        poly([(15,4),(19,5),(20,8),(16,11),(11,8)],'w',None)
        poly([(6,11),(11,8),(16,11),(14,16),(11,20),(9,15)],'g',None)
        line([(11,9),(11,18)],'a');line([(5,7),(7,5)],'h');dot((16,5),'h')
        line([(3,13),(7,17)],'r');dot((17,12),'y')
    else: raise ValueError(name)
    return im

def main():
    parser=ArgumentParser(description=__doc__)
    parser.add_argument('--output-dir',type=Path,required=True)
    parser.add_argument('--overwrite',action='store_true')
    parser.add_argument('--verify-against',type=Path)
    args=parser.parse_args();out=args.output_dir.resolve()
    ref=args.verify_against.resolve() if args.verify_against else None
    if ref==out:parser.error('reference and output directory must differ')
    files=[f'icons/gift_{name}.png' for name in NAMES]
    if not args.overwrite:
        existing=[str(out/f) for f in files if (out/f).exists()]
        if existing:parser.error('existing files: '+', '.join(existing))
    made=[]
    for name,f in zip(NAMES,files):
        im=render(name)
        assert im.mode=='RGBA' and im.size==(24,24) and set(im.getchannel('A').get_flattened_data())=={0,255}
        if ref:
            with Image.open(ref/f) as old:assert old.mode=='RGBA' and old.size==im.size and old.tobytes()==im.tobytes(),f
        p=out/f;p.parent.mkdir(parents=True,exist_ok=True);im.save(p)
        with Image.open(p) as check:assert check.tobytes()==im.tobytes()
        made.append((f,sha256(im.tobytes()).hexdigest()))
    assert len(set(d for _,d in made))==len(NAMES)
    print(f'{len(made)} exact RGBA sprites; manifest SHA-256 '+sha256(''.join(f'{f} {d}\n' for f,d in sorted(made)).encode()).hexdigest())
if __name__=='__main__':main()
