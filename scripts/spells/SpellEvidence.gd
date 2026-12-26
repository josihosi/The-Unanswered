extends RefCounted
## The model identifies requested properties, never supplies evidence. The
## compiler checks structural support, and paired trials separately record
## what actually happened. A paid hit on one payload cannot prove another.
const Options := preload("res://scripts/spells/SpellOptions.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Bindings := preload("res://scripts/spells/SpellBindings.gd")
const MOTION := ["homing","enemy_bounce","wall_bounce","orbit","spiral","return","dwell","retrace",
	"moving_field","trail","follow_owner","follow_source","follow_victim","dash","recoil","glide","backtrack","exchange","accelerate","decelerate","grow",
	"distance_gain","hit_streak","moving_orbit","steer","grapple"]
const EFFECT := ["damage","slow","burn","stun","push","pull","capture","fear","panic","charm","shrink","transfigure",
	"barrier","veil","refill","intercept","heal","retrieve","companion","destructible","split","pierce","chain",
	"link","pulse","manual_modes","sequence","random","conditional","defeat","destroyed","wall_impact","slam","mark","share"]
const SPECIAL := ["repeat_victim","victim_only","same_foe","another_foe","handoff","delay","hit_count","custom_audio",
	"permanent","freehand","world_change","inventory_change","other_effect"]
const AVOID := ["damage","heal","movement","companion","random","automatic"]
const FEATURES := MOTION+EFFECT+SPECIAL
const MARKERS := ["catch","wall","return","rebound","destroyed","absorb","dash","recoil","glide","steer","grapple","evade","backtrack","exchange","retrieve","ally_hit","arrival","grow","accelerate","decelerate"]

static func category(key: String) -> String:
	if key in MOTION or key in ["movement","row_ahead","column","fall_from_above","arc_to_aim","expand_moving","contract_moving","grow_in_flight","reach_until_miss","faster_on_return"]: return "motion"
	if key in ["victim_only","repeat_victim","same_foe","another_foe","handoff","highest_hp"]: return "target"
	if Bindings.AFTER.has(key): return "timing"
	if key in ["delay","hit_count","automatic","permanent"]: return "timing"
	if key in ["freehand","appearance_only"]: return "shape"
	return "effect"

static func _has(tags: Dictionary, enabled: bool, key: String) -> void:
	if enabled: tags[key] = true

static func payoff(proof: Dictionary) -> bool:
	if not proof.get("ok",false) or proof.get("casts",0)<=0: return false
	for key in ["damage","control","slow","displacement","healing","blocked","travel","swaps","retrieved"]:
		if proof.get(key,0)>0: return true
	return false

static func piercing(body: Dictionary, rule: Dictionary) -> bool:
	return body.kind=="shot" and rule.event=="contact" and rule.select.kind=="subject" and \
		rule.each>1 and rule.quota>1 and rule.policy=="once" and body.path.kind!="rebound" and \
		not body.has("flight") and not body.get("only_victim",false) and body.get("guidance",{}).get("contact")!="locked" and \
		not rule.actions.any(func(a):return a.kind=="retire" and a.ref=="source")

static func features(d: Dictionary) -> Dictionary:
	var tags := {}
	_has(tags,d.cast.trigger=="auto","automatic")
	for b in d.bodies:
		var m: String = b.get("path",{}).get("kind","fixed")
		var u: String = b.get("utility",{}).get("kind","")
		if u!="":
			if u=="refill_barrier": tags.merge({"barrier":true,"retrieve":true,"refill":true})
			elif u=="guard_helper": tags.barrier = true
			else: tags["heal" if u in ["restore","sanctuary","mend"] else u] = true
			_has(tags,u in Options.Utility.DRIVES or u in ["backtrack","exchange"],"movement")
		_has(tags,Options.seeks(b),"homing")
		_has(tags,b.get("push_direction")=="scatter","random")
		if b.has("ramp"):
			tags["accelerate" if b.ramp.stat=="speed" else "decelerate" if b.ramp.stat=="slowdown" else "grow"] = true
			_has(tags,b.ramp.on=="distance","distance_gain")
			_has(tags,b.ramp.on=="hit_streak","hit_streak")
		if b.has("orbit_shift"): tags.moving_orbit = true
		_has(tags,m=="rebound","enemy_bounce")
		if b.has("recipient"): tags[b.recipient] = true
		_has(tags,b.has("handoff"),"handoff")
		_has(tags,b.has("walls"),"wall_impact")
		_has(tags,b.get("walls",{}).get("bounces",0)>0,"wall_bounce")
		_has(tags,b.kind=="actor","companion")
		_has(tags,b.has("vitality"),"destructible")
		_has(tags,b.kind=="link","link")
		_has(tags,b.get("only_victim",false) or b.get("recipient")=="same_foe" or \
			(m!="rebound" and b.get("guidance",{}).get("contact")=="locked"),"victim_only")
		_has(tags,b.get("shape",{}).get("kind")=="strip","trail")
		_has(tags,b.kind=="zone" and m!="fixed","moving_field")
		_has(tags,m=="playback","retrace")
		_has(tags,Options.returns(b),"return")
		_has(tags,b.get("steps",[]).any(func(s):return s.motion=="dwell"),"dwell")
		if m in ["orbit","spiral"]: tags[m] = true
	for p in d.payloads:
		for e in p.effects:
			tags["capture" if e.kind=="hold" else e.kind] = true
			if e.kind in ["burn","charm"]: tags.damage = true
		if p.share: tags.share = true
	for r in d.rules:
		if r.has("branch"): tags[{"manual":"manual_modes","sequence":"sequence","cycle_looks":"sequence","seeded":"random"}[r.branch.mode]] = true
		if r.has("one_in"): tags.random = true
		_has(tags,r.has("condition"),"conditional")
		_has(tags,r.has("hit_number"),"hit_count")
		_has(tags,r.event=="timer" or r.delay>0,"delay")
		_has(tags,r.event=="catch","intercept")
		_has(tags,r.event=="death","defeat")
		_has(tags,r.event=="destroyed","destroyed")
		_has(tags,r.event=="slam","slam")
		for a in r.actions:
			if a.kind=="travel": tags.pulse = true
			if a.kind=="settle" and r.event=="return": tags.heal = true
			if a.kind=="apply" and r.source>0 and r.source!=100:
				var source: Dictionary = d.bodies[r.source-1]
				if piercing(source,r): tags.pierce = true
				if r.policy=="interval" and r.each>1: tags.repeat_victim = true
			if a.kind!="create": continue
			if r.source!=0:
				tags.chain = true
				if a.count>1: tags.split = true
			if a.frame!="world" and d.bodies[a.body-1].kind=="zone": tags.moving_field = true
			if a.frame in ["owner","source"]: tags["follow_"+a.frame] = true
			if a.frame in ["subject","target"]: tags.follow_victim = true
	return tags

static func difference(d: Dictionary, intent: Dictionary) -> Dictionary:
	var tags := features(d)
	var missing := []
	var forbidden := []
	for key in intent.get("essentials",[]):
		if not tags.has(key) and not key in missing: missing.append(key)
	for lock in Bindings.missing(d,intent):
		if lock.rule not in missing: missing.append(lock.rule)
	for key in intent.get("avoid",[]):
		if tags.has(key) and not key in forbidden: forbidden.append(key)
	return {"missing":missing,"conflicts":forbidden}

static func _check(out: Array, seen: Dictionary, id: int, kind: String, label: String) -> void:
	if not seen.has(str(id)+"."+kind): out.append([id,label])

# The composed graph may contain extra forms with their own prerequisites.
# Keep this independent of action indices. A successful first action does
# not prove its children appeared. A failed search is an observation, not
# proof that the search was the only thing preventing a spawn.
static func coverage(d: Dictionary, seen: Dictionary, witness: Dictionary) -> Dictionary:
	var absent := []
	var targeted := []
	for i in d.bodies.size():
		if not seen.has(i+1): absent.append(i+1)
	for rule in d.rules:
		for a in rule.actions:
			if a.kind=="create" and a.heading in ["nearest","strongest","largest","smallest"] and a.body not in targeted:
				targeted.append(a.body)
	var info := {"forms":d.bodies.size(),"unseen":absent}
	if not targeted.is_empty():
		info.requires_foe = targeted
		info.range_px = C.TARGET_RADIUS
	if not witness.get("no_target",[]).is_empty(): info.missed_search = witness.no_target.duplicate()
	if not witness.get("shot_radii",{}).is_empty(): info.shot_radii_px = witness.shot_radii.duplicate(true)
	return info

static func unobserved(d: Dictionary, proof: Dictionary) -> Array:
	var seen: Dictionary = proof.get("evidence",{})
	var out := []
	for i in d.bodies.size():
		var b: Dictionary = d.bodies[i]
		if not proof.seen.has(i+1):
			out.append([i+1,"spawn"])
			continue
		if b.has("flight"):
			_check(out,seen,i+1,b.flight,{"fall":"fall_from_above","rise":"rise","lob":"arc_to_aim"}[b.flight])
		if b.has("hinge"): _check(out,seen,i+1,"hinge","close_inward")
		if b.has("walls"):
			_check(out,seen,i+1,"reflection" if b.walls.bounces else "wall","wall_bounce" if b.walls.bounces else "wall_impact")
		if Options.returns(b): _check(out,seen,i+1,"return","return")
		if Options.seeks(b): _check(out,seen,i+1,"homing","homing")
		if b.has("recipient"): _check(out,seen,i+1,b.recipient,b.recipient)
		if b.has("at_site"): _check(out,seen,i+1,"placed","placed")
		if b.has("handoff"): _check(out,seen,i+1,"handoff","handoff")
		if b.has("ramp"):
			var change := "accelerate" if b.ramp.stat=="speed" else "decelerate" if b.ramp.stat=="slowdown" else "grow"
			_check(out,seen,i+1,change,change)
			if b.ramp.on=="distance": _check(out,seen,i+1,"distance_gain","distance_gain")
			if b.ramp.on=="hit_streak": _check(out,seen,i+1,"hit_streak","hit_streak")
		if b.has("orbit_shift"): _check(out,seen,i+1,"moving_orbit","moving_orbit")
		if b.get("path",{}).get("kind")=="rebound": _check(out,seen,i+1,"rebound","enemy_bounce")
		if b.has("utility"):
			var u: String = b.utility.kind
			if u=="refill_barrier":
				_check(out,seen,i+1,"hero_absorb","barrier")
				_check(out,seen,i+1,"retrieve","retrieve")
				_check(out,seen,i+1,"refill","refill")
			elif u=="guard_helper": _check(out,seen,i+1,"helper_absorb","barrier")
			else: _check(out,seen,i+1,{"restore":"heal","sanctuary":"heal","barrier":"hero_absorb"}.get(u,u),"heal" if u in ["restore","sanctuary","mend"] else u)
	for i in d.payloads.size():
		var p: Dictionary = d.payloads[i]
		for effect in p.effects:
			if effect.kind in ["consume","streak"]: continue
			_check(out,seen,-i-1,effect.kind,"capture" if effect.kind=="hold" else effect.kind)
		if p.share: _check(out,seen,-i-1,"share","share")
	for rule in d.rules:
		if rule.source>0 and rule.source!=100 and piercing(d.bodies[rule.source-1],rule) and \
				rule.actions.any(func(a):return a.kind=="apply"):
			_check(out,seen,rule.source,"pierce","pierce")
		for a in rule.actions:
			if a.kind=="settle": _check(out,seen,rule.source,"settle_"+str(a.channel),"heal")
		if rule.event=="catch": _check(out,seen,rule.source,"catch","intercept")
		if rule.event=="slam": _check(out,seen,rule.source,"slam","slam")
		if rule.policy=="interval" and rule.each>1: _check(out,seen,rule.source,"repeat","repeat_victim")
		if rule.event=="arrival": _check(out,seen,rule.source,"arrival","pulse")
		if rule.event=="destroyed": _check(out,seen,rule.source,"destroyed","destroyed")
	return out
