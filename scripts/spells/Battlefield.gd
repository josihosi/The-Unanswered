extends RefCounted
## Pure arena port, also used by preflight and deterministic combat tests.
## Pending work holds only serial numbers and positions, never enemy Nodes.
const ARENA := Rect2(-10, -260, 1300, 1300)
const Grid := preload("res://scripts/spells/SpatialIndex.gd")
var grid := Grid.new()
var caster := ARENA.get_center()
var before := caster
var heading := Vector2.RIGHT
var recovery := []
var stamp := 0
var run_seed := 0
var facts := []
var spent_defeats := {}
var dense := false
var queries := 0
var target_tests := 0
var grid_reads := 0
const MAX_REQUESTS := 32
const MAX_TESTS := 4096
const MAX_READS := 16384
var aim := Vector2.RIGHT
var focus := Vector2.INF
var concealed := false
var hp := 100.0
var max_hp := 100.0
var active := true
var foes: Dictionary = {}
var considered := 0
var enemy_count := 0
var materials := {}
var wallet := 0
const OWNER_HALF := Vector2(18,18)
const MATERIAL_SCAN := 128
const CONTACT_INTERVAL := 0.5

# The fight and Try spell both require continuous reach. A decoy
# redirects a monster without disabling its contact damage.
static func contact_order(order: String) -> bool:
	return order in ["","veil","lure"]

static func contact_transition(elapsed: float, previous: String, next: String) -> float:
	# A direction change alone grants no protection. Loss of range is
	# checked by contact_clock on the next physical step.
	return elapsed if contact_order(previous) and contact_order(next) else 0.0

static func contact_clock(previous: float, delta: float, distance: float, boss: bool) -> float:
	return previous+delta if distance < (60.0 if boss else 30.0) else 0.0

func hide_owner(value: bool) -> void:
	concealed = value

func valid() -> bool:
	return active

func add(id: int, pos: Vector2, health := 100.0, boss := false) -> void:
	foes[id] = {"pos": pos, "previous": pos, "hp": health, "max_hp":health, "boss": boss, "radius": 40.0 if boss else 16.0,
		"held": false, "silhouette": "fast", "slow": 0.0, "stagger": false,
		"order":"","direction":Vector2.ZERO,"damage":4.0}

func targetable(id: int) -> bool:
	return foes.has(id) and not foes[id].held and foes[id].hp > 0 and foes[id].order!="charm"

func direct(id: int, order: String, direction: Vector2) -> void:
	if not foes.has(id) or foes[id].boss: return
	foes[id].radius = 8.0 if order=="shrink" else 16.0
	if foes[id].order!=order:
		foes[id].contact_time = contact_transition(foes[id].get("contact_time",0.0),foes[id].order,order)
	foes[id].order = order
	foes[id].direction = direction

func hit(id: int, damage: int, packet := 0, source := 0, credit := "spell") -> Dictionary:
	if not targetable(id) or not valid():
		return {"accepted": false}
	var victim: Dictionary = foes[id]
	var amount := minf(victim.hp, damage)
	victim.hp -= amount
	var receipt := {"accepted": true, "applied": amount, "killed": victim.hp <= 0.0,
		"serial": id, "position": victim.pos, "boss": victim.boss, "silhouette": victim.silhouette,
		"after": victim.hp, "credit": credit, "packet": packet, "source": source}
	if receipt.killed:
		facts.append({"kind": "death", "enemy": id, "pos": victim.pos, "boss": victim.boss,
			"credit": credit, "packet": packet, "source": source, "silhouette": victim.silhouette})
		foes.erase(id)
	return receipt

func settled(_receipt: Dictionary) -> void:
	# Isolated trials have no wave transition.
	pass

func heal(amount: float) -> float:
	if hp <= 0.0: return 0.0
	var actual := minf(max_hp - hp, amount)
	hp += actual
	return actual

func move_owner(at: Vector2) -> void:
	caster = at.clamp(ARENA.position+OWNER_HALF,ARENA.end-OWNER_HALF)

func exchange(id: int) -> bool:
	if not valid() or not targetable(id) or foes[id].boss: return false
	var old := caster
	var target: Vector2 = foes[id].pos
	if target.distance_squared_to(old)<1: return false
	move_owner(target)
	before = caster
	foes[id].pos = old
	foes[id].previous = old
	return true

# At most two collectors per cast. Bound the scan and break ties by the
# original wave-local serial, regardless of dictionary removal order.
func materials_in(at: Vector2, radius: int, limit: int) -> Array:
	var picks := []
	var read := 0
	for id in materials:
		if read>=MATERIAL_SCAN: break
		read += 1
		var distance := at.distance_squared_to(materials[id])
		if distance>radius*radius: continue
		var pos := 0
		while pos<picks.size() and (picks[pos].d<distance or (picks[pos].d==distance and picks[pos].serial<id)):
			pos += 1
		if pos<limit:
			picks.insert(pos,{"serial":id,"d":distance})
			if picks.size()>limit: picks.pop_back()
	return picks.map(func(p):return p.serial)

func claim_material(id: int, at: Vector2, radius: int) -> Dictionary:
	if not valid() or not materials.has(id) or at.distance_to(materials[id])>radius: return {}
	var entry := {"pos":materials[id]}
	materials.erase(id)
	wallet += 1
	return entry

func displace(id: int, delta: Vector2) -> float:
	if not targetable(id) or foes[id].boss: return 0.0
	var old: Vector2 = foes[id].pos
	foes[id].pos = (old + delta).clamp(ARENA.position + Vector2(16, 16), ARENA.end - Vector2(16, 16))
	return old.distance_to(foes[id].pos)

# Only a newly reached boundary counts. An enemy pressed against a wall
# cannot repeatedly generate impacts by standing there or sliding along it.
func struck_boundary(id: int, old: Vector2, requested: Vector2) -> bool:
	if not foes.has(id) or foes[id].boss or requested.is_zero_approx(): return false
	var current: Vector2 = foes[id].pos
	var safe := ARENA.grow(-16.0)
	for axis in 2:
		if old[axis]>safe.position[axis] and current[axis]<=safe.position[axis] and requested[axis]<0: return true
		if old[axis]<safe.end[axis] and current[axis]>=safe.end[axis] and requested[axis]>0: return true
	return false

func hold(id: int, held: bool, pos: Vector2) -> bool:
	if not foes.has(id) or foes[id].boss or foes[id].held == held:
		return false
	foes[id].held = held
	foes[id].contact_time = 0.0
	if not held:
		foes[id].pos = pos.clamp(ARENA.position + Vector2(16, 16), ARENA.end - Vector2(16, 16))
	return true

func control(id: int, slow: float, stagger: bool) -> void:
	if not foes.has(id): return
	foes[id].slow = slow
	foes[id].stagger = stagger

func prepare() -> void:
	stamp += 1
	grid.clear()
	for id in foes:
		var f: Dictionary = foes[id]
		if not f.held: grid.insert(id, f.previous, f.pos, f.radius)

func complete() -> void:
	before = caster
	for id in foes: foes[id].previous = foes[id].pos

# A cast can request several target sets at launch. Do not start a
# volley with room only for its first heading. This does not spend the
# reservation. Each read and narrow-phase test is charged once below.
func room_for(requests: int) -> bool:
	if requests>0 and (queries+requests>MAX_REQUESTS or grid.population>Grid.MAX_CANDIDATES or grid.memberships>Grid.MAX_BUCKET_READS
			or target_tests+requests*grid.population>MAX_TESTS or grid_reads+requests*grid.memberships>MAX_READS):
		dense = true
	return not dense

func candidates(low: Vector2, high: Vector2, spatial := true) -> Array:
	if dense or (spatial and queries>=MAX_REQUESTS):
		dense = true
		return []
	if spatial: queries += 1
	var start := grid.reads
	var ids := grid.query(low, high, true, MAX_READS-grid_reads, MAX_TESTS-target_tests)
	grid_reads += grid.reads-start
	if grid.saturated:
		dense = true
		return []
	target_tests += ids.size()
	return ids

func pick(at: Vector2, reach: float, limit: int, mode := "nearest", skip := {}, ordinary := false,
		eligible := Callable()) -> Array:
	var scores := []
	var half := Vector2.ONE * reach
	for id in candidates(at-half, at+half):
		if skip.has(-id) or not targetable(id): continue
		var f: Dictionary = foes[id]
		var d := at.distance_squared_to(f.pos)
		if d > reach*reach or ordinary and f.boss: continue
		if eligible.is_valid() and not eligible.call(-id): continue
		var weight := 0.0
		match mode:
			"strongest": weight = f.hp
			"largest": weight = f.radius
			"smallest": weight = -f.radius
			"weakest": weight = -f.hp
			"farthest": weight = d
		var i := 0
		while i < scores.size():
			var best: Dictionary = scores[i]
			if weight > best.hp or (weight == best.hp and (d < best.d or d == best.d and id < best.id)): break
			i += 1
		if i < limit:
			scores.insert(i, {"hp": weight, "d": d, "id": id})
			if scores.size() > limit: scores.pop_back()
	return scores.map(func(item): return -item.id)

# All healing draws from one three-second allowance. Passing a living
# helper changes the recipient only, never the allowance or player HP.
const RECOVERY_WINDOW := 180
const RECOVERY_CAP := 8

func recovery_room(ahead := 0) -> float:
	# Projecting a future opportunity must never free credit early.
	var left := float(RECOVERY_CAP)
	for payment in recovery:
		if payment.time>stamp+ahead-RECOVERY_WINDOW: left -= payment.amount
	return maxf(0, left)

func rolling_heal(tenths: int, helper := {}) -> float:
	while not recovery.is_empty() and recovery.front().time <= stamp - RECOVERY_WINDOW:
		recovery.pop_front()
	var available := minf(recovery_room(), tenths / 10.0)
	var actual := 0.0
	if helper.is_empty(): actual = heal(available)
	elif not helper.gone and helper.get("hp",0)>0 and helper.def.has("vitality"):
		actual = clampf(helper.def.vitality-helper.hp,0.0,available)
		helper.hp += actual
	if actual > 0: recovery.append({"time": stamp, "amount": actual})
	return actual
