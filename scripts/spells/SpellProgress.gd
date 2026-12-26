extends RefCounted
## Event gains belong to one form for the wave. Distance gains belong to a
## single moving instance. A streak is settled once per completed swing.
const C := preload("res://scripts/spells/SpellContract.gd")
const RADIUS_STEP := 18
const FLIGHT_STEP := 10
const REACH_STEP := 12
const TRAVEL_STEP := 72
const SPEED_PERCENT := 15

static func schema() -> Dictionary:
	return {"on":C._enum(["hit","return","absorb","catch","block","retrieve","distance","hit_streak"]),
		"stat":C._enum(["speed","radius","reach"]),"levels":C._enum([1,2,3])}

static func step_size(body: Dictionary) -> int:
	return RADIUS_STEP if body.kind=="zone" else FLIGHT_STEP

static func within_cap(body: Dictionary) -> bool:
	var ramp: Dictionary = body.ramp
	if ramp.stat=="reach": return body.shape.reach+REACH_STEP*ramp.levels<=180
	if ramp.stat!="radius": return true
	return body.shape.radius+step_size(body)*ramp.levels<=(180 if body.kind=="zone" else 64)

static func check(body: Dictionary) -> Dictionary:
	var ramp = body.ramp
	var error := C._check(C._object(schema()),ramp,"ramp")
	if not error.is_empty(): return error
	var moving: bool = body.get("path",{}).get("kind","") in ["line","seek","rebound","return","sortie"]
	if ramp.on=="distance" and not moving:
		return {"code":"TRAVEL_GAIN","hint":"Grow along a straight, homing, returning or bouncing flight. A stationary field cannot gain distance."}
	if ramp.on=="hit_streak" and ramp.stat!="reach":
		return {"code":"STREAK","hint":"A hit streak extends the reach of a single sweep or thrust. An empty swing resets it."}
	if ramp.stat=="speed":
		if not moving or body.has("walls"):
			return {"code":"SPEED_RAMP","hint":"Use a straight, homing, enemy bounce or returning path without walls. Walls have their own speed gain."}
		if body.path.speed*(100+ramp.levels*SPEED_PERCENT)>90000:
			return {"code":"SPEED_LIMIT","hint":"The fastest level cannot exceed 900 px/s."}
	elif ramp.stat=="reach":
		if body.kind!="blade" or ramp.on not in ["hit","hit_streak"] or not within_cap(body):
			return {"code":"REACH_RAMP","hint":"Choose a sweep or thrust, then hit or hit_streak. Maximum reach is 180 px."}
	elif body.kind not in ["zone","actor","shot"] or body.shape.kind!="disk" or body.has("walls") or not within_cap(body) or \
			(body.kind!="zone" and ramp.on not in ["distance","hit"]):
		return {"code":"RADIUS_RAMP","hint":"A projectile or companion gains radius on distance or hit. A disk field supports other events. Avoid wall motion."}
	var utility: String = body.get("utility",{}).get("kind","")
	if (ramp.on in ["absorb","block"] and utility not in ["barrier","refill_barrier"]) or (ramp.on=="retrieve" and utility not in ["retrieve","refill_barrier"]):
		return {"code":"RAMP_SOURCE","hint":"Absorb needs a barrier. Retrieve needs a collector on this same form."}
	return {}

static func settle_swing(engine, b: Dictionary) -> void:
	if b.def.get("ramp",{}).get("stat")!="reach" or b.end>engine.tick: return
	var level: int = engine.gains.get(b.type,0)
	if b.get("paid_hits",0)>0:
		engine.gains[b.type] = mini(b.def.ramp.levels,level+1)
	elif level>0 and b.def.ramp.on=="hit_streak":
		engine.gains[b.type] = 0
		engine.record("miss_reset",{"id":b.id,"pos":b.pos,"level":0,"reach":b.def.shape.reach})

static func listen(engine, b: Dictionary, event: String) -> void:
	var ramp: Dictionary = b.def.ramp
	if ramp.stat=="reach" or (event!=ramp.on and not (ramp.on=="block" and event in ["absorb","catch"])): return
	var old: int = engine.gains.get(b.type,0)
	if old<ramp.levels:
		engine.gains[b.type] = old+1
		# A later cast may inherit a level but cannot prove the struck
		# instance grew. Keep the cause and identity until real motion.
		b["earned_by_"+event] = true

static func advance(engine, b: Dictionary) -> void:
	var level: int = engine.gains.get(b.type,0)
	var ramp: Dictionary = b.def.ramp
	if ramp.on=="distance": level = mini(ramp.levels,floori(b.travelled/float(TRAVEL_STEP)))
	if ramp.stat=="radius": b.previous_radius = b.get("earned_radius",b.def.shape.radius)
	if level<=b.get("gain_level",0): return
	if ramp.stat=="speed":
		if b.leg=="rest" or b.frozen or b.detached or b.get("stage","")=="dwell": return
		b.earned_speed = b.def.path.speed*(100+SPEED_PERCENT*level)/100.0
		engine.record("accelerate",{"id":b.id,"pos":b.pos,"level":level,"speed":b.earned_speed})
	elif ramp.stat=="reach":
		b.blade = b.def.shape.duplicate()
		b.blade.reach += REACH_STEP*level
		engine.record("grow",{"id":b.id,"pos":b.pos,"level":level,"reach":b.blade.reach})
		if ramp.on=="hit_streak": engine.observe(b.type,"hit_streak",b.id)
		elif engine.monitor: engine.monitor.note(b.id,"reach_on_hit")
	else:
		b.earned_radius = b.def.shape.radius+step_size(b.def)*level
		engine.record("grow",{"id":b.id,"pos":b.pos,"level":level,"radius":b.earned_radius,"travel":b.travelled})
		for event in ["absorb","catch","hit","retrieve"]:
			if b.erase("earned_by_"+event): engine.observe(b.type,"grow_on_"+event,b.id)
	if ramp.on=="distance": engine.observe(b.type,"distance_gain",b.id)
	b.gain_level = level
