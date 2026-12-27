extends RefCounted
## A cast selects once. Every child, delayed job and receipt belongs to that
## same root. All random information is public run state, never global RNG.
const C := preload("res://scripts/spells/SpellContract.gd")
const Arena := preload("res://scripts/spells/Battlefield.gd")
const MODES := ["seeded","sequence","manual","cycle_looks"]
const FOE := ["ordinary","boss","wounded","ahead","behind","close","distant","foe_moving","foe_still"]
const PERIOD := {"every_second_cast":2,"every_third_cast":3,"every_fourth_cast":4}
const STEPS := {"every_third_step":3,"every_fifth_step":5}
const STRIDE := 48.0
const GENERAL := ["injured","half_hp","healthy","still","moving","approaching","retreating","near_wall","crowded","isolated","foe_near","source_clear","source_near",
	"every_second_cast","every_third_cast","every_fourth_cast","every_third_step","every_fifth_step"]

# Art-only modes have a single gameplay graph drawn in several ways.
# Use branch-local declaration order, including delayed descendants. Local
# IDs can differ between slots. Rule order and shared references still matter.
static func look_slots(d: Dictionary) -> Array:
	if d.rules.is_empty() or d.rules[0].get("branch",{}).get("mode")!="cycle_looks": return []
	var slots := []
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		var slot: int = r.get("branch",{}).get("slot",0)
		if slot<1 or slot>4: return []
		while slots.size()<slot: slots.append({"bodies":[],"payloads":[],"rules":[]})
		var local: Dictionary = slots[slot-1]
		local.rules.append(i+1)
		for a in r.actions:
			if a.has("body") and not local.bodies.has(a.body): local.bodies.append(a.body)
			if a.has("payload") and not local.payloads.has(a.payload): local.payloads.append(a.payload)
	return slots

static func matching(slots: Array, field: String, id: int, table := "") -> Array:
	if slots.is_empty(): return [id]
	if table=="": table = "rules" if field=="hop" else ("bodies" if field in ["radius","reach","life"] else "payloads")
	for local in slots:
		var at: int = local[table].find(id)
		if at<0: continue
		var ids := []
		for other in slots:
			if at>=other[table].size(): return []
			ids.append(other[table][at])
		return ids
	return []

static func _local_id(ids: Array, value: int) -> int:
	if not value: return 0
	if value not in ids: ids.append(value)
	return 1+ids.find(value)

static func _profile(d: Dictionary, local: Dictionary) -> Array:
	var items := []
	var channels := []
	var groups := []
	for id in local.rules:
		var r: Dictionary = d.rules[id-1].duplicate(true)
		r.erase("branch")
		if r.source>0: r.source = 1+local.bodies.find(r.source)
		elif r.source<0: r.source = -1-local.payloads.find(-r.source)
		if r.has("peer"): r.peer = 1+local.bodies.find(r.peer)
		for item in [r.select]+r.actions+r.tests:
			if item.get("body",0): item.body = 1+local.bodies.find(item.body)
			if item.has("payload"): item.payload = 1+local.payloads.find(item.payload)
			if item.has("channel"): item.channel = _local_id(channels,item.channel)
			if item.has("group"): item.group = _local_id(groups,item.group)
			for field in ["a","b","ref","origin","at"]:
				if item.get(field) is String and item[field].begins_with("slot"):
					item[field] = "slot"+str(_local_id(channels,int(item[field].right(1))))
		items.append(r)
	for id in local.bodies:
		var b: Dictionary = d.bodies[id-1].duplicate(true)
		for field in ["art","cue","art_extent"]: b.erase(field)
		if b.has("group"): b.group = _local_id(groups,b.group)
		items.append(b)
	for id in local.payloads:
		var p: Dictionary = d.payloads[id-1].duplicate(true)
		p.erase("element") # Real periodic schedules live in effects.
		p.bank = _local_id(channels,p.bank)
		p.group = _local_id(groups,p.group)
		for effect in p.effects:
			if effect.has("channel"): effect.channel = _local_id(channels,effect.channel)
		items.append(p)
	for id in channels: items.append(d.channels[id-1])
	return items

static func inspect(d: Dictionary, final := true) -> Dictionary:
	var mode := ""
	var branches := {}
	var owners := {}
	var needed := {}
	for r in d.rules:
		if not r.has("branch"): continue
		var slot: int = r.branch.slot
		if mode!="" and mode!=r.branch.mode: return {"code":"MIXED_CHOICES"}
		mode = r.branch.mode
		if r.source==0 and r.event=="cast":
			if branches.has(slot): return {"code":"DUPLICATE_CHOICE"}
			branches[slot] = true
			needed[slot] = r.select.kind=="near" or r.actions.any(func(a):return a.get("heading") in ["nearest","strongest","largest","smallest"])
		for a in r.actions:
			var handle: int = a.get("body",-a.get("payload",0))
			if handle:
				if owners.has(handle) and owners[handle]!=slot: return {"code":"CROSS_CHOICE"}
				owners[handle] = slot
	if mode=="": return {}
	if branches.size()<2 or branches.size()>4 or (mode=="manual" and branches.size()!=2):
		return {"code":"CHOICE_COUNT","hint":"For choice add on_cast alternatives. Use two total forms for manual, two to four otherwise."}
	for i in branches.size():
		if not branches.has(i+1): return {"code":"CHOICE_GAP"}
	for r in d.rules:
		if not r.has("branch") or not branches.has(r.branch.slot): return {"code":"MIXED_CHOICES"}
		if r.source and owners.get(r.source)!=r.branch.slot: return {"code":"CROSS_CHOICE"}
		if r.has("peer") and owners.get(r.peer)!=r.branch.slot: return {"code":"CROSS_CHOICE"}
		if r.select.get("body",0)>0 and owners.get(r.select.body)!=r.branch.slot: return {"code":"CROSS_CHOICE"}
	if mode=="cycle_looks":
		var seen := []
		for index in branches.size():
			var appearances := []
			for body in d.bodies.size():
				if owners.get(body+1)==index+1:
					var art: int = d.bodies[body].art
					if art<1 or art>d.drawings.size(): return {"code":"DRAWING"}
					appearances.append(d.drawings[art-1])
			if appearances in seen: return {"code":"SAME_LOOK","hint":"Give each alternate form a different drawing."}
			seen.append(appearances)
		if final:
			var slots := look_slots(d)
			var reference := _profile(d,slots[0])
			for index in range(1,slots.size()):
				if _profile(d,slots[index])!=reference:
					return {"code":"LOOKS_DIFFER","hint":"All looks must play alike. For different effects or timing use sequence."}
	return {"mode":mode,"count":branches.size(),"needs":needed}

static func slot(choice: Dictionary, seed_value: int, key: String, ordinal: int, manual: int) -> int:
	if choice.is_empty(): return 0
	match choice.mode:
		"sequence","cycle_looks": return 1 + ordinal % choice.count
		"manual": return manual
	var token := C.fingerprint([seed_value,key,ordinal])
	return 1 + token.left(7).hex_to_int() % choice.count

static func draw(seed_value: int, key: String, ordinal: int, rule: int, source: int, hit: int) -> int:
	# A power-of-two split makes both outcomes equiprobable. All possible
	# children are fully budgeted. This does not consume combat RNG.
	var token := C.fingerprint(["hit",seed_value,key,ordinal,rule,source,hit])
	return token.left(1).hex_to_int() % 2

static func permits(engine, test: String, h: int, origin := Vector2.INF) -> bool:
	var w: Arena = engine.world
	if STEPS.has(test): return engine.crossed_step and engine.strides%STEPS[test]==0
	match test:
		"injured": return w.hp<w.max_hp
		"half_hp": return w.hp*2<=w.max_hp
		"healthy": return w.hp>=w.max_hp
		"still": return engine.still_ticks>=18
		"moving": return engine.still_ticks==0
		"approaching","retreating":
			# Isolate the player's actual movement from an enemy's own
			# pursuit. Facing, idle and strafing don't count as charging.
			if engine.approach==null:
				engine.approach = 0.0
				var step: Vector2 = engine.step_motion
				if step.length_squared()>0.0001:
					var nearest := w.pick(w.caster,480,1)
					if not nearest.is_empty() and not w.dense:
						var toward: Vector2 = engine.step_origin.direction_to(engine.pos(nearest[0]))
						engine.approach = step.normalized().dot(toward)
			return engine.approach>0.25 if test=="approaching" else engine.approach< -0.25
		"source_clear","source_near":
			var site: Vector2 = origin if origin.is_finite() else w.caster
			var nearby := w.pick(site,96.0,1)
			return not w.dense and nearby.is_empty()==(test=="source_clear")
		"near_wall": return not Arena.ARENA.grow(-96).has_point(w.caster)
		"crowded","isolated","foe_near":
			if engine.close_count<0:
				engine.close_count = w.pick(w.caster,128,3).size()
			if w.dense: return false
			if test=="crowded": return engine.close_count>=3
			if test=="isolated": return engine.close_count<=1
			return engine.close_count>=1
	if h>=0 or h==engine.OWNER or not w.targetable(-h): return false
	var f: Dictionary = w.foes[-h]
	var relative: Vector2 = f.pos-w.caster
	match test:
		"foe_moving","foe_still": return f.get("moving_this_tick",false)==(test=="foe_moving")
		"ordinary": return not f.boss
		"boss": return f.boss
		"wounded": return f.hp<f.max_hp
		"ahead": return relative.dot(w.heading)>=0
		"behind": return relative.dot(w.heading)<0
		"close": return relative.length_squared()<=128*128
		"distant": return relative.length_squared()>128*128
	return false
