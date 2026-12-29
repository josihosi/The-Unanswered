#!/usr/bin/env python3
"""Original procedural Foley and magical non-musical oneshots for The Unanswered.
No input audio, tunes, downloaded material, synthesis models, or game RNG.
Requires Python 3 and NumPy; explicit output directory; never changes the game
unless the caller chooses its assets destination.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import wave
import numpy as np

RATE = 22050
TAU = 2 * math.pi

# duration, peak, layers; sound design is deliberately restrained.
# n: filtered noise (level, lo, hi, attack, decay); r: short inharmonic resonance
# (level, f0, f1, attack, decay, detune); g: granular foley (level, lo, hi, grains).
RECIPES = {
 "cast_neutral": (.19,.23,[("n",.7,480,2200,.012,.09),("r",.48,870,420,.009,.085,1.67)]),
 "cast_venom": (.28,.22,[("g",.8,280,1700,7),("n",.42,1500,3800,.025,.13),("r",.28,360,195,.02,.15,1.48)]),
 "cast_storm": (.18,.24,[("g",.63,1200,6500,5),("r",.55,1450,450,.004,.065,1.91),("n",.38,250,900,.006,.07)]),
 "cast_ember": (.26,.23,[("g",.75,950,4100,13),("n",.7,210,1200,.015,.12),("r",.18,290,185,.012,.10,1.31)]),
 "cast_guard": (.30,.22,[("r",.7,530,465,.016,.18,2.13),("n",.35,400,2400,.018,.12),("r",.3,112,78,.005,.12,1.57)]),
 "emitter_wisp": (.29,.15,[("n",.5,1200,4200,.045,.13),("r",.36,880,1120,.036,.13,1.77),("g",.15,1900,5800,3)]),
 "impact_neutral": (.095,.18,[("n",.85,180,1850,.003,.035),("r",.38,215,100,.002,.029,1.93)]),
 "impact_venom": (.17,.17,[("g",.7,240,1250,6),("n",.40,1400,3000,.004,.055),("r",.33,190,115,.005,.066,1.43)]),
 "impact_storm": (.11,.19,[("g",.9,1900,6100,4),("r",.45,860,180,.002,.034,1.89),("n",.31,180,680,.002,.035)]),
 "impact_ember": (.14,.18,[("n",.72,160,1100,.002,.045),("g",.65,1200,4700,8),("r",.2,300,120,.002,.052,1.53)]),
 "impact_guard": (.16,.17,[("r",.8,620,515,.003,.085,2.28),("n",.39,300,1500,.003,.055)]),
 "enemy_fall": (.27,.20,[("g",.63,180,1600,12),("n",.76,170,920,.005,.09),("r",.27,190,67,.003,.12,1.63)]),
 "player_hurt": (.28,.28,[("n",.72,160,1350,.003,.095),("r",.88,165,73,.004,.14,1.37),("g",.28,850,2700,3)]),
 "crystal_pickup": (.16,.20,[("r",.65,1580,1230,.003,.075,2.36),("g",.26,2200,6400,4),("n",.17,500,1300,.003,.04)]),
 "level_rise": (.65,.29,[("n",.62,430,2100,.075,.36),("r",.47,355,530,.045,.30,1.61),("r",.35,1125,785,.021,.30,2.27),("g",.15,1400,4700,10)]),
 "shrine_awake": (.78,.29,[("r",.63,145,100,.028,.4,1.77),("n",.6,100,720,.055,.34),("r",.29,790,555,.045,.40,2.23),("g",.24,900,3000,10)]),
 "altar_open": (.64,.24,[("n",.8,140,1300,.018,.34),("g",.60,430,2100,10),("r",.23,455,270,.019,.32,1.83)]),
 "market_open": (.39,.21,[("g",.88,320,2700,7),("n",.33,130,760,.013,.16),("r",.25,650,415,.005,.14,1.72)]),
 "trial_begin": (.75,.30,[("r",.64,100,71,.013,.38,1.87),("n",.7,120,930,.011,.34),("g",.38,650,1900,10),("r",.25,690,430,.018,.31,2.17)]),
 "surge_warning": (.46,.26,[("r",.82,310,525,.013,.24,1.53),("g",.45,1200,3700,7),("n",.24,250,1350,.025,.17)]),
 "guardian_arrive": (1.08,.36,[("n",.80,75,650,.08,.51),("r",.87,94,55,.03,.55,1.69),("g",.29,400,2300,15),("r",.38,760,310,.08,.44,2.1)]),
 "guardian_fall": (1.16,.38,[("n",.8,65,620,.003,.52),("r",.75,112,48,.007,.47,1.85),("g",.58,230,2600,28),("r",.25,560,270,.014,.61,2.31)]),
 "ritual_open": (.82,.22,[("n",.72,140,1300,.075,.40),("g",.39,550,2900,10),("r",.36,230,145,.04,.45,1.65)]),
 "ritual_proposal": (.54,.23,[("n",.57,650,2500,.07,.29),("r",.53,520,790,.035,.28,1.84),("g",.28,1100,4500,8)]),
 "ritual_check": (.43,.22,[("g",.51,650,4200,6),("r",.47,960,470,.014,.23,2.13),("n",.55,170,1050,.01,.19)]),
 "ritual_tested": (.67,.25,[("r",.65,370,310,.028,.36,2.26),("n",.46,650,2200,.045,.28),("g",.22,1700,5100,6)]),
 "ritual_release": (1.04,.32,[("n",.76,290,3000,.09,.41),("r",.54,310,640,.06,.47,1.74),("r",.38,1020,680,.025,.48,2.41),("g",.24,1600,5500,18)]),
 "ritual_cancel": (.33,.18,[("n",.69,230,1900,.018,.15),("r",.44,490,190,.014,.16,1.51)]),
 "menu_confirm": (.11,.15,[("g",.67,660,2900,3),("r",.41,730,490,.003,.047,1.73)]),
 "menu_cancel": (.12,.14,[("n",.76,240,1500,.002,.043),("r",.37,410,240,.003,.047,1.46)]),
}

def seeded(name):
    seed = int.from_bytes(hashlib.sha256(("unanswered-fidelity-v1:" + name).encode()).digest()[:8],"big")
    return np.random.Generator(np.random.PCG64(seed))

def unit(x):
    rms = np.sqrt(np.mean(x*x))
    return x / max(rms,1e-10)

def band(rng,n,low,high):
    freq=np.fft.rfftfreq(n,1/RATE)
    # Broad soft filter rather than hard cuts/ringing.
    amp=(1-np.exp(-(freq/max(low,1.0))**2))*np.exp(-(freq/high)**2)
    return unit(np.fft.irfft(np.fft.rfft(rng.standard_normal(n))*amp,n=n))

def envelope(t,attack,decay):
    return (1-np.exp(-t/max(attack,0.001)))*np.exp(-t/max(decay,0.001))

def resonance(t,f0,f1,detune):
    duration=max(t[-1],1/RATE)
    phase=TAU*(f0*t+0.5*(f1-f0)*t*t/duration)
    return np.sin(phase)+.29*np.sin(detune*phase+.61)+.12*np.sin((detune+.77)*phase+1.3)

def grains(rng,n,low,high,count):
    out=np.zeros(n)
    for i in range(count):
        duration=int(RATE*rng.uniform(.012,.065))
        start=int(rng.uniform(0,max(n-duration,1)*.86))
        end=min(start+duration,n)
        length=end-start
        if length<4:continue
        w=band(rng,length,low,high)
        env=np.sin(np.linspace(0,np.pi,length))**1.5
        out[start:end]+=w*env*rng.uniform(.12,.7)*np.exp(-1.3*start/n)
    return unit(out)

def generate(name):
    duration,peak,layers=RECIPES[name]
    n=int(round(duration*RATE)); t=np.arange(n)/RATE
    rng=seeded(name)
    x=np.zeros(n)
    for layer in layers:
        kind,gain,*args=layer
        if kind=="n":
            lo,hi,a,d=args
            y=band(rng,n,lo,hi)*envelope(t,a,d)
        elif kind=="r":
            f0,f1,a,d,detune=args
            y=resonance(t,f0,f1,detune)*envelope(t,a,d)
        else:
            lo,hi,count=args
            y=grains(rng,n,lo,hi,count)*envelope(t,.003,duration*.55)
        x+=gain*y
    # Short smooth boundary and DC suppression, soft peak compression;
    # all transient waveforms begin/end at zero, no clicks on retrigger.
    x-=np.mean(x)
    fade=min(int(RATE*.009),n//4)
    ramp=np.sin(np.linspace(0,np.pi/2,fade))**2
    x[:fade]*=ramp; x[-fade:]*=ramp[::-1]
    x=np.tanh(x*0.78)
    return x*peak/max(np.max(np.abs(x)),1e-9)

AMBIENCE={"amb_cloister":(0.055,[(.9,90,480),(.35,420,1500),(.09,1500,4500)]),
          "amb_foundry":(0.065,[(.8,65,240),(.45,180,900),(.10,900,2900)]),
          "amb_observatory":(0.050,[(.7,160,850),(.26,900,2800),(.11,2300,5700)]),
          "ritual_bed":(0.042,[(.68,180,780),(.29,570,1900),(.22,1300,3600),(.06,3000,6200)])}
def ambient(name):
    # Circular FFT filter and integer-cycle amplitude swells; strictly
    # periodic texture, no loop crossfade transient, no tonal composition.
    peak,bands=AMBIENCE[name]; n=int(RATE*(4.5 if name=="ritual_bed" else 12))
    t=np.arange(n)/n
    rng=seeded(name); x=np.zeros(n)
    for i,(gain,low,high) in enumerate(bands):
        swell=(.86+.07*np.sin(TAU*t+0.6*i)+.035*np.sin(TAU*3*t+1.8*i)+.025*np.sin(TAU*5*t+2.7*i)) if name=="ritual_bed" else (.75+.21*np.sin(TAU*(i+1)*t+0.6*i)+.04*np.sin(TAU*(i+3)*t))
        x+=gain*band(rng,n,low,high)*swell
    x=np.tanh(x*.56); x-=np.mean(x)
    return x*peak/max(np.max(np.abs(x)),1e-10)

def quantize(x):
    return np.rint(np.clip(x,-1,1)*32767).astype("<i2")

def write(path,x):
    data=quantize(x)
    with wave.open(str(path),"wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(data.tobytes())
    norm=data.astype(np.float64)/32767
    return {"duration_s":round(len(data)/RATE,5),
            "peak":round(float(np.max(np.abs(norm))),6),
            "rms":round(float(np.sqrt(np.mean(norm*norm))),6),
            "sha256":hashlib.sha256(path.read_bytes()).hexdigest(),
            "frames":len(data)}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir",type=Path,required=True)
    parser.add_argument("--ambience",action="store_true")
    parser.add_argument("--audition",type=Path)
    args=parser.parse_args()
    args.output_dir.mkdir(parents=True,exist_ok=True)
    manifest={"format":"PCM16 mono","sample_rate":RATE,"original":True,"license":"CC0-1.0","numpy":np.__version__,"files":{}}
    reel=[]
    for name in RECIPES:
        x=generate(name)
        manifest["files"][name]=write(args.output_dir/(name+".wav"),x)
        reel.extend([x,np.zeros(int(RATE*.22))])
    if args.ambience:
        for name in AMBIENCE:
            x=ambient(name)
            item=write(args.output_dir/(name+".wav"),x)
            data=quantize(x).astype(float)/32767
            item["wrap_sample_delta"]=round(float(abs(data[-1]-data[0])),6)
            item["max_internal_sample_delta"]=round(float(np.max(np.abs(np.diff(data)))),6)
            manifest["files"][name]=item
    (args.output_dir/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    if args.audition:
        args.audition.parent.mkdir(parents=True,exist_ok=True)
        write(args.audition,np.concatenate(reel))

if __name__=="__main__":
    main()
