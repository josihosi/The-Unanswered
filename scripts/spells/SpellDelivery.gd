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

func edge(token: int, trail: Array) -> void:
	if not parents.has(token): parents[token] = {}
	# Two routes may visit the same producer at different times. Charge its
	# actions once per generation, not once per route through the checker.
	if not trail.is_empty(): parents[token][trail.back()] = true

static func _ranked(q: Dictionary) -> bool:
	return q.kind=="near" and q.body==0 and q.order in ORDERS

static func _aimed(a: Dictionary, q: Dictionary, b: Dictionary) -> bool:
	if a.get("heading") in ORDERS or b.get("guidance",{}).get("order") in ORDERS: return true
	if not _ranked(q): return false
	return a.get("heading")=="toward" or a.get("at")=="target" or a.get("frame")=="target" or \
		a.get("a")=="target" or a.get("b")=="target"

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
			for a in producer.actions:
				if r.source>0 and a.get("body",0)==r.source:
					var copies: int = a.get("count",1)*fired.x
					result.x += copies
					_groups[token] = _groups.get(token,0)+fired.x
					_sources[token] = _sources.get(token,0)+copies
					if _aimed(a,producer.select,_d.bodies[r.source-1]): result.y += copies
				elif r.source<0 and a.kind=="apply" and a.payload==-r.source:
					# At most one primary hit / death / threshold / slam per
					# paid packet. Shared secondary damage emits no death.
					var events := _periods(previous,a.payload,fired.x) if r.event=="tick" else fired.x
					result.x += events
					if r.select.kind=="subject": result.y += mini(fired.y,events)
		result.x = mini(maximum,result.x*multiplicity)
		result.y = mini(result.x,result.y*multiplicity)
	if _ranked(r.select): result.y = result.x
	_memo[token] = result
	return result

func count(d: Dictionary) -> Dictionary:
	_d = d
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
	return output
