extends RefCounted
## A small wave-local counter per form. Only settled arena events advance it.
## Overlapping copies read the same counter on their next motion update.
const C := preload("res://scripts/spells/SpellContract.gd")
const RADIUS_STEP := 18
const SPEED_PERCENT := 15

static func schema() -> Dictionary:
	return {"on":C._enum(["hit","return","absorb","catch","retrieve"]),
		"stat":C._enum(["speed","radius"]),"levels":C._enum([1,2,3])}

static func check(body: Dictionary) -> Dictionary:
	var ramp = body.ramp
	var error := C._check(C._object(schema()),ramp,"ramp")
	if not error.is_empty(): return error
	if ramp.stat=="speed":
		if body.get("path",{}).get("kind","") not in ["line","seek","rebound","return","sortie"] or body.has("walls"):
			return {"code":"SPEED_RAMP","hint":"Use a straight, homing, enemy bounce or returning path without walls. Walls have their own speed gain."}
		if body.path.speed*(100+ramp.levels*SPEED_PERCENT)>90000:
			return {"code":"SPEED_LIMIT","hint":"The fastest level cannot exceed 900 px/s."}
	elif body.kind!="zone" or body.shape.kind!="disk" or body.has("walls") or body.shape.radius+RADIUS_STEP*ramp.levels>180:
		return {"code":"RADIUS_RAMP","hint":"Use a disk field with contact or intercept. The largest radius must fit 180 px."}
	var utility: String = body.get("utility",{}).get("kind","")
	if (ramp.on=="absorb" and utility!="barrier") or (ramp.on=="retrieve" and utility!="retrieve"):
		return {"code":"RAMP_SOURCE","hint":"Absorb needs a barrier. Retrieve needs a collector on this same form."}
	return {}

static func listen(engine, b: Dictionary, event: String) -> void:
	var ramp: Dictionary = b.def.ramp
	if event!=ramp.on: return
	var old: int = engine.gains.get(b.type,0)
	if old<ramp.levels: engine.gains[b.type] = old+1

static func advance(engine, b: Dictionary) -> void:
	var level: int = engine.gains.get(b.type,0)
	var ramp: Dictionary = b.def.ramp
	if ramp.stat=="radius": b.previous_radius = b.get("earned_radius",b.def.shape.radius)
	if level<=b.get("gain_level",0): return
	if ramp.stat=="speed":
		if b.leg=="rest" or b.frozen or b.detached or b.get("stage","")=="dwell": return
		b.earned_speed = b.def.path.speed*(100+SPEED_PERCENT*level)/100.0
		engine.record("accelerate",{"id":b.id,"pos":b.pos,"level":level,"speed":b.earned_speed})
	else:
		b.earned_radius = b.def.shape.radius+RADIUS_STEP*level
		engine.record("grow",{"id":b.id,"pos":b.pos,"level":level,"radius":b.earned_radius})
	b.gain_level = level
