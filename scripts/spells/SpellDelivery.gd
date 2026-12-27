extends RefCounted
## Economic reachability over the acyclic graph already unrolled by the
## horizon check. The runtime still reserves and enforces its original
## (larger) quotas. There is no probability or average-hit discount here.
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const ORDERS := ["strongest","weakest","largest","smallest"]
const SENSORS := ["contact","enter","stay","exit","cross","coverage"]
const STRIDE := 100 # > maximum rule count
var parents := {}
var _memo := {}
var _d: Dictionary
var _moved_frames := {}
var _groups := {}
var _sources := {}
var _streams := {}
var _descendants := {}
var _paid := {}
var _paid_paths := {}
var _slots := {}
const RANK := 1
const LONG := 2

func edge(token: int, trail: Array) -> void:
	if not parents.has(token): parents[token] = {}
	# Two routes may visit the same producer at different times. Charge its
	# actions once per generation, not once per route through the checker.
	if not trail.is_empty():
		var previous: int = trail.back()
		parents[token][previous] = true
		if not _descendants.has(previous): _descendants[previous] = {}
		_descendants[previous][token] = true

# A handle is a saved acquisition, not a free new selection. Flags are
# properties of a particular read, never a global property of a body or
# channel. Reads occur before commits within the same action tuple.
func _selection(id: int) -> int:
	var q: Dictionary = _d.rules[id-1].select
	if q.kind=="stored": return _slots.get(Vector2i(id,q.channel),0)
	var flags := LONG if q.get("radius",0)>300 else 0
	if q.kind=="near" and q.body==0 and q.order in ORDERS: flags |= RANK
	return flags

func _ref_flags(id: int, ref: String) -> int:
	if ref=="target": return _selection(id)
	if ref.begins_with("slot"): return _slots.get(Vector2i(id,int(ref.right(1))),0)
	return 0

static func _immediate(r: Dictionary) -> bool:
	return r.source==0 and r.event=="cast" and not r.delay and r.repeat==1

# A later unconditional read of the same area always replaces a live
# earlier handle. A guarded/narrower write may miss, so retain both origins.
static func _covers(now: Dictionary, old: Dictionary) -> bool:
	if now.has("condition") or not now.tests.is_empty() or now.actions.size()!=1: return false
	var q: Dictionary = now.select
	if q.kind=="owner": return true
	return q.kind=="near" and old.select.kind=="near" and q.body==0 and old.select.body==0 and \
		q.radius>=old.select.radius and q.order in ORDERS+["nearest"]

func _stored_acquisitions() -> void:
	var writers := {}
	var reads := {}
	for i in _d.rules.size():
		var r: Dictionary = _d.rules[i]
		if r.select.kind=="stored": reads[Vector2i(i+1,r.select.channel)] = []
		for a in r.actions:
			if a.kind=="store":
				if not writers.has(a.channel): writers[a.channel] = {}
				writers[a.channel][i+1] = a.ref
			for field in ["at","ref","a","b"]:
				var ref: String = a.get(field,"")
				if ref.begins_with("slot"): reads[Vector2i(i+1,int(ref.right(1)))] = []
	for key in reads:
		if key.y>_d.channels.size(): continue
		var r: Dictionary = _d.rules[key.x-1]
		var scope: String = _d.channels[key.y-1].scope
		for id in writers.get(key.y,{}):
			var w: Dictionary = _d.rules[id-1]
			if r.get("branch",{}).get("slot")!=w.get("branch",{}).get("slot"): continue
			if scope=="instance" and r.source!=w.source: continue
			if _immediate(r):
				# The first ordinal of a repeated write also commits now.
				if id>=key.x or w.source!=0 or w.event!="cast" or w.delay: continue
				if scope!="victim":
					for previous in reads[key].duplicate():
						if _covers(w,_d.rules[previous-1]): reads[key].erase(previous)
			reads[key].append(id)
	# A reference may itself have been forwarded through other slots.
	# Union is monotone. At most one pass per reading rule is needed.
	for pass_index in reads.size():
		var changed := false
		for key in reads:
			var flags: int = _slots.get(key,0)
			for id in reads[key]: flags |= _ref_flags(id,writers[key.y][id])
			if flags!=_slots.get(key,0):
				_slots[key] = flags
				changed = true
		if not changed: break

func _aimed(id: int, a: Dictionary, b: Dictionary) -> bool:
	if a.get("heading") in ORDERS or b.get("guidance",{}).get("order") in ORDERS: return true
	if a.get("heading")=="toward" and _selection(id)&RANK: return true
	for key in ["at","frame","a","b"]:
		if _ref_flags(id,a.get(key,""))&RANK: return true
	return false

# outN names just the first body of a multi-create action. A retirement
# in the same atomic commit precedes all spawn events and all sensors.
static func surviving(r: Dictionary, index: int) -> int:
	var copies: int = r.actions[index].get("count",1)
	var name := "out%d"%(index+1)
	for a in r.actions:
		if a.kind=="retire" and a.ref==name: return copies-1
	return copies

# Walk the unrolled graph backwards. A parent delivery that feeds two
# effects buys its acquisition once. Children pay for their own selections
# and magnitudes. A tight child quota can reduce the parent's paid uses.
func _demand(token: int) -> int:
	if _paid_paths.has(token): return _paid_paths[token]
	var r: Dictionary = _d.rules[token%STRIDE-1]
	var fired: int = _memo[token].x
	var due := 0
	for i in r.actions.size():
		var a: Dictionary = r.actions[i]
		if a.kind=="apply":
			due = fired
			break
		if not a.has("body") or not surviving(r,i): continue
		for child in _descendants.get(token,{}):
			if _d.rules[child%STRIDE-1].source==a.body: due += _demand(child)
		if due>=fired: break
	_paid_paths[token] = mini(fired,due)
	return _paid_paths[token]

func deliveries(id: int, priced: int) -> int:
	return mini(priced,_paid.get(id,0))

func long_selection(id: int) -> bool:
	return (_selection(id)&LONG)!=0

# An impact is broadcast to every listener on its body. Direct damage,
# a split and an attached effect may all be caused by that one impact.
# Share the acquisition for equivalent listener schedules. Additional
# searches and different predicates may use different contacts.
static func acquisition(seen: Dictionary, r: Dictionary, count: int, ranked: int) -> Vector2i:
	if r.select.kind not in ["subject","self"]: return Vector2i(count,ranked)
	var schedule: String = r.policy
	if r.each==1 and r.repeat==1: schedule = "first"
	elif r.policy!="event": schedule += r.select.kind
	var key := [r.source,r.event,schedule,r.tests,r.get("condition",""),r.delay,r.repeat,r.gap,r.rehit,
		r.get("hit_number",0),r.get("one_in",0)]
	var prior: Vector2i = seen.get(key,Vector2i.ZERO)
	var current := Vector2i(maxi(count,prior.x),maxi(ranked,prior.y))
	seen[key] = current
	return current-prior

# One timed status lives on (root, channel, target[, source]). Reapplying
# it refreshes expiry, never the dose counter. Discount only if the
# sensor and the recipient stay on the same foe for the entire group.
# Short-lived channels may expire and start another schedule.
func _periods(token: int, packet: int, attempts: int) -> int:
	var r: Dictionary = _d.rules[token%STRIDE-1]
	if not _groups.has(token) or not _groups[token] or _moved_frames.has(r.source): return attempts
	if r.select.kind!="subject" or r.event not in ["contact","enter","stay","exit","cross"]: return attempts
	var b: Dictionary = _d.bodies[r.source-1]
	if not b.get("only_victim",false): return attempts
	var burn := Graph.named(_d.payloads[packet-1].effects,"burn")
	if burn.is_empty() or burn.channel>_d.channels.size(): return attempts
	var channel: Dictionary = _d.channels[burn.channel-1]
	if channel.type!="status" or channel.loss!="time": return attempts
	var clocks: int = _sources[token] if channel.stack=="source" else _groups[token]
	var window: int = b.life+1+(r.repeat-1)*r.gap
	@warning_ignore("integer_division")
	return mini(attempts,clocks*(1+(window-1)/channel.life))

func streams(id: int, packet: int, attempts: int) -> int:
	return mini(attempts,_streams.get(Vector2i(id,packet),attempts))

# Vector components count total deliveries and the subset using ranked aim.
# Selections consume individual quota units. An ordinal, even with loose
# 'each', fires once. A receipt can trigger a repeated sequence of its own.
func _paths(token: int) -> Vector2i:
	if _memo.has(token): return _memo[token]
	var r: Dictionary = _d.rules[token%STRIDE-1]
	var selects: int = r.select.get("limit",2 if r.select.kind=="endpoints" else 1)
	var maximum: int = r.quota
	var result := Vector2i.ZERO
	if r.source in [0,100]:
		result.x = mini(maximum,selects*r.repeat)
	elif r.event=="arrival":
		# A travelling pulse can reach unrelated bodies through several links.
		result.x = maximum
	else:
		var multiplicity: int = selects*r.repeat
		if r.source>0 and r.event not in ["spawn","timer","expire","destroyed"]:
			multiplicity *= r.each
		if r.event=="tick":
			multiplicity *= Graph.named(_d.payloads[-r.source-1].effects,"burn").ticks
		for previous in parents[token]:
			var producer: Dictionary = _d.rules[previous%STRIDE-1]
			var fired := _paths(previous)
			for i in producer.actions.size():
				var a: Dictionary = producer.actions[i]
				if r.source>0 and a.get("body",0)==r.source:
					var copies: int = surviving(producer,i)*fired.x
					if copies==0: continue
					result.x += copies
					_groups[token] = _groups.get(token,0)+fired.x
					_sources[token] = _sources.get(token,0)+copies
					if _aimed(previous%STRIDE,a,_d.bodies[r.source-1]): result.y += copies
				elif r.source<0 and a.kind=="apply" and a.payload==-r.source:
					# At most one primary hit / death / threshold / slam per
					# paid packet. Shared secondary damage emits no death.
					var events := _periods(previous,a.payload,fired.x) if r.event=="tick" else fired.x
					result.x += events
					# An effect receipt retains its victim. This is not a new ranked query.
		result.x = mini(maximum,result.x*multiplicity)
		result.y = mini(result.x,result.y*multiplicity)
	if _selection(token%STRIDE)&RANK: result.y = result.x
	_memo[token] = result
	return result

func count(d: Dictionary) -> Dictionary:
	_d = d
	if not d.channels.is_empty(): _stored_acquisitions()
	for r in d.rules:
		if not Graph.named(r.actions,"anchor").is_empty(): _moved_frames[r.source] = true
	var output := {}
	for token in parents:
		var id: int = token%STRIDE
		var fired := _paths(token)
		for a in d.rules[id-1].actions:
			if a.kind!="apply": continue
			var key := Vector2i(id,a.payload)
			_streams[key] = _streams.get(key,0)+_periods(token,a.payload,fired.x)
		var path: Vector2i = output.get(id,Vector2i.ZERO)+fired
		path.x = mini(path.x,d.rules[id-1].quota)
		path.y = mini(path.y,path.x)
		output[id] = path
	for token in parents:
		var id: int = token%STRIDE
		var r: Dictionary = d.rules[id-1]
		if r.event in SENSORS or not Graph.named(r.actions,"apply").is_empty():
			_paid[id] = _paid.get(id,0)+_demand(token)
	return output
