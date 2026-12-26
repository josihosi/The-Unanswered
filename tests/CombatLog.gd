extends RefCounted
## Opt-in Journey instrumentation, excluded from game exports. Save only
## compiler-checked values and arena facts. A receipt can document a run,
## never authorize a cast or prove by itself that a model was contacted.
const Contract := preload("res://scripts/spells/SpellContract.gd")
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const FORMAT := 4
const DIR := "res://.godot/journey/combat/"
const LIMIT := 200000
const MAX_SAMPLE := 256
const KINDS := ["offline-open-control","offline-scripted","live-prayer","live-smoke"]
const KEYS := ["id","type","target","source","parent","slot","amount","value","count","serial","ally",
	"first","second","gap","other","selected_radius","other_radius","selected_hp","runner_up","other_hp","index","payload","duration","speed","radius","level","stage","hp","bank","gen","ordinal","reach","travel","left"]
signal stepped(tick: int)
var destination := ""
var last := -1
var continuous := true
var samples := []
var occurrences := {}
var frames := PackedStringArray()
var motion := PackedStringArray()
var directions := PackedStringArray()
var manifest := {}
var seen := {}

func open(label: String) -> bool:
	if not Wire._identifier(label) or label.length()>48: return false
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))!=OK: return false
	destination = DIR+label+".json"
	return not FileAccess.file_exists(destination)

func start(route: String, model: String, requests: int, verified: bool, seed_value: int, d: Dictionary) -> bool:
	if route not in KINDS: return false
	if route.begins_with("live-"):
		if not verified or not Wire._model(model) or requests<=0: return false
	elif model!="OFFLINE" or requests!=0 or verified: return false
	manifest = {"format":FORMAT,"engine":Engine.get_version_info().string,"rules":Contract.RULES,
		"route":route,"model":model,"requests":requests,"wave":2,"run_seed":str(seed_value),
		"source":d.source,"upgrades":d.upgrades,"identity":d.id,"mechanics":d.mechanics,"topology":d.topology}
	return true

func sample(fight) -> void:
	# stop() clears instances on the closing tick, preserving its final
	# events. Sample it too, including a lethal hit or a late cast.
	if fight.tick==last: return
	if fight.tick!=last+1: continuous = false
	last = fight.tick
	var hero: Vector2 = fight.world.caster
	var aim: Vector2 = fight.world.aim
	var focus: Vector2 = fight.world.focus
	directions.append(Contract.fingerprint([last,aim.x,aim.y,[focus.x,focus.y] if focus.is_finite() else null]))
	var points := [last,roundi(hero.x*1000),roundi(hero.y*1000)]
	for b in fight.bodies.values():
		points.append([b.id,b.type,roundi(b.pos.x*1000),roundi(b.pos.y*1000)])
	motion.append(Contract.fingerprint(points))
	var frame := []
	for e in fight.events:
		var k: String = e.kind
		occurrences[k] = occurrences.get(k,0)+1
		if k=="spawn": seen[e.type] = true
		var facts := {"tick":last,"kind":k}
		for key in KEYS:
			if e.get(key) is int or e.get(key) is float: facts[key] = e[key]
		for key in ["pos","dir","from","to","at","origin"]:
			if e.get(key) is Vector2:
				var p: Vector2 = e[key]
				facts[key] = [roundi(p.x*1000),roundi(p.y*1000)]
		if occurrences[k]<=12 and samples.size()<MAX_SAMPLE: samples.append(facts)
		frame.append(facts)
	# Commit to the full ordered event stream, even after the sample cap.
	if not frame.is_empty(): frames.append(Contract.fingerprint(frame))
	stepped.emit(last)

func result(fight) -> Dictionary:
	return {"stats":fight.stats,"evidence":fight.evidence.keys(),"fault":fight.fault,"stopped":fight.stopped,
		"event_counts":occurrences,"event_samples":samples,"events":Contract.fingerprint(frames),
		"positions":Contract.fingerprint(motion),"aims":Contract.fingerprint(directions),"ticks":last+1}

# Godot prints at most 15 significant decimal digits for a Float64. The
# full event digest must still match exactly. Allow only the JSON roundtrip
# error in displayed scalar samples, never in IDs, positions or tick counts.
static func same_samples(actual: Array, saved: Variant) -> bool:
	if not saved is Array or actual.size()!=saved.size(): return false
	for i in actual.size():
		var a: Dictionary = actual[i]
		if not saved[i] is Dictionary or a.size()!=saved[i].size(): return false
		for key in a:
			var n = saved[i].get(key)
			if a[key] is float:
				if not (n is float or n is int) or not is_finite(n) or absf(n-a[key])>0.00000001: return false
			elif typeof(a[key])!=typeof(n) or n!=a[key]: return false
	return true

func complete(fight) -> bool:
	return continuous and fight.stopped and last>=0 and last==fight.tick and motion.size()==last+1 and directions.size()==last+1

func save(fight) -> bool:
	if not complete(fight): return false
	if destination=="" or manifest.is_empty() or FileAccess.file_exists(destination): return false
	var body := JSON.stringify(manifest.merged(result(fight)),"",true,true)
	if body.to_utf8_buffer().size()+1>LIMIT: return false
	var f := FileAccess.open(destination,FileAccess.WRITE)
	if f==null: return false
	f.store_line(body)
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	return ok
