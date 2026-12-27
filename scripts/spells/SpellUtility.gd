extends RefCounted
## Utility effects spend only the allowance of their existing paid body. All
## aftermath is revoked by body loss or the generation boundary.
const C := preload("res://scripts/spells/SpellContract.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const DRIVES := ["dash","recoil","glide","steer","grapple","evade"]
const ACTIONS := ["barrier","refill_barrier","guard_helper","veil","lure","restore","sanctuary","mend","backtrack","exchange","retrieve"]+DRIVES
const REFILL := 4
const LIMITS := {"barrier":16,"travel":180,"swaps":1,"retrievals":6,"collectors":2,"vitality":24,"veils":1}
const STEPS := 6
const TRAIL_TICKS := 60
const MAX_RETURN_STEP := 15.0

static func duration(u: Dictionary) -> int:
	return 48 if u.kind in ["glide","steer"] else STEPS

static func options() -> Dictionary:
	return {"lure":{"ticks":C._enum([24,36,48]),"limit":C._enum([1,2,3])},
		"veil":{"ticks":C._enum([24,36,48]),"limit":C._enum([1,2,3])},
		"guard_helper":{"hp":C._enum([4,8]),"order":C._enum(["nearest","farthest"])},
		"barrier":{"hp":C._enum([4,8,12])},"restore":{"hp":C._enum([2,4,6,8])},"sanctuary":{"hp":C._enum([2,4,6])},"mend":{"hp":C._enum([2,4,6])},
		"refill_barrier":{"hp":C._enum([4,8]),"radius":C._enum([96,160,240]),"limit":C._enum([1,2])},
		"evade":{"distance":C._enum([60,90,120,150])},
		"dash":{"distance":C._enum([60,90,120,150])},"recoil":{"distance":C._enum([60,90,120,150])},
		"steer":{"distance":C._enum([60,90,120,150])},"grapple":{"distance":C._enum([60,90,120,150])},
		"glide":{"distance":C._enum([60,90,120,150])},"backtrack":{"distance":C._enum([60,90,120,150])},
		"exchange":{"reach":C._enum([120,180,240])},
		"retrieve":{"radius":C._enum([96,160,240]),"limit":C._enum([1,2,3])}}

static func assign(b: Dictionary, extra: Dictionary) -> Dictionary:
	for key in ACTIONS:
		if not extra.has(key): continue
		if b.has("utility"):
			return {"code":"UTILITY_LIMIT","hint":"Choose one utility per part. Use on_cast for another simultaneous part."}
		b.utility = {"kind":key}.merged(extra[key])
	return {}

static func price(total: Dictionary, u: Dictionary, count: int, paid: int) -> void:
	match u.kind:
		"veil","lure":
			total.veils += count
			total.statuses += u.limit*count
			total.requests += count
			total.control += u.ticks*u.limit*count
			total.power += paid*(1+u.limit*C.ceil_div(u.ticks,C.WEIGHTS.stun))
		"barrier","refill_barrier","guard_helper":
			var pool: int = u.hp+u.get("limit",0)*REFILL
			total.barrier += pool*count
			total.power += pool*paid*2
			if u.kind=="refill_barrier":
				total.collectors += count
				total.retrievals += count*u.limit
				total.power += paid*u.limit*(3+C.ceil_div(u.radius,80))
		"restore","sanctuary","mend":
			total.heal10 += 10*u.hp*count
			total.power += C.WEIGHTS.heal*u.hp*paid
		"dash","recoil","glide","steer","grapple","backtrack","evade":
			if u.kind=="evade": total.requests += count*STEPS
			total.travel += u.distance*count
			# At the base rate a dash adds at most 35 px/s on average.
			# Repeated travel can otherwise outrun an entire pack unaided.
			total.power += paid*C.ceil_div(u.distance*2,5)
		"exchange":
			total.swaps += count
			total.requests += count
			total.power += paid*(4+C.ceil_div(u.reach,12))
		"retrieve":
			total.collectors += count
			total.retrievals += count*u.limit
			total.power += paid*u.limit*(3+C.ceil_div(u.radius,80))

const HALO := 84
const STAY := 12

# Count credit earned across repeated continuous-injury opportunities.
# Waiting fields pay after STAY ticks. Claims are evaluated in time order,
# including split casts and simultaneous doses sharing the same window.
static func _credit(claims: Array, period: int) -> int:
	var due := []
	for cycle in 12:
		for claim in claims: due.append(Vector2i(cycle*period+claim.x,claim.y))
	due.sort()
	var active := []
	var available := World.RECOVERY_CAP
	var paid := 0
	for event in due:
		while not active.is_empty() and active.front().x<=event.x-World.RECOVERY_WINDOW:
			available += active.pop_front().y
		var amount := mini(event.y,available)
		if amount<=0: continue
		active.append(Vector2i(event.x,amount))
		available -= amount
		if event.x>=period*6 and event.x<period*12: paid += amount
	return paid

# Projection serves two different questions. A fixed schedule under
# continuous injury can recommend a cadence. A conditional schedule can
# still show that no eligible payment has any credit left at launch.
static func recovery_plan(d: Dictionary, period: int, slot := 0) -> Dictionary:
	if not d.copy.is_empty(): return {}
	var pure := true
	var predictable := true
	# Under sustained pressure, automatic hero heals can share one
	# low-health launch gate. Re-test it on each cast in the runtime.
	var common_low: bool = d.cast.trigger=="auto"
	var children := {}
	var claims := []
	var latest := {}
	var healers := {}
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		if r.has("branch"):
			if not slot: return {} # Adaptive timing is shared across alternatives.
			if r.branch.slot!=slot: continue
		# Contact damage and other non-creation rules make the spell
		# mixed, but cannot change a sibling's recovery schedule.
		if r.actions.any(func(a):return a.kind=="create"):
			if not children.has(r.source): children[r.source] = []
			children[r.source].append(i+1)
		for a in r.actions:
			if a.kind!="create":
				pure = false
				continue
			var b: Dictionary = d.bodies[a.body-1]
			if b.has("vitality"): pure = false
			var u: Dictionary = b.get("utility",{})
			if u.get("kind") in ["restore","mend","sanctuary"]:
				healers[a.body] = u
			elif not u.is_empty():
				pure = false
	if healers.is_empty(): return {}
	# Each work item is a concrete body creation, with its birth time
	# and the root cast rule which must be eligible to reach that body.
	# Key zero denotes an independently scheduled root timer.
	var todo := [Vector3i.ZERO]
	var seen := {}
	var index := 0
	while index<todo.size():
		var origin: Vector3i = todo[index]
		index += 1
		for id in children.get(origin.x,[]):
			var r: Dictionary = d.rules[id-1]
			if r.event not in ["cast","spawn","timer"] or r.select.kind not in ["self","owner"]:
				# Contact, death or an external choice may introduce a new
				# opportunity later. Do not gate these by a guessed offset.
				return {}
			if not r.tests.is_empty() or r.get("condition","injured")!="injured": predictable = false
			# Every root must open together. A later independent check
			# (including a delayed re-test) could lose an urgent dose.
			if r.event=="cast":
				if r.get("condition")!="half_hp" or r.delay or r.repeat!=1: common_low = false
			elif not origin.z or r.has("condition"): common_low = false
			if not r.tests.is_empty(): common_low = false
			var first: int = id if r.event=="cast" else origin.z
			for ordinal in mini(r.quota,r.repeat):
				seen[id] = seen.get(id,0)+1
				if seen[id]>r.quota: return {} # Cannot choose which parent reaches a shared quota.
				var time: int = origin.y+r.delay+ordinal*r.gap+(r.at if r.event=="timer" else 0)
				for a in r.actions:
					if a.kind!="create": continue
					if healers.has(a.body):
						var u: Dictionary = healers[a.body]
						if u.kind=="mend": common_low = false
						var at: int = time+(0 if u.kind=="restore" else STAY)
						latest[first] = maxi(at,latest.get(first,0))
						claims.append(Vector2i(at,u.hp*a.count))
					elif not children.has(a.body):
						pure = false
					if children.has(a.body):
						if todo.size()+a.count>1+C.ROOT.created: return {}
						for copy in a.count: todo.append(Vector3i(a.body,time,first))
	if claims.is_empty(): return {}
	var plan := {"only":pure,"latest":latest.values().max()}
	if pure: plan.by_launch = latest
	if (predictable or (pure and common_low)) and period<World.RECOVERY_WINDOW:
		var paced := _credit(claims,World.RECOVERY_WINDOW)
		var normal := _credit(claims,period)
		if paced*period>normal*World.RECOVERY_WINDOW:
			plan.wait_ticks = World.RECOVERY_WINDOW
	return plan

static func halo(b: Dictionary) -> float:
	return HALO if b.def.kind=="actor" else b.get("earned_radius",b.def.shape.radius)

# One prepaid dose for one continuously present recipient. An ally
# cannot borrow a sibling's ticks, revive, or heal the caster itself.
# Search only the bounded live spell bodies, never the arena population.
static func _companion(engine, b: Dictionary, radius: float) -> Dictionary:
	var best := {}
	var d2 := radius*radius
	var prior: int = b.get("patient",0)
	for other in engine.bodies.values():
		if other.id==b.id or other.gone or other.get("hp",0)<=0 or other.hp>=other.def.vitality or other.born>=engine.tick: continue
		var diff: float = b.pos.distance_squared_to(other.pos)
		if diff>radius*radius: continue
		if other.id==prior: return other
		if diff<d2 or (diff==d2 and (best.is_empty() or other.id<best.id)):
			best = other
			d2 = diff
	return best

# A fly-through or time spent outside earns no credit.
static func occupy(engine, root: Dictionary, b: Dictionary) -> void:
	if b.has("dose_used") or b.born>=engine.tick: return
	var radius := halo(b)
	var other: bool = b.def.utility.kind=="mend"
	var ally := _companion(engine,b,radius) if other else {}
	if other and ally.get("id",0)!=b.get("patient",0):
		b.stay_ticks = 0
		b.patient = ally.get("id",0)
	var at: Vector2 = ally.get("pos",engine.world.caster)
	var inside: bool = not ally.is_empty() if other else at.distance_to(b.pos)<=radius
	if engine.monitor: engine.monitor.condition(b.type,"helper_inside" if other else "inside",inside)
	b.stay_ticks = b.get("stay_ticks",0)+1 if inside else 0
	if b.stay_ticks<STAY or (not other and engine.world.hp>=engine.world.max_hp): return
	var amount: int = 10*b.def.utility.hp
	if not engine.reserve(root,"heal10",amount): return
	b.dose_used = true
	var prior: float = ally.get("hp",engine.world.hp)
	var actual: float = engine.world.rolling_heal(amount,ally)
	engine.stats.healing += actual
	var receipt := {"id":b.id,"pos":at,"amount":actual,"bank":0,"at":b.pos,"radius":radius,"inside":true,"duration":b.stay_ticks}
	if other:
		receipt.helper = ally.id
		receipt.before = prior
		receipt.after = ally.hp
	if other or b.def.kind=="actor" or b.def.get("cue",{}).get("anchor")=="recipient":
		receipt.recipient_at = at
		receipt.actor_at = b.pos
	engine.record("recovery",receipt)

static func start(engine, root: Dictionary, b: Dictionary) -> void:
	var u: Dictionary = b.def.utility
	match u.kind:
		"veil","lure": engine.conceal(root,b)
		"guard_helper":
			# Charge the ordinary barrier allowance, but never expose this
			# pool to the hero's pre-hit hook.
			if not engine.reserve(root,"barrier",u.hp): return
			b.guard_hp = float(u.hp)
		"barrier","refill_barrier":
			if not engine.reserve(root,"barrier",u.hp+u.get("limit",0)*REFILL): return
			b.barrier = float(u.hp)
			if u.kind=="refill_barrier": b.capacity = u.limit
			engine.record("barrier",{"id":b.id,"pos":engine.world.caster,"hp":u.hp})
		"restore":
			if not engine.reserve(root,"heal10",10*u.hp): return
			var actual: float = engine.world.rolling_heal(10*u.hp)
			engine.stats.healing += actual
			var receipt := {"id":b.id,"pos":engine.world.caster,"amount":actual,"bank":0}
			if b.def.get("cue",{}).get("anchor")=="recipient": receipt.recipient_at = engine.world.caster
			engine.record("recovery",receipt)
		"dash","recoil","glide","grapple","steer","evade":
			if not engine.reserve(root,"travel",u.distance): return
			var ticks := duration(u)
			var direction: Vector2 = -b.dir if u.kind=="recoil" else b.dir
			b.dash = {"left":ticks,"step":direction.normalized()*(u.distance/float(ticks))}
			if u.kind=="grapple":
				engine.record("latch",{"id":b.id,"parent":b.parent,"target":-b.trigger_foe,"pos":engine.world.caster})
		"backtrack":
			if not engine.reserve(root,"travel",u.distance): return
			# Snapshot positions only. Health, resources, other objects and
			# time are never restored. Each instance has its own travel cap.
			b.backtrack = {"route":engine.owner_path.duplicate(),"left":float(u.distance)}
		"exchange":
			if not engine.reserve(root,"swaps"): return
			var choices: Array = engine.world.pick(engine.world.caster,u.reach,1,"nearest",{},true)
			if choices.is_empty(): return
			var prior: Vector2 = engine.world.caster
			var id: int = -choices[0]
			if engine.exchange(id):
				engine.stats.swaps += 1
				engine.record("exchange",{"id":b.id,"target":id,"pos":engine.world.caster,"from":prior})
		"retrieve":
			b.capacity = u.limit
			if b.def.has("fetch"):
				b.drop_serial = 0
				b.next_scan = engine.tick+1
			else: collect(engine,root,b)

static func _depleted(b: Dictionary) -> bool:
	return b.get("capacity",0)>0 and b.has("barrier") and b.barrier<b.def.utility.hp and not b.gone

static func _refill(engine, b: Dictionary, serial: int) -> void:
	var amount: float = minf(REFILL,b.def.utility.hp-b.barrier)
	b.capacity -= 1
	b.barrier += amount
	engine.observe(b.type,"refill")
	engine.record("refill",{"id":b.id,"pos":engine.world.caster,"serial":serial,"amount":amount,"left":b.barrier})

# Called only after the ordinary pickup path claimed the serial. No second
# currency payment. Oldest eligible ward wins when active lifetimes overlap.
static func collected(engine, serial: int) -> void:
	for b in engine.bodies.values():
		if _depleted(b) and b.end>=engine.tick:
			_refill(engine,b,serial)
			return

# A mobile helper must actually reach the drop. It tracks one serial at
# a time, with the same scan interval and payment path as a pickup field.
# Holding a target reserves neither the crystal nor the credit.
const PICKUP_RADIUS := 14

static func seek_drop(engine, b: Dictionary, speed: float) -> bool:
	if b.get("capacity",0)<=0: return false
	if b.drop_serial and not engine.world.materials.has(b.drop_serial): b.drop_serial = 0
	if not b.drop_serial and engine.tick>=b.next_scan:
		b.next_scan = engine.tick+12
		var picks: Array = engine.world.materials_in(b.pos,b.def.utility.radius,1)
		if not picks.is_empty():
			b.drop_serial = picks.front()
			b.pickup_origin = b.pos
	if not b.drop_serial: return false
	var goal: Vector2 = engine.world.materials[b.drop_serial]
	b.pos = b.pos.move_toward(goal,speed)
	return true

static func collect(engine, root: Dictionary, b: Dictionary) -> void:
	if b.capacity<=0: return
	var u: Dictionary = b.def.utility
	if b.has("barrier") and not _depleted(b): return
	var radius: int = u.radius
	var picks: Array
	if b.def.has("fetch"):
		radius = PICKUP_RADIUS
		if not b.drop_serial or not engine.world.materials.has(b.drop_serial) or b.pos.distance_squared_to(engine.world.materials[b.drop_serial])>radius*radius: return
		picks = [b.drop_serial]
	else: picks = engine.world.materials_in(b.pos,radius,b.capacity)
	for serial in picks:
		if b.capacity<=0 or not engine.world.valid(): return
		if b.has("barrier") and not _depleted(b): return
		if root.used.get("retrievals",0)>=engine.spell.bounds.retrievals: return
		var payment: Dictionary = engine.world.claim_material(serial,b.pos,radius)
		if payment.is_empty(): continue
		if not engine.reserve(root,"retrievals"): return
		engine.stats.retrieved += 1
		var receipt := {"id":b.id,"serial":serial,"from":payment.pos,"pos":engine.world.caster}
		if b.def.has("fetch"):
			receipt.carrier = b.pos
			receipt.start = b.pickup_origin
			b.drop_serial = 0
		engine.record("retrieve",receipt)
		if b.has("barrier"): _refill(engine,b,serial)
		else: b.capacity -= 1

static func remember(engine, previous: Vector2) -> void:
	if engine.owner_path.size()==TRAIL_TICKS: engine.owner_path.remove_at(0)
	engine.owner_path.append(previous)
	engine.has_route = false
	for at in engine.owner_path:
		if engine.world.caster.distance_squared_to(at)>1.0:
			engine.has_route = true
			break

static func interrupt(engine) -> void:
	# A discontinuous swap is never a recorded walk through the arena.
	engine.owner_path.clear()
	engine.has_route = false
	for b in engine.bodies.values(): b.erase("backtrack")

static func _return_step(engine, b: Dictionary) -> void:
	var trip: Dictionary = b.backtrack
	var origin: Vector2 = engine.world.caster
	while not trip.route.is_empty() and origin.distance_squared_to(trip.route[-1])<0.0001:
		trip.route.resize(trip.route.size()-1)
	if trip.route.is_empty() or trip.left<=0.0001:
		b.erase("backtrack")
		return
	var offset: Vector2 = trip.route[-1]-origin
	engine.world.move_owner(origin+offset.limit_length(minf(trip.left,MAX_RETURN_STEP)))
	var progress: float = origin.distance_to(engine.world.caster)
	if progress<=0.0001:
		b.erase("backtrack")
		return
	trip.left = maxf(0,trip.left-progress)
	engine.stats.travel += progress
	engine.record("backtrack",{"id":b.id,"pos":engine.world.caster,"from":origin,"left":trip.left})

# Movement runs before this tick's grid refresh. Scan a bounded roster
# once to find the nearest surface. A foe farther than margin+2*distance
# cannot become closest over this step, even when approaching it directly.
# Compare all remaining threats at both ends and along the swept segment.
const THREATS := 128

static func _clearance(foes: Array, at: Vector2) -> float:
	var gap := INF
	for foe in foes:
		gap = minf(gap,at.distance_to(foe.pos)-foe.radius)
	return gap

static func escape(world: World, distance: float) -> Dictionary:
	if world.foes.is_empty() or world.dense: return {}
	if world.foes.size()>World.Grid.MAX_CANDIDATES or world.target_tests+world.foes.size()>World.MAX_TESTS or world.queries>=World.MAX_REQUESTS:
		world.dense = true
		return {}
	world.queries += 1
	world.target_tests += world.foes.size()
	var start := world.caster
	var margin := INF
	var gaps := {}
	for id in world.foes:
		if not world.targetable(id): continue
		var foe: Dictionary = world.foes[id]
		var gap: float = start.distance_to(foe.pos)-foe.radius
		gaps[id] = gap
		margin = minf(margin,gap)
	if gaps.is_empty(): return {}
	var foes := []
	for id in gaps:
		if gaps[id]>margin+2.0*distance+0.001: continue
		if foes.size()>=THREATS:
			world.dense = true
			return {}
		foes.append(world.foes[id])
	var best := margin
	var direction := Vector2.ZERO
	for k in 8:
		var next := start+Vector2.from_angle(k*TAU/8.0)*distance
		var end := next.clamp(World.ARENA.position+World.OWNER_HALF,World.ARENA.end-World.OWNER_HALF)
		var gap := _clearance(foes,end)
		if gap<=best+0.001: continue
		var path_clear := true
		for foe in foes:
			var closest := Geometry2D.get_closest_point_to_segment(foe.pos,start,end)
			if closest.distance_to(foe.pos)-foe.radius<margin-0.001:
				path_clear = false
				break
		if path_clear:
			direction = end-start
			best = gap
	if direction.is_zero_approx(): return {}
	return {"offset":direction,"previous_gap":margin,"gap":best}

static func move(engine) -> void:
	# Sample normal walking once. Another spell's contribution cannot steer
	# the player or turn an idle character into a moving one here.
	var walk: Vector2 = engine.world.caster-engine.world.before
	for b in engine.bodies.values():
		if b.born>=engine.tick or b.gone: continue
		if b.has("backtrack"):
			_return_step(engine,b)
			continue
		if not b.has("dash") or b.dash.left<=0: continue
		var start_pos: Vector2 = engine.world.caster
		var offset: Vector2 = b.dash.step
		var key: String = b.def.utility.kind
		var info := {}
		if key=="evade":
			info = escape(engine.world,offset.length())
			if info.is_empty():
				if not engine.world.dense: engine.unavailable("no_route")
				b.dash.left = 0
				continue
			offset = info.offset
			info.erase("offset")
		if key=="steer":
			offset = walk.normalized()*offset.length()
		if key=="grapple":
			if not engine.exists(b.trigger_foe):
				b.dash.left = 0
				continue
			var anchor: Vector2 = engine.pos(b.trigger_foe)
			var toward: Vector2 = anchor-start_pos
			var margin: float = 18+engine.world.foes[-b.trigger_foe].radius
			offset = toward.limit_length(minf(offset.length(),maxf(0,toward.length()-margin)))
			info = {"target":-b.trigger_foe,"at":anchor,"parent":b.parent}
		engine.world.move_owner(start_pos+offset)
		var actual: float = start_pos.distance_to(engine.world.caster)
		engine.stats.travel += actual
		b.dash.left -= 1
		if actual>0.0001:
			if key=="grapple": engine.observe(b.type,"same_foe",b.id)
			engine.record(key,{"id":b.id,"pos":engine.world.caster,"from":start_pos,"left":b.dash.left}.merged(info))
		if not engine.world.caster.is_equal_approx(start_pos+offset):
			b.dash.left = 0
			engine.record("blocked",{"id":b.id,"pos":engine.world.caster,"dir":offset.normalized()})
			engine.publish(engine.event(b,"blocked",0,engine.world.caster))

# Rank living recipients at the hit, relative to the hero, within the
# same cast. A tie has a deterministic winner but proves no preference.
static func protected_helper(engine, source: Dictionary) -> Dictionary:
	if source.get("guard_hp",0)<=0 or source.gone or source.end<engine.tick or source.born>=engine.tick: return {}
	var nearest: bool = source.def.utility.order=="nearest"
	var best := {}
	var first := INF
	var second := INF
	for key in engine.roots[source.root].members:
		var peer: Dictionary = engine.bodies[key]
		if peer.id==source.id or peer.gone or peer.get("hp",0)<=0 or peer.born>=engine.tick or peer.end<engine.tick: continue
		var squared: float = peer.pos.distance_squared_to(engine.world.caster)
		var priority := squared if nearest else -squared
		if priority<first or (priority==first and key<best.id):
			second = first
			first = priority
			best = peer
		else: second = minf(second,priority)
	if best.is_empty(): return {}
	return {"helper":best.id,"order":source.def.utility.order,"distance":sqrt(absf(first)),
		"runner_up":sqrt(absf(second)) if second<INF else -1.0}

static func protect(engine, recipient: Dictionary, amount: float, bite: bool) -> float:
	for key in engine.roots[recipient.root].members:
		var source: Dictionary = engine.bodies[key]
		var selected := protected_helper(engine,source)
		if selected.get("helper",0)!=recipient.id: continue
		var used: float = minf(amount,source.guard_hp)
		source.guard_hp -= used
		amount -= used
		# An intercepted projectile has already been counted exactly once.
		if bite: engine.stats.blocked += used
		engine.paid_guard(source,used,recipient.id)
		engine.record("absorb",selected.merged({"id":source.id,"pos":recipient.pos,
			"actor_at":source.pos,"hero":engine.world.caster,"amount":used,"left":source.guard_hp}))
		if not source.get("absorbed",false):
			source.absorbed = true
			engine.publish(engine.event(source,"absorb",0,recipient.pos))
		if amount<=0: break
	return amount

static func absorb(engine, amount: float) -> float:
	if engine.stopped or amount<=0 or not engine.world.valid(): return amount
	for b in engine.bodies.values():
		if b.get("barrier",0.0)<=0 or b.gone or b.end<engine.tick: continue
		var used: float = minf(amount,b.barrier)
		b.barrier -= used
		amount -= used
		engine.stats.blocked += used
		engine.paid_guard(b,used)
		engine.record("absorb",{"id":b.id,"pos":engine.world.caster,"amount":used,"left":b.barrier})
		if not b.get("absorbed",false):
			b.absorbed = true
			engine.publish(engine.event(b,"absorb",0,engine.world.caster))
		if amount<=0: break
	return amount
