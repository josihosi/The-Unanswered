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
					if _aimed(a,producer.select,_d.bodies[r.source-1]): result.y += copies
				elif r.source<0 and a.kind=="apply" and a.payload==-r.source:
					# At most one primary hit / death / threshold / slam per
					# paid packet. Shared secondary damage emits no death.
					result.x += fired.x
					if r.select.kind=="subject": result.y += fired.y
		result.x = mini(maximum,result.x*multiplicity)
		result.y = mini(result.x,result.y*multiplicity)
	if _ranked(r.select): result.y = result.x
	_memo[token] = result
	return result

func count(d: Dictionary) -> Dictionary:
	_d = d
	var output := {}
	for token in parents:
		var id: int = token%STRIDE
		var path: Vector2i = output.get(id,Vector2i.ZERO)+_paths(token)
		path.x = mini(path.x,d.rules[id-1].quota)
		path.y = mini(path.y,path.x)
		output[id] = path
	return output
