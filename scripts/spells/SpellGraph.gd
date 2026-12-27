extends RefCounted
const Options := preload("res://scripts/spells/SpellOptions.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
## All handles are draft-local. Source 0 is this cast, positive IDs are
## body types and negative IDs are receipts from the corresponding payload.
const C := preload("res://scripts/spells/SpellContract.gd")
const BODY_EVENTS := ["spawn", "timer", "distance", "contact", "enter", "stay", "exit", "cross",
	"phase", "turn", "return", "release", "transfer", "arrival", "expire", "arena_death",
	"arena_birth", "coverage", "catch", "threshold"] + Options.EXTRA_EVENTS
const VICTIM_EVENTS := ["hit", "tick", "death", "slam", "contact", "enter", "stay", "exit", "cross",
	"alarm", "surrounded", "lap", "arena_death", "arena_birth", "coverage", "release", "threshold"]

static func named(items: Array, kind: String) -> Dictionary:
	for item in items:
		if item.kind == kind: return item
	return {}

# Amount before overkill and any division among neighbors. A packet
# with a consume requirement never pays without spending the full amount.
static func direct_units(p: Dictionary) -> int:
	return C.damage_units(named(p.effects,"damage").get("amount",0),p.scale,p.extra,
		named(p.effects,"consume").get("amount",0))

static func _channel(d: Dictionary, id: int, kind: String) -> bool:
	return id > 0 and id <= d.channels.size() and d.channels[id - 1].type == kind

static func _body(b: Dictionary, d: Dictionary) -> String:
	if b.art > d.drawings.size(): return "DRAWING"
	if b.kind in ["point", "link"]:
		if b.get("relation") == "pair" and b.degree != 1: return "PAIR_DEGREE"
		return ""
	var m: Dictionary = b.path
	var s: Dictionary = b.shape
	if (b.kind == "blade") != (s.kind == "sector"): return "SECTOR_BODY"
	if (s.kind == "sector") != (m.kind in ["swing", "thrust"]): return "SECTOR_PATH"
	if s.kind == "sector" and s.windup + s.active + s.recovery != b.life: return "SWEEP_TIME"
	if s.kind == "annulus" and s.start == s.end and not b.get("band",false): return "BAND_MOTION"
	if m.kind == "playback" and b.track: return "RECORD_REPLAY"
	if m.kind == "return" and m.age >= b.life: return "TURN_AGE"
	if m.kind == "rebound" and m.turn > 0 and m.turn < 30: return "TURN_RATE"
	if m.kind in ["spiral", "orbit"]:
		if absi(m.angular) < 30: return "ANGULAR"
		if m.get("approach", 0) > 0 and m.approach < 30: return "APPROACH"
		var radius: int = m.radius + C.ceil_div(m.get("growth", 0) * b.life, 60)
		if radius > 480 or radius * (1.0 - cos(deg_to_rad(absf(m.angular) / 480))) > 1.0:
			return "CURVE_LIMIT"
	return ""

static func _payload(p: Dictionary, d: Dictionary, final: bool, upgraded: bool) -> String:
	var kinds := {}
	var spend := 0
	for e in p.effects:
		if kinds.has(e.kind): return "DUPLICATE_EFFECT"
		kinds[e.kind] = true
		if e.kind == "slow" and not upgraded and e.amount % 5 != 0: return "SLOW_GRID"
		if e.kind == "consume": spend += e.amount
		if final and e.has("channel"):
			var expected: String = {"burn": "status", "mark": "mark", "streak": "streak", "consume": "mark"}[e.kind]
			if not _channel(d, e.channel, expected): return "CHANNEL"
			var slot: Dictionary = d.channels[e.channel-1]
			if e.get("amount", 0) > slot.cap and e.kind != "burn": return "STACK_LIMIT"
			if e.kind == "streak" and e.threshold > slot.cap: return "STREAK_CAP"
			if e.kind == "burn" and slot.life <= e.ticks * e.interval: return "SHORT_STATUS"
	if ["stun","hold","fear","panic","charm","shrink","transfigure"].filter(func(k):return kinds.has(k)).size()>1:
		return "HARD_CONTROL_CONFLICT"
	if kinds.has("push") and kinds.has("pull"): return "IMPULSE_CONFLICT"
	if (p.recipient == "owner") != kinds.has("heal") or (kinds.has("heal") and kinds.size() != 1):
		return "RECOVERY_ONLY"
	if p.share > 0:
		if not p.neighbors or not p.group: return "SHARING_GROUP"
	elif p.group or p.neighbors: return "UNUSED_GROUP"
	if (p.leech > 0) != (p.bank > 0): return "BANK_REQUIRED"
	if final and p.bank and not _channel(d, p.bank, "bank"): return "BANK_CHANNEL"
	if p.extra and not spend: return "SPEND_REQUIRED"
	if p.scale + p.extra * spend > 150: return "SCALE"
	if not kinds.has("damage") and (p.scale != 100 or p.extra or p.share or p.leech): return "NO_DIRECT_DAMAGE"
	return ""

static func _unconditional_cast(r: Dictionary) -> bool:
	return (r.source==0 and r.event=="cast" and not r.has("branch") and not r.has("condition") and
		r.tests.is_empty() and r.select.kind=="self" and r.actions.any(func(a):return a.kind=="create"))

static func _producer(r: Dictionary, d: Dictionary) -> String:
	if (r.event=="meet")!=r.has("peer"): return "MEETING_PAIR"
	if Choices.STEPS.has(r.get("condition","")) and (r.source!=0 or r.event!="cast" or r.delay>0 or r.repeat!=1):
		return "STEP_TRIGGER"
	if r.event=="cast" and Choices.PERIOD.has(r.get("condition","")):
		# An additional launch can share the original cast ordinal. A
		# periodic branch alone would never consume its first cooldown.
		if r.source!=0 or r.has("branch") or not d.rules.any(_unconditional_cast): return "CAST_INTERVAL"
	if r.has("hit_number") and (r.event!="hit" or r.source>=0): return "HIT_COUNTER"
	if r.has("one_in") and (r.event!="hit" or r.source>=0 or r.has("hit_number") or r.repeat!=1 or
			r.select.kind!="self" or r.actions.size()!=1 or r.actions[0].kind!="create"):
		return "HIT_CHANCE"
	if r.source in [0, 100]:
		if not r.event in ["cast", "timer", "threshold"]: return "ROOT_EVENT"
	elif r.source > 0:
		if r.source > d.bodies.size() or not r.event in BODY_EVENTS: return "BODY_EVENT"
		var b: Dictionary = d.bodies[r.source - 1]
		var mode: String = b.get("path", {}).get("kind", "")
		if r.event in ["alarm","surrounded"] and (b.kind not in ["zone","actor"] or b.get("shape",{}).get("kind")!="disk" or r.each!=1 or r.repeat!=1 or r.select.kind!="self"):
			return "ALARM_SENSOR"
		if r.event=="meet":
			if r.peer>d.bodies.size() or r.peer==r.source or r.repeat!=1 or r.each!=1 or r.select.kind!="self": return "MEETING_PAIR"
			var other: Dictionary = d.bodies[r.peer-1]
			for obj in [b,other]:
				if obj.get("shape",{}).get("kind")!="disk" or obj.has("flight") or obj.has("steps") or obj.has("walls") or obj.has("ramp") or obj.path.kind not in ["line","fixed","seek","follow"]:
					return "MEETING_DISK"
			if b.path.kind=="fixed" and other.path.kind=="fixed": return "MEETING_MOTION"
		if r.event=="visited" and (not b.has("visits") or r.each>b.visits or r.repeat!=1): return "VISIT_PARENT"
		if r.event=="reclaim" and (not b.has("recoverable") or r.delay or r.repeat!=1): return "RECLAIM_TIME"
		if r.event=="lap":
			if mode!="orbit" or b.has("curve") or r.repeat!=1 or r.each!=1: return "NO_LAP"
			# Reserve time for the full selection radius before the turn.
			# A moving or lost foe still cannot grant a partial circuit.
			var reach := C.TARGET_RADIUS
			if b.path.approach:
				for producer in d.rules:
					if producer.actions.any(func(a):return a.get("body")==r.source and a.get("count",1)>1):
						reach += b.path.radius
						break
			var travel := C.ceil_div(reach*60,b.path.approach) if b.path.approach else 0
			if (b.life-travel)*absi(b.path.angular)<21600: return "NO_LAP"
		if r.event=="land" and not b.has("flight"): return "NO_FLIGHT"
		if r.event=="wall" and not b.has("walls"): return "NO_WALL"
		if r.event=="slam": return "RECEIPT_EVENT"
		if r.event=="absorb" and b.get("utility",{}).get("kind") not in ["barrier","refill_barrier","guard_helper"]: return "NO_BARRIER"
		if r.event=="blocked" and b.get("utility",{}).get("kind") not in Options.Utility.DRIVES: return "NO_DASH"
		if r.event=="destroyed" and not b.has("vitality"): return "NO_HEALTH"
		if r.event == "transfer" and b.kind != "shot": return "SHOT_ONLY"
		if b.kind == "point" and r.event in ["contact","enter","stay","exit","distance"]: return "SENSOR_REQUIRED"
		if b.kind == "blade" and r.event in ["enter","stay","exit","coverage","catch","arena_birth","arena_death"]:
			return "SECTOR_EVENT"
		if r.event == "distance" and b.kind == "link": return "PATH_REQUIRED"
		if r.event == "cross" and b.kind != "link" and b.get("shape", {}).get("kind") != "annulus":
			return "CROSS_SHAPE"
		if r.event in ["turn", "return"] and mode not in ["return", "sortie", "seek", "rebound", "line"]: return "NO_RETURN"
		if r.event == "release" and b.kind != "actor": return "NO_CARRIER"
		if r.event in ["arena_birth", "arena_death", "catch", "coverage"] and not b.has("shape"):
			return "SENSOR_REQUIRED"
		if r.event in ["timer","spawn"] and r.at + r.delay + (r.repeat - 1)*r.gap > b.life: return "TIMER_LIFE"
		if r.event not in ["expire","destroyed","arrival","contact","release","transfer"] and r.delay>b.life:
			return "TIMER_LIFE"
	else:
		if -r.source > d.payloads.size() or not r.event in ["hit", "death", "threshold", "tick","slam"]:
			return "RECEIPT_EVENT"
		var list: Array = d.payloads[-r.source - 1].effects
		if r.event=="slam" and named(list,"push").is_empty() and named(list,"pull").is_empty(): return "NO_FORCE"
		if r.event == "death" and named(list, "damage").is_empty() and named(list, "burn").is_empty():
			return "NO_DAMAGE"
		if r.event == "tick" and named(list, "burn").is_empty(): return "NO_TICK"
		if r.event == "threshold" and named(list, "streak").is_empty() and named(list, "consume").is_empty():
			return "NO_THRESHOLD"
	if r.event == "threshold" and r.source >= 0:
		var count := named(r.tests, "amount")
		var spent := named(r.actions, "consume")
		if count.is_empty() or spent.is_empty() or spent.channel != count.channel or spent.amount != count.min:
			return "THRESHOLD_SPEND"
	if r.event == "timer":
		if r.at == 0: return "TIMER_AGE"
	elif r.event == "distance":
		if r.at < 8 or r.at > 160: return "DISTANCE_STEP"
	elif r.at != 0: return "UNUSED_AGE"
	if r.repeat == 1 and r.gap or r.repeat > 1 and r.gap < 6: return "GAP"
	if r.policy == "interval":
		if r.rehit < 6: return "REHIT"
	elif r.rehit: return "UNUSED_REHIT"
	if r.event == "coverage" and named(r.tests, "coverage").is_empty(): return "COVERAGE_COUNT"
	if r.event == "catch":
		if named(r.tests, "shot").is_empty() or r.select.kind != "self" or r.repeat > 1 or r.delay:
			return "SHOT_CLAIM"
	if r.select.get("body", 0) > d.bodies.size(): return "SELECT_TYPE"
	if r.select.kind == "stored" and not _channel(d, r.select.channel, "handle"): return "STORED"
	if r.select.kind=="connected":
		if r.source in [0,100] or not d.bodies.any(func(b):return b.kind=="link" and b.group==r.select.group):
			return "LINK_ORIGIN"
		# Edges cannot be endpoints. A sensor on a link may still select
		# from the foe that touched or crossed it.
		if r.source>0 and d.bodies[r.source-1].kind=="link" and r.event not in VICTIM_EVENTS:
			return "LINK_ORIGIN"
	if r.select.kind == "subject" and r.event not in VICTIM_EVENTS: return "NO_SUBJECT"
	if r.select.kind == "subject" and r.event in ["death", "arena_death"]: return "DEAD_SUBJECT"
	if r.select.kind == "near" and r.select.order == "nonadjacent" and r.select.body == 0: return "LINK_DOMAIN"
	for test in r.tests:
		if test.kind == "mark" and not _channel(d, test.channel, "mark"): return "MARK"
		if test.kind == "amount" and not _channel(d, test.channel, "count"): return "COUNT"
		if test.kind in ["mark","amount"] and test.min > d.channels[test.channel-1].cap: return "COUNT_CAP"
		if test.kind == "shot" and r.event != "catch": return "SHOT_CLAIM"
		if test.kind == "coverage" and r.event != "coverage": return "COVERAGE_COUNT"
		if test.kind == "exists" and test.ref.begins_with("slot") and not _channel(d,int(test.ref.right(1)),"handle"):
			return "HANDLE"
		if test.kind == "leg" and r.event not in ["contact", "hit", "enter", "cross"]: return "LEG"
		if test.kind == "generation" and r.delay == 0: return "FEEDBACK_DELAY"
		if test.kind == "credit" and r.event != "arena_death": return "CREDIT"
	return ""

const LIVE_SOURCE := ["settle", "turn", "depart", "anchor", "transfer"]
const REFS := ["a", "b", "at", "ref", "origin", "frame"]

static func _alias(r: Dictionary, ref: String) -> String:
	if ref == "target":
		if r.select.kind == "self": return "source"
		if r.select.kind in ["subject","parent","owner","carried"]: return r.select.kind
		if r.select.kind == "stored": return "slot%d" % r.select.channel
	return ref

static func _action(a: Dictionary, r: Dictionary, d: Dictionary, i: int, retired: Dictionary) -> String:
	if a.kind in LIVE_SOURCE and retired.has("source"): return "RETIRED_REFERENCE"
	if r.source>0 and r.source<=d.bodies.size() and d.bodies[r.source-1].has("home"):
		if a.kind in ["depart","turn"]: return "RETURN_PATH"
		if d.bodies[r.source-1].home.destination=="launch" and (a.kind=="settle" or (a.kind=="apply" and r.select.kind=="owner")):
			return "RETURN_BANK"
	if (a.kind == "travel" or a.get("heading") == "toward") and retired.has(_alias(r,"target")):
		return "RETIRED_REFERENCE"
	for key in REFS:
		if not a.has(key): continue
		var ref: String = a[key]
		if retired.has(_alias(r,ref)): return "RETIRED_REFERENCE"
		if ref.begins_with("out"):
			var n := int(ref.right(1))
			if n > i or r.actions[n - 1].kind not in ["create", "link", "convert"]:
				return "OUTPUT_ORDER"
		if ref.begins_with("slot"):
			var slot := int(ref.right(1))
			if slot > d.channels.size() or d.channels[slot - 1].type not in ["handle", "point"]: return "HANDLE"
	if a.has("body"):
		if a.body > d.bodies.size(): return "BODY"
		var b: Dictionary = d.bodies[a.body - 1]
		if (a.kind == "link") != (b.kind == "link"): return "LINK_BODY"
		if a.kind == "link" and a.a == a.b: return "SELF_LINK"
		var placement := Options.Geometry.action(b,a)
		if placement!="": return placement
		if b.has("axis_site") and (r.event!="cast" or r.source not in [0,100] or r.delay or r.repeat!=1 or r.quota!=1 or
				r.select.kind!="self" or r.actions.size()!=1): return "SITE_FRAME"
		if b.has("recipient"):
			if a.kind!="create" or r.event not in ["contact","hit","slam","release","alarm","surrounded","lap"]: return "FOLLOWUP_TARGET"
			if a.exclude!=(b.recipient=="another_foe") or (a.exclude and a.frame=="subject"): return "FOLLOWUP_FRAME"
		if a.kind == "create":
			if b.get("ramp",{}).get("stat")=="reach" and \
					(a.count!=1 or r.source not in [0,100] or r.event!="cast" or r.repeat!=1 or r.quota!=1 or r.delay):
				return "STREAK_SINGLE"
			if a.spread and (a.spread < 5 or a.count < 2): return "FAN"
			if b.get("utility",{}).get("kind")=="veil" and (a.frame not in ["world","owner"] or a.offset>b.shape.radius or a.count!=1):
				return "VEIL_FORM"
			if b.has("walls") and a.frame!="world": return "WALL_FRAME"
			if b.get("only_victim",false) and a.frame not in ["subject","target"]: return "VICTIM_LOCK"
			if a.frame in ["target", "subject"] and r.event in ["death", "arena_death"] and r.select.kind == "self":
				return "DEAD_ANCHOR"
			if a.frame == "subject" and r.event not in VICTIM_EVENTS: return "NO_SUBJECT"
			if a.frame == "source" and r.source == 0: return "NO_LIVE_SOURCE"
		if a.kind == "convert" and (r.event not in ["arena_death", "death"] or b.kind != "actor"):
			return "NEED_DEFEAT"
	match a.kind:
		"apply":
			if a.payload > d.payloads.size(): return "PAYLOAD"
			var p: Dictionary = d.payloads[a.payload - 1]
			if p.recipient == "owner":
				if r.event != "return" or r.select.kind != "owner" or r.repeat > 1: return "RECOVERY_ON_RETURN"
			elif r.select.kind not in ["subject", "near", "stored", "connected", "endpoints", "carried"] or r.select.get("body", 0) != 0:
				return "ENEMY_RECIPIENT"
			if not named(p.effects, "hold").is_empty():
				if r.source <= 0 or r.source > d.bodies.size() or d.bodies[r.source-1].kind != "actor" or r.delay > 0 or r.repeat > 1:
					return "HOLD_CARRIER"
		"add", "consume":
			if not _channel(d, a.channel, "count"): return "COUNT"
			if a.amount > d.channels[a.channel-1].cap: return "COUNT_CAP"
		"settle":
			if r.event != "return" or not _channel(d, a.channel, "bank"): return "BANK_RETURN"
		"store":
			if not _channel(d, a.channel, "handle") and not _channel(d, a.channel, "point"): return "HANDLE"
		"travel":
			if r.select.kind not in ["members", "self", "near"]: return "NEED_SEED"
			var seed: int = r.select.get("body",r.source)
			if seed <= 0 or seed > d.bodies.size(): return "NEED_SEED"
			if d.bodies[seed-1].get("group",a.group) != a.group: return "SEED_GROUP"
		"transfer":
			if r.source <= 0 or r.source > d.bodies.size() or r.event != "contact" or d.bodies[r.source-1].kind != "shot" or r.delay or r.repeat > 1:
				return "TRANSIT"
		"depart":
			if r.event != "return" or r.delay == 0 or r.each > 3: return "TRIPS"
		"turn":
			if r.source <= 0 or r.source > d.bodies.size() or r.event not in ["contact", "timer", "threshold"]: return "TURN"
			if not d.bodies[r.source-1].get("path",{}).has("speed"): return "TURN"
		"anchor":
			if r.source <= 0 or r.source > d.bodies.size() or a.frame == "source": return "ANCHOR_CYCLE"
	return ""

static func check(d: Dictionary, final: bool, upgraded: bool) -> Dictionary:
	var children := {}
	var used := {}
	var made := {}
	var chart := {}
	for i in d.channels.size():
		var c: Dictionary = d.channels[i]
		if c.type in ["mark", "streak", "status"] and c.scope != "victim": return {"code": "VICTIM_SCOPE"}
		if c.type == "mark" and (c.cap > 5 or c.life < 6 or c.life > 240): return {"code": "MARK_LIMIT"}
		if c.type in ["streak", "count"] and c.cap > 16: return {"code": "COUNT_LIMIT"}
		if c.type == "bank" and c.scope != "instance": return {"code": "BANK_SCOPE"}
	for i in d.bodies.size():
		var b: Dictionary = d.bodies[i]
		var error := _body(b, d)
		if error != "": return {"code": error, "body": i+1}
		used[b.art] = true
		if b.get("track", 0):
			if chart.has(b.track): return {"code": "TRACK_OWNER"}
			chart[b.track] = b.life
	for i in d.payloads.size():
		var error := _payload(d.payloads[i], d, final, upgraded)
		if error != "": return {"code": error, "payload": i+1}
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		var error := _producer(r, d)
		if error != "": return {"code": error, "rule": i+1}
		var retired := {}
		for j in r.actions.size():
			var a: Dictionary = r.actions[j]
			error = _action(a, r, d, j, retired)
			if error != "": return {"code": error, "rule": i+1, "action": j+1}
			if a.kind == "retire": retired[_alias(r,a.ref)] = true
			if a.has("body"): made[a.body] = true
			if a.has("payload"): made[-a.payload] = true
		if not children.has(r.source): children[r.source] = {}
		if not children[r.source].has(r.event): children[r.source][r.event] = []
		children[r.source][r.event].append(i+1)
	var open := []
	for i in d.bodies.size():
		if not made.has(i+1): open.append("body_%d" % (i+1))
		var path: Dictionary = d.bodies[i].get("path", {})
		if final and d.bodies[i].has("region"):
			var listen: Dictionary = children.get(i+1,{})
			if not listen.has("contact") or listen.has("catch"):
				return {"code":"REGION","body":i+1,"hint":"A circle needs an enemy contact."}
			for rid in listen.contact:
				var rule: Dictionary = d.rules[rid-1]
				if rule.actions.any(func(a):return a.kind=="apply") and (rule.select.kind!="subject" or rule.delay or rule.repeat!=1):
					return {"code":"REGION","body":i+1,"hint":"Pay the enemy on this side of the boundary immediately."}
		if final and d.bodies[i].has("push_direction"):
			var can_push := false
			for rule in children.get(i+1,{}).get("contact",[]):
				for a in d.rules[rule-1].actions:
					if a.kind=="apply" and not named(d.payloads[a.payload-1].effects,"push").is_empty(): can_push = true
			if not can_push: return {"code":"FORCE_AXIS","body":i+1}
		if final and children.get(i+1,{}).has("miss"):
			var paid := false
			for rule in children[i+1].get("contact",[]):
				if d.rules[rule-1].actions.any(func(a):return a.kind=="apply"): paid = true
			if not paid: return {"code":"NO_STRIKE","body":i+1}
		if final and d.bodies[i].has("ramp"):
			var ramp: Dictionary = d.bodies[i].ramp
			var catcher: bool = children.get(i+1,{}).has("catch")
			var impact := false
			for rule in children.get(i+1,{}).get("contact",[]):
				if d.rules[rule-1].actions.any(func(a):return a.kind=="apply"): impact = true
			if (ramp.on in ["hit","hit_streak"] and not impact) or (ramp.on in ["catch","block"] and not catcher):
				return {"code":"RAMP_EVENT","body":i+1,"hint":"Use hit with contact effects or catch with intercept on the same form."}
			if ramp.stat=="radius" and not catcher and not impact:
				return {"code":"UNUSED_RADIUS","body":i+1,"hint":"Use touch, repeat or intercept so the larger field has a consequence."}
		if path.get("kind") == "playback" and chart.get(path.track) != d.bodies[i].life: open.append("track")
	for i in d.payloads.size():
		if not made.has(-i-1): open.append("payload_%d" % (i+1))
	if used.size() != d.drawings.size(): open.append("art")
	if not children.has(0): open.append("root")
	if d.payloads.is_empty() and d.rules.all(func(r): return r.event != "catch") and \
			d.bodies.all(func(b):return not b.has("utility") and not b.has("vitality")): open.append("effect")
	if final and not open.is_empty(): return {"code": "INCOMPLETE", "open": open}
	if final:
		var obligations := _payoffs(d)
		if not obligations.is_empty(): return obligations
		var dependency := _validate_emissions(d,children)
		if not dependency.is_empty(): return dependency
	var choice := Choices.inspect(d,final)
	if choice.has("code"): return choice
	return {"children": children, "open": open, "tracks": chart, "choice":choice}

# A receipt inherits its emitting body. Follow the finite producer graph
# back to physical instances before matching bank deposits with returns.
static func _carriers(d: Dictionary, source: int) -> Array:
	var found := {}
	var visited := {}
	var todo := [source]
	while not todo.is_empty():
		var id: int = todo.pop_back()
		if visited.has(id): continue
		visited[id] = true
		if id>=0:
			found[id] = true
			continue
		for r in d.rules:
			for a in r.actions:
				if a.get("payload",0)==-id: todo.append(r.source)
	return found.keys()

static func _payoffs(d: Dictionary) -> Dictionary:
	for i in d.bodies.size():
		if d.bodies[i].get("utility",{}).get("kind") not in ["mend","guard_helper"]: continue
		if not range(d.bodies.size()).any(func(j):return j!=i and d.bodies[j].has("vitality")):
			return {"code":"NO_PATIENT","body":i+1,"hint":"Include a separate companion with vitality in this spell. Support cannot target its own source."}
	var deposits := {}
	var settlements := {}
	var practical: bool = d.bodies.any(func(b):return b.has("utility") or b.has("vitality"))
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		if r.event=="catch": practical = true
		for a in r.actions:
			if a.kind=="settle": settlements[Vector2i(r.source,a.channel)] = i+1
			if a.kind!="apply": continue
			var packet: Dictionary = d.payloads[a.payload-1]
			if packet.effects.any(func(e):return e.kind not in ["mark","consume","streak"]): practical = true
			if not packet.leech: continue
			for body in _carriers(d,r.source):
				deposits[Vector2i(body,packet.bank)] = i+1
	for pair in deposits:
		if not settlements.has(pair): return {"code":"BANK_SETTLEMENT","rule":deposits[pair],"channel":pair.y}
	for pair in settlements:
		if not deposits.has(pair): return {"code":"BANK_DEPOSIT","rule":settlements[pair],"channel":pair.y}
	if not practical: return {"code":"NO_PAYOFF"}
	return {}

# A traversal stays in the segment graph or the endpoint graph. Other
# compatible types can receive an arrival even when they are not the seed.
static func arrival_types(d: Dictionary, r: Dictionary, action: Dictionary) -> Array:
	var seed: int = r.select.get("body", r.source)
	var types := [seed]
	if action.visits == 1 or action.hops == 0: return types
	var segments: bool = d.bodies[seed-1].kind == "link"
	for i in d.bodies.size():
		var b: Dictionary = d.bodies[i]
		if i+1 == seed or (b.kind == "link") != segments: continue
		if segments and b.group != action.group: continue
		types.append(i+1)
	return types

# The resource proof covers all potential movement and timer events. These
# additional edges capture synchronous reactions that have no clock of their
# own, e.g. a count threshold reached by an interception and the phase it sets.
static func _causes(d: Dictionary, r: Dictionary, a: Dictionary, listeners: Dictionary) -> Array:
	var targets := []
	match a.kind:
		"create","convert","link":
			var b: Dictionary = d.bodies[a.body-1]
			for event in listeners.get(a.body,{}):
				if event in ["phase","transfer","arrival","release","threshold"]: continue
				if event in ["return","turn"] and not Options.returns(b): continue
				targets.append([a.body,event,event=="spawn"])
		"apply":
			var p: Dictionary = d.payloads[a.payload-1]
			for event in listeners.get(-a.payload,{}):
				targets.append([-a.payload,event,event!="tick"])
			if not named(p.effects,"hold").is_empty(): targets.append([r.source,"release",false])
			if not named(p.effects,"damage").is_empty() or not named(p.effects,"burn").is_empty():
				# A lethal packet may be observed by another live arena listener.
				for rule in d.rules:
					if rule.event=="arena_death" and named(rule.tests,"credit").get("value","any")!="gun":
						targets.append([rule.source,"arena_death",true])
		"turn":
			targets.append([r.source,"turn",true])
			targets.append([r.source,"return",false])
		"transfer": targets.append([r.source,"transfer",true])
		"travel":
			for type in arrival_types(d,r,a): targets.append([type,"arrival",true])
		"add": targets.append([r.source,"threshold",true])
		"phase":
			var kind := 0
			if a.ref == "source" or a.ref == "target" and r.select.kind == "self":
				kind = r.source
			elif a.ref == "target": kind = r.select.get("body",0)
			elif a.ref.begins_with("out"): kind = r.actions[int(a.ref.right(1))-1].body
			# A stored reference can name different types over its lifetime.
			for type in listeners:
				if type>0 and type!=100 and (kind<=0 or type==kind):
					targets.append([type,"phase",true])
	return targets

static func _cyclic(id: int, edges: Dictionary, active: Dictionary, done: Dictionary) -> bool:
	if active.has(id): return true
	if done.has(id): return false
	active[id] = true
	for other in edges[id]:
		if _cyclic(other,edges,active,done): return true
	active.erase(id)
	done[id] = true
	return false

static func _validate_emissions(d: Dictionary, listeners: Dictionary) -> Dictionary:
	var edges := {}
	var sources := {}
	var reachable := {}
	var paired := {}
	for b in d.bodies:
		if b.get("relation")=="pair": paired[b.group] = true
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		var id: int = i+1
		edges[id] = {}
		sources[id] = {}
		if r.source in [0,100] and r.event in ["cast","timer"]: reachable[id] = true
		for a in r.actions:
			if a.kind=="transfer" and not paired.has(a.group): return {"code":"NO_GATE_PAIR","rule":id}
			for event in _causes(d,r,a,listeners):
				for child in listeners.get(event[0],{}).get(event[1],[]):
					var dest: Dictionary = d.rules[child-1]
					if a.kind=="add" and named(dest.tests,"amount").get("channel")!=a.channel: continue
					if a.kind=="phase" and named(dest.tests,"phase").get("value",a.value)!=a.value: continue
					# An arena defeat cannot conjure its own inactive listener.
					if event[1]!="arena_death" or a.kind!="apply": sources[id][child] = true
					if event[2]:
						# A source's own timed spawn may feed back only through a
						# decreasing generation edge. Other immediate reactions
						# inherit the same source, even if a delay was specified.
						var inherits: bool = a.has("body") or a.kind in ["apply","add"] and event[1]!="arena_death"
						if inherits and not named(r.tests,"generation").is_empty(): continue
						edges[id][child] = true
	var done := {}
	for id in edges:
		if _cyclic(id,edges,{},done): return {"code":"CYCLE","rule":id}
	var todo := reachable.keys()
	while not todo.is_empty():
		var source: int = todo.pop_back()
		for id in sources[source]:
			if not reachable.has(id):
				reachable[id] = true
				todo.append(id)
	for id in sources:
		if not reachable.has(id): return {"code":"NO_PRODUCER","rule":id}
	return {}
