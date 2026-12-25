extends RefCounted
## All handles are draft-local. Source 0 is this cast, positive IDs are
## body types and negative IDs are receipts from the corresponding payload.
const C := preload("res://scripts/spells/SpellContract.gd")
const BODY_EVENTS := ["spawn", "timer", "distance", "contact", "enter", "stay", "exit", "cross",
	"phase", "turn", "return", "release", "transfer", "arrival", "expire", "arena_death",
	"arena_birth", "coverage", "catch", "threshold"]
const VICTIM_EVENTS := ["hit", "tick", "death", "contact", "enter", "stay", "exit", "cross",
	"arena_death", "arena_birth", "coverage", "release", "threshold"]

static func named(items: Array, kind: String) -> Dictionary:
	for item in items:
		if item.kind == kind: return item
	return {}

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
	if s.kind == "annulus" and s.start == s.end: return "BAND_MOTION"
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
	if kinds.has("stun") and kinds.has("hold"): return "HARD_CONTROL_CONFLICT"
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

static func _producer(r: Dictionary, d: Dictionary) -> String:
	if r.source in [0, 100]:
		if not r.event in ["cast", "timer", "threshold"]: return "ROOT_EVENT"
	elif r.source > 0:
		if r.source > d.bodies.size() or not r.event in BODY_EVENTS: return "BODY_EVENT"
		var b: Dictionary = d.bodies[r.source - 1]
		var mode: String = b.get("path", {}).get("kind", "")
		if r.event == "transfer" and b.kind != "shot": return "SHOT_ONLY"
		if r.event == "cross" and b.kind != "link" and b.get("shape", {}).get("kind") != "annulus":
			return "CROSS_SHAPE"
		if r.event in ["turn", "return"] and mode not in ["return", "sortie", "seek", "rebound", "line"]: return "NO_RETURN"
		if r.event == "release" and b.kind != "actor": return "NO_CARRIER"
		if r.event in ["arena_birth", "arena_death", "catch", "coverage"] and not b.has("shape"):
			return "SENSOR_REQUIRED"
		if r.event == "timer" and r.at + (r.repeat - 1)*r.gap > b.life: return "TIMER_LIFE"
	else:
		if -r.source > d.payloads.size() or not r.event in ["hit", "death", "threshold", "tick"]:
			return "RECEIPT_EVENT"
		var list: Array = d.payloads[-r.source - 1].effects
		if r.event == "death" and named(list, "damage").is_empty() and named(list, "burn").is_empty():
			return "NO_DAMAGE"
		if r.event == "tick" and named(list, "burn").is_empty(): return "NO_TICK"
		if r.event == "threshold" and named(list, "streak").is_empty() and named(list, "consume").is_empty():
			return "NO_THRESHOLD"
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
	if r.select.kind == "subject" and r.event not in VICTIM_EVENTS: return "NO_SUBJECT"
	if r.select.kind == "subject" and r.event in ["death", "arena_death"]: return "DEAD_SUBJECT"
	if r.select.kind == "near" and r.select.order == "nonadjacent" and r.select.body == 0: return "LINK_DOMAIN"
	for test in r.tests:
		if test.kind == "mark" and not _channel(d, test.channel, "mark"): return "MARK"
		if test.kind == "amount" and not _channel(d, test.channel, "count"): return "COUNT"
		if test.kind == "leg" and r.event not in ["contact", "hit", "enter", "cross"]: return "LEG"
		if test.kind == "generation" and r.delay == 0: return "FEEDBACK_DELAY"
		if test.kind == "credit" and r.event != "arena_death": return "CREDIT"
	return ""

static func _action(a: Dictionary, r: Dictionary, d: Dictionary, i: int) -> String:
	for key in ["a", "b", "at", "ref", "origin"]:
		if not a.has(key): continue
		var ref: String = a[key]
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
		if a.kind == "create":
			if a.spread and (a.spread < 5 or a.count < 2): return "FAN"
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
		"transfer":
			if r.source <= 0 or r.source > d.bodies.size() or r.event != "contact" or d.bodies[r.source-1].kind != "shot" or r.delay or r.repeat > 1:
				return "TRANSIT"
		"depart":
			if r.event != "return" or r.delay == 0 or r.each > 3: return "TRIPS"
		"turn":
			if r.source <= 0 or r.event not in ["contact", "timer", "threshold"]: return "TURN"
		"anchor":
			if r.source <= 0 or a.frame == "source": return "ANCHOR_CYCLE"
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
		for j in r.actions.size():
			var a: Dictionary = r.actions[j]
			error = _action(a, r, d, j)
			if error != "": return {"code": error, "rule": i+1, "action": j+1}
			if a.has("body"): made[a.body] = true
			if a.has("payload"): made[-a.payload] = true
		if not children.has(r.source): children[r.source] = {}
		if not children[r.source].has(r.event): children[r.source][r.event] = []
		children[r.source][r.event].append(i+1)
	var open := []
	for i in d.bodies.size():
		if not made.has(i+1): open.append("body_%d" % (i+1))
		var path: Dictionary = d.bodies[i].get("path", {})
		if path.get("kind") == "playback" and chart.get(path.track) != d.bodies[i].life: open.append("track")
	for i in d.payloads.size():
		if not made.has(-i-1): open.append("payload_%d" % (i+1))
	if used.size() != d.drawings.size(): open.append("art")
	if not children.has(0): open.append("root")
	if d.payloads.is_empty() and d.rules.all(func(r): return r.event != "catch"): open.append("effect")
	if final and not open.is_empty(): return {"code": "INCOMPLETE", "open": open}
	return {"children": children, "open": open, "tracks": chart}
