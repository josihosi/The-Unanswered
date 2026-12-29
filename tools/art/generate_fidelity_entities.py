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

# Original 16x16 authored pixel matrices and icon drawing primitives.
C={'.':(0,0,0,0),'o':'#1a1428','s':'#392944','m':'#66566c','n':'#a48b91','w':'#e6d3b6','h':'#fff4d9','c':'#307c8d','t':'#59d5ce','b':'#baffeb','g':'#b57b51','a':'#e7b970','y':'#fff099','r':'#a74654','e':'#ff7169','v':'#7954a1','p':'#bc98ed','z':'#e3ceff','k':'#48615f','u':'#87ad9a','l':'#d0e7c2'}
def tile(rows):
    assert len(rows)==16, len(rows)
    im=Image.new('RGBA',(16,16)); px=im.load()
    for y,row in enumerate(rows):
        assert len(row)<=16,(y,row,len(row))
        x0=(16-len(row))//2
        for x,c in enumerate(row):
            px[x+x0,y]=Image.new('RGBA',(1,1),C[c]).getpixel((0,0))
    return im
sprites={
'player':['oo','ohho','ohwwwo','owwhhwwo','owwosowwo','owwsbsswo','onwsbssnwo','oowwttwwoo','owwnbnnwwo','owwgtygnwwo','onwwoawwon','onswsoowsnwo','osowwwoooso','oowwwwoo','oonnoo','oo..oo'],
'enemy_fast':['oo','occto','ocbttcwo','occttttco','otcosocto','ocseescto','ooccttcoo','oocctbttccoo','obocctccobo','ocooctcctocoo','oscttcttcsoo','occttttcoocoo','occttococo..o','occoo...oco','oc...oo','oo....oo'],
'enemy_light':['....','..o.....o..','..oc...co..','occtttco','octtbbtco','obtoooctbo','occtoeotccoo','obooetooobo','ocbcttccboo','ocoootocooco','..oc..co..','..oc..co..','....oo....','....o....','.','.'],
'enemy_tank':['ooo....ooo','ogaoooogaao','oggawwnwaago','ogawwnwnwaago','oogowowowogoo','osgsseeesgso','oogagaaagagoo','oaagoaaoagao','ogaooaaooago','ogogaaaagogoo','ogooaagaooogoo','oosgagagsoo','oogggooggoo','oggooooggo','ogoo..oogo','ooo....ooo'],
'enemy_elite':['oo..oo..oo','opoozpoozo','opzvzvvpzo','ovpzzzzpvo','ovzosssozvo','ozvossesozo','ovpseeepvo','ovvppppvvo','opozzvzzopo','ovpvvzvvpo','ovovpvpoovo','ovvvpvpvvvo','opvppvppvpo','ovvoooovvo','opvo..ovpo','oo....oo'],
'boss_dash':['oo..........oo','owa........awo','owga......agwo','owgaoo..ooagwo','ooggawhwwaggoo','ogwwoonoswwgwo','ogwaoeeeoawgwo','oggawwnwagaggo','oaogawhwwagoga','ogawaaoaawaggo','owaaoaaaoaawo','oggoagagooaggo','ogogawwagogoogo','ooggooooggoo','oggao..oaggo','ooo......ooo'],
'boss_shoot':['....o..o....','..ozoozoo..','o..ovzzvo..o','opovzwwzvopo','ovpzwwwwzpvo','ovzwoooowzvo','opzwoeewozpo','ovwwowwowwvo','opzwoeowozpo','ovzwwwwwwzvo','opvzzwwzzvpo','o..ovzzvo..o','..oozvvzoo..','...ovzzvo...','...oz..zo...','...oo..oo...'],
'boss_summon':['o..........o','oa........ao','oga..oo..ago','ogaaawwaaaago','ogwawwwawawgo','ogwowssowawgo','oawosseesowao','ogawvnnvawago','ogoavwwvaoago','ooavzvvzvaooo','avpvzvvzvpva','ovpvvppvvpo','ovvpvppvpvvo','ovvvoooovvvo','ovo......ovo','oo........oo'],
'boss_final':['o.....oo.....o','oh....hh....ho','oaw..awwa..wao','oawaawwwwaawao','owhwoooowhwo','owooavvcooawo','oaoavzvzaooao','oaoovhevoooao','oaoavzvzaooao','owooavvcooawo','owazoooovzwo','oawahhhhawao','owahw..whawo','oawo....owao','oawo....owao','ooo......ooo'],
}
avatars={
'player_pilgrim':sprites['player'],
'player_warden':['oooo','omwwmwo','owhwwwo','owwsswwo','omwoboowwo','owwoboowwo','ookwmwkwoo','oowwkkwwoo','owwkcwkcwwo','omwotttowwmo','omwoctcouwmo','owwocbcoowwo','ooomkwkmooo','omwwomwwo','owwo..owwo','ooo..ooo'],
'player_emberbound':['o....o','oe..eo','oeaeaeao','oaeeeeao','oawhwaao','oawsoswao','oswoeeowo','oaowwawwao','owarwaawrao','oaawwarwaao','oaarwawrwaao','oraarraarao','oararaararao','oraoaaaoaro','oao....oao','oo......oo'],
'player_seer':['oo','ovpo','ovpzpo','ovvppvpo','ovvzzvvpo','ovzwozwzvpo','ovzwbwwzvpo','ovvzzzzvvpo','ovpzppzpvo','ovvvzvvvo','opovpzvpovo','ovvpvpvpvvo','oppvvpvppvo','ovvvppvvvo','ovvo..ovvo','oo....oo'],
'player_penitent':['oo..oo','owwwo','owwhwwo','owwsswwo','owsswsswo','onwwswwno','ooswoowsoo','onwwawwwno','owwoaawwwno','oswwaaawwwso','onwwwawwwno','oswwgagwwso','onwwgggwwno','oswwoowwso','onno..onno','ooo....ooo'],
'player_nomad':['oo','ouwwo','ouwlwo','ouwwwwuo','ouwsoswuo','olwsbswlo','ouwwlwwuo','oouwttwuoo','ouwulwuwo','ouwwuwuwwuo','obouwuwooobo','oukuwuwkuko','ouwwowwouwo','ouwwoowwuo','ouwo..owuo','ooo....ooo'],
'player_thorn':['o...o...o','okoukouko','ouklgkluo','okulgluuko','okuwlwuuko','ouwsoswluo','olwsbbswlo','okuwgwuuko','oukuwuukuo','oouukukuuoo','okuouuoukuo','oukkukuukouo','okooouuooooko','okuo..ouko','oko....oko','oo......oo'],
'player_fateweaver':['oo..oo','op..po','opz..zpo','ovpzzpvo','ovwwwwvo','opwosowpo','opwobowpo','ovpzzzpvo','opovvvvopo','ovpzpzpvo','ovovppvovo','opvppvppvo','ovppvvvvpvo','ozvvoovvzo','ovvo..ovvo','oo....oo'],
}
O=C['o']; S=C['s']; M=C['m']; W=C['w']; H=C['h']; G=C['g']; A=C['a']; Y=C['y']; T=C['t']; B=C['b']; R=C['r']; E=C['e']; V=C['v']; P=C['p']; Z=C['z']; K=C['k']; U=C['u']; L=C['l']
def icon(name):
    im=Image.new('RGBA',(16,16)); d=ImageDraw.Draw(im)
    def poly(pts, fill, out=O): d.polygon(pts,fill=fill,outline=out)
    def rect(b,fill,out=None): d.rectangle(b,fill=fill,outline=out)
    def line(pts,fill,width=1): d.line(pts,fill=fill,width=width)
    def dot(pt,fill): d.point(pt, fill=fill)
    def gem(cx,cy,dx,dy,col=V,lit=P,shine=Z):
        poly([(cx,cy-dy),(cx+dx,cy),(cx,cy+dy),(cx-dx,cy)],col)
        poly([(cx,cy-dy+1),(cx+dx-1,cy),(cx-dx+1,cy)],lit,None)
        line([(cx,cy-dy+2),(cx,cy)],shine)
        dot((cx-1,cy-1),shine)
    def shield():
        poly([(2,3),(7,1),(13,3),(12,10),(7,15),(3,10)],G)
        poly([(4,4),(7,3),(11,4),(10,9),(7,12),(5,9)],M,None)
        poly([(7,4),(10,7),(7,10),(5,7)],T,O)
        dot((7,6),B);line([(3,4),(4,9)],A)
    def heart():
        poly([(3,2),(6,2),(7,4),(9,2),(12,2),(14,5),(13,9),(8,14),(7,14),(2,9),(1,5)],R)
        poly([(3,4),(5,3),(7,6),(4,8),(3,7)],E,None);line([(9,4),(11,4)],H)
        line([(7,9),(8,10),(11,7)],W)
    if name=='coin':
        gem(7,7,6,7,V,P,Z);line([(7,2),(7,4),(5,6)],H);line([(8,9),(11,7)],S)
    elif name in ['acc_shield','upg_armor']:
        shield()
        if name=='upg_armor': line([(10,13),(13,10),(15,12)],Y);line([(13,10),(13,15)],Y)
    elif name=='acc_amulet':
        poly([(3,1),(6,1),(7,4),(8,4),(9,1),(12,1),(12,5),(9,8),(6,8),(3,5)],G)
        line([(4,2),(4,5),(6,7),(9,7),(11,5),(11,2)],A);gem(7,10,5,5,V,P,Z)
    elif name=='acc_boots':
        poly([(2,2),(7,2),(7,6),(8,9),(11,9),(13,11),(13,14),(2,14),(1,12),(3,9)],S)
        poly([(4,3),(6,3),(6,9),(10,10),(10,12),(3,12),(3,9)],G,None)
        line([(4,4),(6,4)],A);line([(4,6),(6,6)],W);line([(3,13),(12,13)],M);dot((11,11),H)
    elif name=='acc_clover':
        for p in [(3,3),(8,1),(12,5),(5,8)]:
            x,y=p;poly([(x-2,y),(x,y-1),(x+2,y),(x+3,y+2),(x+1,y+4),(x-1,y+3)],K);dot((x,y+1),U)
        line([(7,6),(8,10),(11,14)],U,2);dot((7,7),L)
    elif name=='acc_crown':
        poly([(1,4),(4,7),(7,1),(9,7),(14,4),(13,12),(12,14),(3,14),(2,12)],G)
        poly([(3,6),(6,8),(7,3),(9,8),(12,6),(11,11),(4,11)],A,None);line([(3,12),(12,12)],Y)
        gem(7,9,2,2,V,P,Z);dot((4,9),H);dot((11,9),H)
    elif name=='acc_gloves':
        poly([(3,1),(5,1),(5,6),(6,1),(8,1),(8,6),(10,2),(11,2),(11,7),(13,5),(14,6),(12,11),(10,14),(4,14),(3,11),(1,7),(1,5),(2,5),(3,7)],S)
        poly([(4,2),(5,2),(5,8),(8,8),(11,7),(11,10),(9,12),(4,12)],G,None)
        line([(5,10),(9,10)],A);dot((8,9),H);line([(5,13),(10,13)],M)
    elif name=='acc_medkit':
        poly([(3,4),(5,4),(5,1),(10,1),(10,4),(13,4),(14,5),(14,13),(12,14),(3,14),(1,12),(1,6)],M)
        rect((6,2,9,4),S);rect((3,5,12,12),W);rect((6,6,8,11),R);rect((4,8,10,9),R);dot((6,6),E);line([(3,5),(12,5)],H)
    elif name=='acc_ring':
        poly([(5,5),(10,5),(13,8),(13,12),(10,14),(5,14),(2,12),(2,8)],G)
        poly([(5,7),(10,7),(11,9),(11,11),(9,12),(6,12),(4,11),(4,9)],O,None);line([(3,9),(5,7),(7,7)],A)
        gem(7,4,4,3,V,P,Z)
    elif name=='acc_scope':
        poly([(1,5),(4,2),(7,2),(8,4),(12,4),(14,6),(14,11),(11,13),(7,12),(4,13),(1,10)],S)
        rect((4,5,11,10),G,O);rect((9,5,11,10),T);rect((11,6,12,9),B);line([(4,4),(9,4)],A);line([(4,11),(7,11)],M)
    elif name=='acc_vampire':
        poly([(1,3),(4,5),(5,3),(7,5),(8,5),(10,3),(11,5),(14,3),(14,10),(11,12),(8,10),(7,14),(6,10),(3,12),(1,10)],V)
        line([(2,5),(4,7),(5,6)],P);line([(10,6),(11,7),(13,5)],P);poly([(6,6),(7,7),(8,6),(8,9),(7,10),(6,9)],H);dot((7,9),R)
    elif name=='upg_max_hp': heart()
    elif name=='upg_lifesteal':
        poly([(7,1),(11,6),(13,10),(11,13),(8,15),(4,13),(2,10),(4,6)],R)
        poly([(7,3),(10,7),(11,10),(8,13),(4,10),(5,7)],E,None);line([(6,6),(4,9),(5,11)],H);rect((7,8,8,12),W);rect((5,9,10,10),W)
    elif name=='upg_attack_speed':
        poly([(7,1),(13,1),(10,6),(14,6),(5,15),(6,9),(2,9)],G)
        poly([(8,2),(11,2),(8,8),(10,8),(6,12),(7,7),(4,7)],Y,None);dot((8,3),H);line([(1,5),(4,5)],T);line([(0,11),(3,11)],T)
    elif name=='upg_damage':
        poly([(12,1),(14,1),(14,5),(6,12),(3,9),(10,2)],M)
        poly([(12,2),(13,2),(13,4),(7,10),(5,9),(11,3)],W,None);line([(12,3),(7,9)],H);poly([(3,8),(8,12),(7,13),(2,9)],A);poly([(3,10),(5,12),(3,14),(1,13)],G)
    elif name=='upg_dodge':
        poly([(1,2),(6,3),(8,6),(10,5),(14,4),(12,10),(8,13),(6,10),(3,10)],T)
        poly([(3,4),(6,5),(7,9),(4,8)],B,None);poly([(10,6),(12,6),(10,9),(8,10)],B,None);line([(1,12),(4,12)],U);line([(0,14),(6,14)],U)
    elif name=='upg_pierce':
        poly([(12,1),(14,1),(14,4),(3,15),(1,13)],M);poly([(12,2),(13,2),(13,3),(3,13),(2,13)],W,None);line([(10,4),(5,9)],H)
        poly([(9,3),(13,7),(9,7),(7,9),(7,5)],Y);line([(1,6),(4,9)],V);line([(3,3),(7,7)],T)
    elif name=='upg_range':
        d.ellipse((1,1,14,14),fill=S,outline=O);d.ellipse((3,3,12,12),outline=T,width=1);d.ellipse((5,5,10,10),outline=U,width=1)
        gem(7,7,2,2,V,P,Z);line([(1,7),(5,7)],A);line([(10,7),(14,7)],A);line([(7,1),(7,5)],A);line([(7,10),(7,14)],A)
    elif name=='upg_speed':
        poly([(3,1),(7,1),(8,5),(9,8),(13,9),(14,12),(12,14),(3,14),(3,11),(5,7)],S)
        poly([(5,2),(6,2),(7,6),(8,10),(12,10),(12,12),(5,12),(6,9)],A,None);line([(5,4),(7,4)],H);line([(1,4),(3,4)],T);line([(0,7),(3,7)],T);line([(0,10),(3,10)],T)
    else: raise ValueError(name)
    return im

# Explicit inventory: do not infer a future sprite or icon from the current assets.
ICON_NAMES = (
    "acc_amulet", "acc_boots", "acc_clover", "acc_crown", "acc_gloves",
    "acc_medkit", "acc_ring", "acc_scope", "acc_shield", "acc_vampire", "coin",
    "upg_armor", "upg_attack_speed", "upg_damage", "upg_dodge", "upg_lifesteal",
    "upg_max_hp", "upg_pierce", "upg_range", "upg_speed",
)


def build_images():
    built = {}
    for source in (sprites, avatars):
        for name, rows in source.items():
            built[f"sprites/{name}.png"] = tile(rows)
    for name in ICON_NAMES:
        built[f"icons/{name}.png"] = icon(name)
    if len(built) != 37:
        raise RuntimeError("Unexpected entity/icon asset count")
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
