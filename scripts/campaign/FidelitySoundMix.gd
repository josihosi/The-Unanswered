extends RefCounted
## Pure local voice admission for original non-musical campaign effects.
## Never touches simulation RNG, gameplay ticks, provider data or user logs.
## Every imported sample is peak-limited to .40. The live mixer attenuates
## only dense overlap and ducks quiet combat voices under priority cues.
## Conservative coherent one-shot sum <= .80, reserving room for both
## separately quiet ambience/ritual beds. Solo effects stay expressive.
const VOICES:=8
const MAX_GAIN:=0.55
const MAX_SUM:=0.80
const GROUPS:={"cast":[2,85],"impact":[2,85],"fall":[1,120],"loot":[1,105],"hurt":[1,130],"ui":[2,45],"ritual":[3,0],"signal":[2,0]}
# [group, priority, linear gain, same-effect minimum ms]
const EFFECTS:={
	"cast_neutral":["cast",18,0.42,90],"cast_venom":["cast",18,0.42,90],"cast_storm":["cast",18,0.42,90],"cast_ember":["cast",18,0.42,90],"cast_guard":["cast",18,0.42,90],
	"emitter_wisp":["cast",15,0.28,110],
	"impact_neutral":["impact",22,0.38,80],"impact_venom":["impact",22,0.38,120],"impact_storm":["impact",22,0.38,100],"impact_ember":["impact",22,0.38,100],"impact_guard":["impact",22,0.38,95],
	"enemy_fall":["fall",16,0.32,130],"player_hurt":["hurt",66,0.50,180],"crystal_pickup":["loot",20,0.28,120],
	"level_rise":["signal",78,0.54,350],"shrine_awake":["signal",75,0.54,300],
	"altar_open":["ui",45,0.42,100],"market_open":["ui",40,0.40,100],
	"trial_begin":["signal",64,0.48,300],"surge_warning":["signal",90,0.55,500],"guardian_arrive":["signal",96,0.55,500],"guardian_fall":["signal",100,0.55,500],
	"ritual_open":["ritual",44,0.42,100],"ritual_proposal":["ritual",48,0.44,0],"ritual_check":["ritual",52,0.44,0],"ritual_tested":["ritual",55,0.46,0],"ritual_release":["ritual",88,0.55,0],"ritual_cancel":["ritual",58,0.42,0],
	"menu_confirm":["ui",36,0.36,65],"menu_cancel":["ui",37,0.32,65],
	"resonance_ferry":["signal",70,0.44,200],"resonance_address":["signal",70,0.44,200]
}
var voices:Dictionary={}
var recent_ids:Dictionary={}
var recent_groups:Dictionary={}
var serial:=0

func retire(now:int)->void:
	for slot in voices.keys():
		if voices[slot].until<=now:voices.erase(slot)

func clear(group:String="")->Array:
	var removed:Array=[]
	for slot in voices.keys():
		if group=="" or voices[slot].group==group:
			removed.append(slot)
			voices.erase(slot)
	if group=="":
		recent_ids.clear()
		recent_groups.clear()
	else:
		recent_groups.erase(group)
		for id in recent_ids.keys():
			if EFFECTS.get(id,[""])[0]==group:recent_ids.erase(id)
	return removed

func request(id:String,now:int,duration:int)->Dictionary:
	if not EFFECTS.has(id) or duration<=0:return {}
	retire(now)
	var spec:Array=EFFECTS[id]
	var group:String=spec[0]
	var priority:int=spec[1]
	var limits:Array=GROUPS[group]
	if now-int(recent_ids.get(id,-1000000))<int(spec[3]) or now-int(recent_groups.get(group,-1000000))<int(limits[1]):return {}
	var members:Array=voices.keys().filter(func(slot):return voices[slot].group==group)
	var slot:=-1
	var candidates:Array=[]
	if members.size()>=int(limits[0]):
		candidates=members
	elif voices.size()>=VOICES:
		candidates=voices.keys()
	else:
		for i in VOICES:
			if not voices.has(i):slot=i;break
	if slot<0:
		# Never interrupt a danger cue with a critical mass of small hits.
		# Equal-priority events replace the oldest only within their own
		# group, rather than defeating unrelated UI or reward cues.
		for candidate in candidates:
			var current:Dictionary=voices[candidate]
			if current.priority>priority or (current.priority==priority and current.group!=group):continue
			if slot<0 or current.priority<voices[slot].priority or (current.priority==voices[slot].priority and current.serial<voices[slot].serial):slot=candidate
	if slot<0:return {}
	var stolen:=voices.has(slot)
	serial+=1
	var gain:=minf(float(spec[2]),MAX_GAIN)
	voices[slot]={"id":id,"group":group,"priority":priority,"gain":gain,"until":now+duration,"serial":serial}
	recent_ids[id]=now;recent_groups[group]=now
	return {"slot":slot,"gain":gain,"priority":priority,"stolen":stolen}

func normalized_gains()->Dictionary:
	var gains:Dictionary={}
	var duck:=voices.values().any(func(v):return v.priority>=70)
	var sum:=0.0
	for slot in voices:
		var voice:Dictionary=voices[slot]
		var gain:float=voice.gain*(0.50 if duck and voice.priority<40 else 1.0)
		gains[slot]=gain
		sum+=0.40*gain
	var scale:=minf(1.0,MAX_SUM/maxf(0.001,sum))
	for slot in gains:gains[slot]*=scale
	return gains

func peak_bound()->float:
	var sum:=0.0
	for gain in normalized_gains().values():sum+=0.40*float(gain)
	return sum

# Physical compiled payload semantics, not the illustrator's palette or
# the wish text. Mixed whole spells get a neutral cast; each paid impact
# still chooses its own actual element.
static func impact_family(packet:Dictionary,periodic:bool=false)->String:
	var element:String=packet.get("element","neutral")
	var effects:Array=packet.get("effects",[])
	if periodic:return "venom" if element=="venom" else "ember"
	if element=="storm" and effects.any(func(e):return e.get("kind")=="damage"):return "storm"
	if effects.any(func(e):return e.get("kind")=="burn"):return "venom" if element=="venom" else "ember"
	return "neutral"

static func cast_family(graph:Dictionary)->String:
	var families:Array=[]
	for packet in graph.get("payloads",[]):
		var family:=impact_family(packet)
		if family not in families:families.append(family)
	for body in graph.get("bodies",[]):
		if body.get("utility",{}).get("kind","") in ["barrier","refill_barrier","guard_helper","restore","sanctuary","mend","veil"] and "guard" not in families:families.append("guard")
	if families.size()==1:return families[0]
	return "neutral"
