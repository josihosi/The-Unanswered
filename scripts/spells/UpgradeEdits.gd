extends RefCounted
## One typed edit of one graph operation. IDs belong to the unexpanded
## source, never the previous spell inside a copy. Each operation has a
## single bounded next step. Callers cannot supply amounts or extra edits.
const C := preload("res://scripts/spells/SpellContract.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Budget := preload("res://scripts/spells/SpellBudget.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const BASE_EFFECTS := ["damage","slow","pull","push","burn","heal"]
const DURATIONS := ["stun","hold","fear","panic","charm","shrink","transfigure"]
const PAYLOADS := BASE_EFFECTS+DURATIONS+["burn_ticks","slow_time","streak","marks"]
const RULES := ["hop","relay","targets","burst","acquire","pulse","gap","contacts","rehit",
	"window","proximity","threshold","network","catch_limit","intercept","trips"]
const BODIES := ["radius","reach","life","width","outer","sweep","windup","legs","wall_legs",
	"wall_gain","speed_up","seek_turn","seek_range","orbit","angular","growth","ramp","outbound",
	"span","sense","ward","recovery","travel","utility_range","capacity","conceal","vitality"]
const EXTRA := ["legs","sweep","pulse","contacts","targets","burn_ticks","intercept","relay","trips"]
const CONTACT := ["contact","cross","enter","stay","exit","catch"]
const CLOCK := ["hop","gap","windup","rehit","window","life","outbound","pulse","sense","burn_ticks"]

static func part(field: String) -> String:
	if field in RULES: return "rules"
	if field in BODIES: return "bodies"
	if field in PAYLOADS: return "payloads"
	return ""

static func homologs(d: Dictionary, field: String, id: int) -> Array:
	return Choices.matching(Choices.look_slots(d),field,id,part(field))

static func _stops(r: Dictionary) -> bool:
	return r.actions.any(func(a):return a.kind=="retire" and a.ref=="source")

static func _hit_rule(r: Dictionary) -> bool:
	return r.event in CONTACT and r.select.kind=="subject" and r.actions.any(func(a):return a.kind=="apply") and not _stops(r)

static func _body_fields(b: Dictionary, listeners: Dictionary) -> Array:
	var fields := []
	var path: Dictionary = b.get("path",{})
	var mode: String = path.get("kind","")
	var shape: Dictionary = b.get("shape",{})
	var u: Dictionary = b.get("utility",{})
	var utility: String = u.get("kind","")
	var physical := listeners.keys().any(func(k):return k in CONTACT+["coverage","meet","distance","alarm","surrounded","release","return","wall","transfer"])
	if b.kind in ["actor","zone","point","link"] or b.kind=="shot" and physical: fields.append("life")
	if b.kind=="link":
		if listeners.has("stay") or listeners.has("enter") or listeners.has("exit") or listeners.has("contact"): fields.append("width")
		fields.append("span")
		if b.sense_until>0 and (listeners.has("cross") or listeners.has("enter")): fields.append("sense")
		return fields
	match shape.get("kind",""):
		"disk": fields.append("radius")
		"sector":
			fields.append("reach")
			if mode=="swing": fields.append("sweep")
			if shape.windup: fields.append("windup")
		"strip": fields.append("width")
		"annulus":
			fields.append("width")
			if shape.end>shape.start: fields.append("outer")
	if b.has("walls") and b.walls.bounces:
		fields.append_array(["wall_gain","wall_legs"])
	if b.has("ramp") and b.ramp.stat!="slowdown": fields.append("ramp")
	if b.has("vitality"): fields.append("vitality")
	if path.has("speed") and (physical or b.has("fetch") or b.has("visits") or listeners.has("timer") or
			utility in ["mend","sanctuary","retrieve","guard_helper","lure"]):
		if not b.has("flight"): fields.append("speed_up")
	if path.has("reach") and not b.has("steps"):
		fields.append("seek_range")
		if path.turn>0: fields.append("seek_turn")
	if mode=="rebound": fields.append("legs")
	if mode in ["return","sortie"] and b.get("home",{}).get("turn")!="paid_hit": fields.append("outbound")
	if mode=="orbit": fields.append("orbit")
	if mode=="spiral": fields.append("growth")
	if path.has("angular"): fields.append("angular")
	if u.has("hp"): fields.append("recovery" if utility in ["restore","sanctuary","mend"] else "ward")
	if u.has("distance"): fields.append("travel")
	if u.has("radius") or u.has("reach"): fields.append("utility_range")
	if u.has("limit"): fields.append("capacity")
	if u.has("ticks"): fields.append("conceal")
	return fields

static func _rule_fields(d: Dictionary, r: Dictionary) -> Array:
	var fields := []
	var q: Dictionary = r.select
	var b: Dictionary = d.bodies[r.source-1] if r.source>0 and r.source<=d.bodies.size() else {}
	var mode: String = b.get("path",{}).get("kind","")
	var use: bool = r.actions.any(func(a):return a.kind in ["create","apply","link","convert","settle"])
	if not Graph.named(r.actions,"travel").is_empty(): fields.append_array(["hop","relay"])
	if q.kind=="near" and use:
		fields.append("burst" if r.actions.any(func(a):return a.kind=="apply") else "acquire")
	if q.kind in ["near","connected","incident"] and use and not _stops(r):
		fields.append("targets")
		if q.kind=="connected": fields.append("network")
	if r.event=="timer" and use and not _stops(r) and (r.repeat>1 or r.at>=6 and r.at<=120):
		fields.append("pulse")
	if r.repeat>1 and r.gap>6 and use: fields.append("gap")
	if r.event=="catch": fields.append_array(["intercept","catch_limit"])
	if r.event=="return" and not Graph.named(r.actions,"depart").is_empty(): fields.append("trips")
	if _hit_rule(r) and mode not in ["rebound","swing"] and not b.get("only_victim",false) and not b.has("flight"):
		if r.policy in ["interval","once","pass","pulse"]:
			if r.policy=="interval" or b.get("guidance",{}).get("contact")!="locked":
				fields.append("contacts")
	if r.policy=="interval" and r.each>1 and not _stops(r): fields.append("rehit")
	for test in r.tests:
		if test.kind=="before" and r.event not in ["expire","miss"]: fields.append("window")
		if test.kind=="distance": fields.append("proximity")
		if test.kind=="amount" and r.event=="threshold" and r.source>=0: fields.append("threshold")
	return fields

static func _payload_fields(p: Dictionary) -> Array:
	var fields := []
	for effect in p.effects:
		var kind: String = effect.kind
		if kind in BASE_EFFECTS or kind in DURATIONS: fields.append(kind)
		if kind=="burn": fields.append("burn_ticks")
		if kind=="slow": fields.append("slow_time")
		if kind=="streak": fields.append("streak")
		if kind=="mark": fields.append("marks")
	return fields

static func fields(d: Dictionary, table: String, id: int) -> Array:
	if table=="" or id<1 or id>d[table].size(): return []
	var v: Dictionary = d[table][id-1]
	if table=="payloads": return _payload_fields(v)
	if table=="rules": return _rule_fields(d,v)
	var listeners := {}
	for r in d.rules:
		if r.source==id: listeners[r.event] = true
	return _body_fields(v,listeners)

static func catalog(s: Dictionary) -> Array:
	var options := []
	var d: Dictionary = s.effective
	var looks := Choices.look_slots(s.source)
	for group in ["payloads","rules","bodies"]:
		for i in s.source[group].size():
			if not looks.is_empty() and i+1 not in looks[0][group]: continue
			for field in fields(d,group,i+1):
				var change := {"field":field,"id":i+1}
				if not options.has(change): options.append(change)
	return options

static func value(s: Dictionary, change: Dictionary) -> int:
	if change.field=="cadence": return s.cooldown
	var field: String = change.field
	var table := part(field)
	var v: Dictionary = s.effective[table][change.id-1]
	if table=="payloads":
		if field=="damage": return Graph.direct_units(v)
		if field=="slow_time": return Graph.named(v.effects,"slow").duration
		if field=="burn_ticks": return Graph.named(v.effects,"burn").ticks
		if field=="marks": return Graph.named(v.effects,"mark").amount
		if field=="streak": return Graph.named(v.effects,"streak").threshold
		return Graph.named(v.effects,field)["duration" if field in DURATIONS else "amount"]
	if table=="rules":
		match field:
			"hop": return Graph.named(v.actions,"travel").delay
			"relay": return Graph.named(v.actions,"travel").hops
			"burst","acquire": return v.select.radius
			"targets": return v.select.limit
			"network": return v.select.hops
			"pulse": return v.repeat
			"gap","rehit": return v[field]
			"contacts","intercept","trips": return v.each
			"catch_limit": return Graph.named(v.tests,"shot").max_hp
			"window": return Graph.named(v.tests,"before").age
			"proximity": return Graph.named(v.tests,"distance").reach
			"threshold": return Graph.named(v.tests,"amount").min
	match field:
		"radius","reach","windup": return v.shape[field]
		"width": return v.width if v.kind=="link" else v.shape.width
		"sweep": return v.shape.angle
		"outer": return v.shape.end
		"life","span","vitality": return v[field]
		"sense": return v.sense_until
		"orbit": return v.path.radius
		"angular": return absi(v.path.angular)
		"growth","legs": return v.path[field]
		"outbound": return v.path.get("age",v.path.get("out",0))
		"speed_up": return v.path.speed
		"seek_turn": return v.path.turn
		"seek_range": return v.path.reach
		"wall_legs": return v.walls.bounces
		"wall_gain": return v.walls.gain
		"ramp": return v.ramp.levels
		"ward","recovery": return v.utility.hp
		"travel": return v.utility.distance
		"utility_range": return v.utility.get("reach",v.utility.get("radius",0))
		"capacity": return v.utility.limit
		"conceal": return v.utility.ticks
	return 0

static func _step(item: Dictionary, key: String, delta: int, bound: int) -> bool:
	if item.is_empty() or not item.has(key): return false
	var n: int = item[key]
	if delta==0 or (delta>0 and n>=bound) or (delta<0 and n<=bound): return false
	item[key] = mini(n+delta,bound) if delta>0 else maxi(n+delta,bound)
	return item[key]!=n

static func _next(item: Dictionary, key: String, values: Array) -> bool:
	var before: int = item[key]
	var next := before
	for step in values:
		if step>before and (next==before or step<next): next = step
	item[key] = next
	return before!=next

static func _packet(d: Dictionary, p: Dictionary, field: String) -> bool:
	var e := Graph.named(p.effects,field)
	match field:
		"damage":
			# Cross rounding plateaus, stopping on the first payable change.
			var initial := Graph.direct_units(p)
			while e.amount<40:
				e.amount += 1
				if Graph.direct_units(p)>initial: return true
		"burn","heal": return _step(e,"amount",1,8)
		"slow": return _step(e,"amount",2,50)
		"pull","push": return _step(e,"amount",2,30)
		"slow_time": return _step(Graph.named(p.effects,"slow"),"duration",6,120)
		"stun","hold": return _step(e,"duration",6,30 if field=="stun" else 60)
		"marks":
			e = Graph.named(p.effects,"mark")
			if e.channel>d.channels.size(): return false
			return _step(e,"amount",1,d.channels[e.channel-1].cap)
		"streak": return _step(e,"threshold",-1,2)
		"burn_ticks":
			e = Graph.named(p.effects,"burn")
			if e.channel>d.channels.size() or not _step(e,"ticks",1,5): return false
			# At equality the status is removed before the last tick.
			var channel: Dictionary = d.channels[e.channel-1]
			channel.life = maxi(channel.life,e.interval*e.ticks+1)
			return true
		_:
			if field in DURATIONS: return _next(e,"duration",Options.INFLUENCE[field])
	return false

static func _rule(d: Dictionary, r: Dictionary, field: String) -> bool:
	match field:
		"hop": return _step(Graph.named(r.actions,"travel"),"delay",-1,6)
		"relay":
			var a := Graph.named(r.actions,"travel")
			var previous: int = a.visits
			if not _step(a,"hops",1,8): return false
			a.visits = maxi(previous,a.hops+1)
			if a.visits==previous: return true
			# A third post cannot respond through a shared two-post
			# allowance. Extend only listeners funded for every old
			# visit, and only where another post could exist.
			var kinds := Graph.arrival_types(d,r,a)
			var supply := _supply(d)
			for receiver in d.rules:
				if receiver.event!="arrival" or receiver.source not in kinds or receiver.get("branch")!=r.get("branch"): continue
				var copies: int = supply.get(receiver.source,0)
				var count: int = receiver.repeat*receiver.select.get("limit",1)
				var funded: int = previous*r.quota*count
				if receiver.quota>=funded and copies*count>funded:
					receiver.quota = maxi(receiver.quota,mini(copies*count,funded+r.quota*count))
			return true
		"network": return _step(r.select,"hops",1,8)
		"acquire","burst": return _step(r.select,"radius",48 if field=="burst" else 40,480)
		"targets": return _step(r.select,"limit",1,8)
		"pulse":
			if r.repeat==1: r.gap = r.at
			if not _step(r,"repeat",1,6): return false
			var due: int = r.at+r.delay+(r.repeat-1)*r.gap
			if r.source>0 and (r.source>d.bodies.size() or due>d.bodies[r.source-1].life): return false
			var gate := Graph.named(r.tests,"before")
			return gate.is_empty() or due-r.delay<gate.age
		"gap","rehit": return _step(r,field,-6,6)
		"contacts","intercept": return _step(r,"each",1,3 if field=="intercept" else 32)
		"trips":
			if not _step(r,"each",1,3): return false
			var paid := false
			for child in d.rules:
				if child.source!=r.source or child.event not in ["contact","return"]: continue
				if child.event=="contact" and child.policy!="pass": continue
				if child.actions.any(func(a):return a.kind in ["apply","settle","create"]):
					child.each = maxi(child.each,r.each+1)
					paid = true
			return paid
		"catch_limit": return _step(Graph.named(r.tests,"shot"),"max_hp",4,40)
		"window": return _step(Graph.named(r.tests,"before"),"age",6,480)
		"proximity": return _step(Graph.named(r.tests,"distance"),"reach",40,480)
		"threshold":
			var gate := Graph.named(r.tests,"amount")
			var spend := Graph.named(r.actions,"consume")
			if spend.is_empty() or spend.channel!=gate.channel or spend.amount!=gate.min: return false
			if not _step(gate,"min",-1,1): return false
			spend.amount = gate.min
			return true
	return false

static func _body(d: Dictionary, b: Dictionary, id: int, field: String) -> bool:
	match field:
		"radius","reach": return _step(b.shape,field,8,180 if field=="radius" else 144)
		"life": return _step(b,"life",6,360)
		"width": return _step(b if b.kind=="link" else b.shape,"width",4,32)
		"outer": return _step(b.shape,"end",32,180)
		"windup":
			var n := mini(4,mini(60-b.shape.recovery,b.shape.windup))
			if n<1: return false
			b.shape.windup -= n
			b.shape.recovery += n
			return true
		"legs","sweep":
			var sweep := field=="sweep"
			if sweep:
				if not _step(b.shape,"angle",50,180): return false
			elif not _step(b.path,"legs",1,4): return false
			var hits := false
			for r in d.rules:
				if r.source!=id or r.event!="contact" or not _hit_rule(r): continue
				if r.policy not in ["once","pass","pulse"]: continue
				if sweep:
					if not _step(r,"each",1,32): return false
				else: r.each = maxi(r.each,b.path.legs)
				hits = true
			return hits
		"outbound":
			# Add equal time for the trip home. Never postpone a paid-hit
			# turn or spend the requested return window on the outward leg.
			if b.life>348: return false
			b.life += 12
			if b.path.kind=="return": return _step(b.path,"age",6,359)
			if b.path.back>174: return false
			b.path.back += 6
			return _step(b.path,"out",6,180)
		"speed_up": return _step(b.path,"speed",60,900)
		"seek_range": return _step(b.path,"reach",40,480)
		"seek_turn": return _step(b.path,"turn",90,720)
		"angular":
			var limit := 360 if b.has("orbit_shift") else 540
			var signum := signi(b.path.angular)
			return _step(b.path,"angular",45*signum,limit*signum)
		"orbit": return _step(b.path,"radius",16,120 if b.has("orbit_shift") else 160)
		"growth": return _step(b.path,"growth",30,240)
		"ramp": return _step(b.ramp,"levels",1,3)
		"span": return _step(b,"span",48,480)
		"sense": return _step(b,"sense_until",12,480)
		"wall_gain": return _step(b.walls,"gain",15,30)
		"wall_legs": return _step(b.walls,"bounces",1,4)
		"vitality": return _next(b,"vitality",Options.LIFE)
		"ward","recovery","travel","utility_range","capacity","conceal":
			var u: Dictionary = b.utility
			var key: String = {"ward":"hp","recovery":"hp","travel":"distance","utility_range":"reach" if u.has("reach") else "radius",
				"capacity":"limit","conceal":"ticks"}[field]
			return _next(u,key,Options.Utility.options()[u.kind][key].enum)
	return false

# Execution ceilings are shared across all instances of the same rule.
# Only grow capacity along the actual producer/receipt chain. Retain spare
# space, unrelated rules and intentionally narrower branches. A new timer
# occurrence, for example, needs the emitted body's hit and child quotas too.
static func _supply(d: Dictionary) -> Dictionary:
	var supply := {0:1}
	for r in d.rules:
		for a in r.actions:
			var key: int = a.get("body",-a.get("payload",0))
			if not key: continue
			supply[key] = supply.get(key,0)+r.quota*a.get("count",1)
	return supply

static func _room(r: Dictionary, supply: Dictionary) -> int:
	var count: int = supply.get(r.source,0)
	if r.source>0 and r.event not in ["spawn","timer","expire","destroyed"]: count *= r.each
	return count*r.repeat*r.select.get("limit",2 if r.select.kind=="endpoints" else 1)

# Use the same unrolled sources and stream limits as the price. A
# receipt is not a new actor. Growing the contact count on a single
# projectile changes its local demand. Launching another independent
# projectile can instead grow the cast total alone.
static func _receipts(d: Dictionary) -> Dictionary:
	var graph := Graph.check(d,false,true)
	if graph.has("code"): return {}
	var budget := Budget.new()
	if not budget.analyze(d,graph,false).is_empty(): return {}
	return budget.delivery.receipt_limits

static func _fund(old: Dictionary, d: Dictionary) -> bool:
	var prior := _supply(old)
	var incoming := _receipts(old) if d.rules.any(func(r):return r.source<0) else {}
	# Each receipt edge can need one local pass and one global pass.
	for depth in d.rules.size()+incoming.size()+1:
		var now := _supply(d)
		var supply := _receipts(d) if not incoming.is_empty() else {}
		var changed := false
		for i in d.rules.size():
			var r: Dictionary = d.rules[i]
			var prev: Dictionary = old.rules[i]
			if r.source<0:
				# Preserve a deliberately narrower cap independently on
				# each axis. Recompute after local growth, before charging
				# the newly reachable targets to this and later rules.
				if not incoming.has(i+1): continue
				if not supply.has(i+1): return false
				var before: Vector2i = incoming[i+1]
				var after: Vector2i = supply[i+1]
				if before.x>0 and prev.each>=before.x and after.x>r.each:
					if after.x>32: return false
					r.each = after.x
					changed = true
				if before.y>0 and prev.quota>=before.y and after.y>r.quota:
					if after.y>64: return false
					r.quota = after.y
					changed = true
				continue
			var was := _room(prev,prior)
			var wanted := _room(r,now)
			if wanted<=was or not was: continue
			var grant := C.ceil_div(mini(was,prev.quota)*wanted,was)
			if grant>64: return false
			if r.quota<grant:
				r.quota = grant
				changed = true
		if not changed: return true
	# Cyclic amplification cannot be priced as a finite extra opportunity.
	return false

static func apply(d: Dictionary, change: Dictionary, looks: Array) -> bool:
	if change.size()!=2 or not change.get("id") is int or not change.get("field") is String: return false
	var field: String = change.field
	var table := part(field)
	if table=="" or change.id<1 or change.id>d[table].size(): return false
	var ids := Choices.matching(looks,field,change.id,table)
	if ids.is_empty(): return false
	var previous := d.duplicate(true) if field in EXTRA else {}
	for id in ids:
		if field not in fields(d,table,id): return false
		var v: Dictionary = d[table][id-1]
		match table:
			"rules":
				if not _rule(d,v,field): return false
			"payloads":
				if not _packet(d,v,field): return false
			"bodies":
				if not _body(d,v,id,field): return false
	return previous.is_empty() or _fund(previous,d)

# Resolve the actual carrier and gameplay branch, including payloads whose
# source is a previous hit. The same binding drives hand variety and labels.
static func _owner(d: Dictionary, handle: int) -> Dictionary:
	var owner := {"body":0,"rule":0,"slot":0}
	var seen := {}
	while handle and not seen.has(handle):
		seen[handle] = true
		var parent := 0
		for i in d.rules.size():
			var r: Dictionary = d.rules[i]
			if r.actions.any(func(a):return a.get("body",-a.get("payload",0))==handle):
				parent = r.source
				owner.slot = r.get("branch",{}).get("slot",0)
				if not owner.rule: owner.rule = i+1
				break
		if handle>0:
			owner.body = handle
			break
		handle = parent
	return owner

static func binding(s: Dictionary, change: Dictionary) -> Dictionary:
	var d: Dictionary = s.effective
	var id: int = change.id
	var kind := part(change.field)
	var role := {"body":0,"rule":0,"slot":0}
	match kind:
		"rules":
			var r: Dictionary = d.rules[id-1]
			role = _owner(d,r.source)
			role.rule = id
			role.slot = r.get("branch",{}).get("slot",0)
		"payloads": role = _owner(d,-id)
		"bodies": role = _owner(d,id)
	if s.choice.get("mode")=="cycle_looks": role.slot = 0
	role.part = kind
	return role
