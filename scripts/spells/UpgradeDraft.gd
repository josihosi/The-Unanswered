extends RefCounted
## Deterministic sampling for one earned level. A different palette, timing of the network
## exchange, or purchase in the store must never change this shuffle.
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Trace := preload("res://scripts/spells/UpgradeTrace.gd")
const GENERAL := ["attack_speed_pct","speed","max_hp"]
const EFFECT := ["damage","slow","pull","push","burn"]

static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var item = items[i]
		items[i] = items[j]
		items[j] = item

static func _options(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	var effects := []
	var doses := []
	var utility := []
	var d: Dictionary = s.source
	var looks := Choices.look_slots(d)
	for i in d.payloads.size():
		if not looks.is_empty() and i+1 not in looks[0].payloads: continue
		for e in d.payloads[i].effects:
			if e.kind=="burn": doses.append({"id":i+1,"field":"burn"})
			elif e.kind in EFFECT: effects.append({"id":i+1,"field":e.kind})
	for i in d.rules.size():
		if not looks.is_empty() and i+1 not in looks[0].rules: continue
		if not Graph.named(d.rules[i].actions,"travel").is_empty():
			utility.append({"id":i+1,"field":"hop"})
	for i in d.bodies.size():
		if not looks.is_empty() and i+1 not in looks[0].bodies: continue
		var b: Dictionary = d.bodies[i]
		for key in ["reach","radius"]:
			if b.get("shape",{}).has(key): utility.append({"id":i+1,"field":key})
		if b.kind in ["link","actor","zone","point"]: utility.append({"id":i+1,"field":"life"})
	_shuffle(effects,rng)
	_shuffle(utility,rng)
	# A transit cue alone is insufficient. Check actual payments below.
	utility.sort_custom(func(a,b): return a.field=="hop" and b.field!="hop")
	var lanes := [[{"id":0,"field":"cadence"}],effects,utility]
	if not doses.is_empty():
		# Alternate the priority of dose and recharge. Leave room for a
		# separate hit and a shape edit. A failed lane never eats a pick.
		_shuffle(doses,rng)
		lanes.append(doses)
		if rng.randi_range(0,1)==1:
			lanes[3] = lanes[0]
			lanes[0] = doses
	return lanes

static func value(s: Dictionary, change: Dictionary) -> int:
	var id: int = change.id-1
	var d: Dictionary = s.effective
	match change.field:
		"cadence": return s.cooldown
		"damage": return Graph.direct_units(d.payloads[id])
		"hop": return Graph.named(d.rules[id].actions,"travel").delay
		"life": return d.bodies[id].life
		"radius","reach": return d.bodies[id].shape[change.field]
	return Graph.named(d.payloads[id].effects,change.field).amount

static func _useful(change: Dictionary, base: Dictionary, result: Dictionary) -> bool:
	if not result.ok or result.casts==0: return false
	if base.horizon!=result.horizon or base.rolls!=result.rolls: return false
	match change.field:
		"cadence":
			if result.casts<=1: return false
			if base.has("sustained"):
				# A quicker cast must never leave the injured hero behind on
				# paid HP. Also retain total and time-weighted recovery in the
				# ordinary encounters, where injury can be intermittent.
				if not result.has("cadence_check") or result.cadence_check.first_deficit>=0: return false
				if result.healing<base.healing or result.recovery_time<base.recovery_time: return false
				return result.cadence_check.first_advance>=0 or result.healing>base.healing or \
					result.recovery_time>base.recovery_time
			return result.get("useful",0)+result.slow+result.control+result.displacement+ \
				result.get("travel",0)+result.get("swaps",0)+result.get("retrieved",0)+result.get("blocked",0)>0
		"damage","burn":
			var key := "periodic" if change.field=="burn" else "direct"
			var prior := 0.0
			var paid := 0.0
			for id in base.get("counterparts",{}).get(change.id,[change.id]):
				prior += base[key].get(id,0.0)
				paid += result[key].get(id,0.0)
			return paid>prior and result.damage>=base.damage
		"slow": return result.slow > base.slow
		"pull","push": return result.displacement > base.displacement
		"hop": return Trace.preserved(base.paid,result.paid) and Trace.faster(base.paid,result.paid,change.id)
		"life","reach","radius":
			if change.field=="life" and not Trace.preserved(base.paid,result.paid): return false
			return result.seen.has(change.id) and (result.useful>base.useful or result.control>base.control \
				or result.slow>base.slow or result.displacement>base.displacement or result.damage>base.damage \
				or result.get("retrieved",0)>base.get("retrieved",0) or result.get("blocked",0)>base.get("blocked",0))
	return false

# Pre-filter structural timing losses. "before" is strict and reads
# the age of the event even for an action that is delivered later.
static func _blocked_clock(s: Dictionary, change: Dictionary) -> bool:
	var d: Dictionary = s.effective
	if change.field=="hop":
		var route: Dictionary = d.rules[change.id-1]
		var arc := Graph.named(route.actions,"travel")
		if arc.is_empty() or arc.visits<2 or arc.delay<=6: return true
		var types := Graph.arrival_types(d,route,arc)
		var possible := false
		for listener in d.rules:
			if listener.event!="arrival" or listener.source not in types: continue
			if listener.get("branch")!=route.get("branch"): continue
			possible = true
			# Even the deepest admissible delivery must not precede
			# every possible arming tick. Later paths, overlapping gates
			# and actions on another object are resolved by simulation.
			var phase := Graph.named(listener.tests,"phase")
			if not phase.get("value",0) or route.source!=0 or route.event not in ["cast","timer"]: continue
			var depth := mini(arc.hops,arc.visits-1)
			var sent: int = route.at+route.delay+(route.repeat-1)*route.gap
			var age: int = sent+depth*arc.delay+listener.delay+(listener.repeat-1)*listener.gap
			var first := 1000000
			for r in d.rules:
				for a in r.actions:
					if a.kind!="phase" or a.value!=phase.value: continue
					if a.ref!="source" or r.event!="timer": first = 0
					elif r.source==listener.source: first = mini(first,r.at+r.delay)
			if age>=first and age-depth<first: return true
		return not possible
	if change.field!="life": return false
	var life: int = d.bodies[change.id-1].life
	for r in d.rules:
		if r.source!=change.id or r.event not in ["expire","miss"]: continue
		for gate in r.tests:
			if gate.kind=="before" and life<gate.age and gate.age<=life+6: return true
	return false

static func _unused_radius(s: Dictionary, change: Dictionary) -> bool:
	# A passive emitter can drop a large field but have no collision of
	# its own. Its orbit, timer and emission offset use separate values.
	# Keep the shuffled order and prove all potentially useful cards.
	if change.field!="radius": return false
	var body: Dictionary = s.effective.bodies[change.id-1]
	if body.kind not in ["actor","zone"] or body.shape.kind!="disk": return false
	if body.has("walls") or body.has("vitality") or body.has("ramp"): return false
	for event in s.children.get(change.id,{}):
		if event not in ["spawn","timer","expire","distance","phase"]: return false
	# A zone uses its shape for occupancy, an actor uses a fixed halo.
	if body.kind=="zone" and body.get("utility",{}).get("kind") in ["sanctuary","mend"]: return false
	# A paired gate reads the radius of its endpoints.
	for b in s.effective.bodies:
		if b.get("relation")=="pair": return false
	return true

static func generate(context: Dictionary, balance: Balance) -> Dictionary:
	if context.is_empty(): return {}
	var spell: Compiler.Compiled = context.spell
	var rng := RandomNumberGenerator.new()
	var salt := C.fingerprint([context.seed_value,context.visit,context.upgrades,C.DRAW_DOMAIN,
		C.DRAFT_DOMAIN,spell.data.draw_key if spell else ""])
	rng.seed = salt.left(15).hex_to_int()
	var choices := []
	if spell != null:
		var base := balance.evaluate(spell)
		if not base.ok: return {"code":"CANCELLED"} if balance.token.requested() else ordinary(context)
		for lane in _options(spell.data,rng):
			if choices.size()==3: break
			for change in lane:
				if balance.token.requested(): return {"code":"CANCELLED"}
				if _unused_radius(spell.data,change) or _blocked_clock(spell.data,change): continue
				var upgraded := Compiler.compile(spell.data.source,true,context.prior,spell.data.upgrades+[change])
				if not upgraded.has("spell"): continue
				var before := value(spell.data,change)
				var after := value(upgraded.spell.data,change)
				if before==after: continue
				var proof := balance.comparison(spell,upgraded.spell)
				if not proof.ok or not _useful(change,proof.base,proof.result): continue
				choices.append({"change":change,"before":before,"after":after,
					"next":upgraded.spell.data.id,"cost":upgraded.bounds.power,"budget":upgraded.bounds.budget,
					"mechanics":upgraded.spell.data.mechanics})
				break
	var available := GENERAL.duplicate()
	_shuffle(available,rng)
	return _complete(context,choices,available)

static func ordinary(context: Dictionary) -> Dictionary:
	return {} if context.is_empty() else _complete(context,[],GENERAL)

static func _complete(context: Dictionary, choices: Array, available: Array) -> Dictionary:
	for field in available:
		if choices.size()==3: break
		choices.append({"change":{"id":-1,"field":field},"delta":2})
	for entry in choices:
		entry.stamp = context.stamp
		entry.id = C.fingerprint([context.stamp,entry.change,entry.get("next","")])
	return {"stamp":context.stamp,"choices":C.freeze(choices)}
