extends RefCounted
## The gun and spell broad phases share all swept enemy bounds. Callers get a
## complete set or a fault. A truncated array cannot answer "which is nearest?"
const CELL := 128
# A swept circle may occupy several cells. Membership work is separate
# from the number of unique bodies eligible for a gameplay decision.
const MAX_BUCKET_READS := 4096
const MAX_CANDIDATES := 1024
const MAX_CELLS := 256
var buckets := {}
var saturated := false
var reads := 0
var memberships := 0
var population := 0

func clear() -> void:
	buckets.clear()
	saturated = false
	reads = 0
	memberships = 0
	population = 0

func insert(id: int, before: Vector2, after: Vector2, radius: float) -> void:
	var a := Vector2i(((before.min(after) - Vector2.ONE * radius) / CELL).floor())
	var b := Vector2i(((before.max(after) + Vector2.ONE * radius) / CELL).floor())
	population += 1
	memberships += (b.x-a.x+1)*(b.y-a.y+1)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var key := Vector2i(x, y)
			if not buckets.has(key): buckets[key] = []
			buckets[key].append(id)

func query(low: Vector2, high: Vector2, limited := true, capacity := MAX_BUCKET_READS, targets := MAX_CANDIDATES) -> Array:
	var a := Vector2i((low / CELL).floor())
	var b := Vector2i((high / CELL).floor())
	var seen := {}
	var entries := 0
	saturated = false
	if limited and (b.x - a.x + 1) * (b.y - a.y + 1) > MAX_CELLS:
		saturated = true
		return []
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var key := Vector2i(x, y)
			if not buckets.has(key): continue
			var bucket: Array = buckets[key]
			entries += bucket.size()
			if limited and entries > mini(MAX_BUCKET_READS,capacity):
				saturated = true
				return []
			for id in bucket:
				reads += 1
				seen[id] = true
				if limited and seen.size()>mini(MAX_CANDIDATES,targets):
					saturated = true
					return []
	var result := seen.keys()
	result.sort()
	return result

static func time_key(t: float) -> int:
	return clampi(roundi(t * 65536.0), 0, 65536)

static func order(a: Dictionary, b: Dictionary) -> bool:
	if a.time != b.time: return a.time < b.time
	if a.priority != b.priority: return a.priority < b.priority
	if a.source != b.source: return a.source < b.source
	if a.target != b.target: return a.target < b.target
	return a.get("order", 0) < b.get("order", 0)

static func impact(a: Vector2, b: Vector2, radius: float) -> float:
	var delta := b - a
	var c := a.length_squared() - radius*radius
	if c <= 0.0: return 0.0
	var length2 := delta.length_squared()
	var dot := a.dot(delta)
	if length2 <= 0.0 or dot >= 0.0: return INF
	var disc := dot*dot - length2*c
	if disc < 0: return INF
	var contact := (-dot - sqrt(disc)) / length2
	return contact if contact <= 1.0 else INF
