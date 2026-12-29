extends RefCounted
## The same stepper drives preflight, tests and Main's pausable physics clock.
## Positive handles are local instances. Negative handles name enemy serials.
## Handles never repeat during an arena generation. Jobs contain values only.
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Grid := preload("res://scripts/spells/SpatialIndex.gd")
const Links := preload("res://scripts/spells/InstanceLinks.gd")
const Motion := preload("res://scripts/spells/SpellMotion.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Actions := preload("res://scripts/spells/RuleActions.gd")
const Effects := preload("res://scripts/spells/SpellEffects.gd")
const Dynamics := preload("res://scripts/spells/SpellDynamics.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const Utility := preload("res://scripts/spells/SpellUtility.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const Progress := preload("res://scripts/spells/SpellProgress.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")
const OWNER := -2000000000
const INVALID := 2000000000

var spell: Dictionary
var d: Dictionary
var world: World
var roots := {}
var bodies := {}
var queue := []
var events := []
# A local view can opt into resolved range geometry. These short-lived
# drawing commands are separate from combat events and replay identity.
var show_ranges := false
var ranges := {}

var evidence := {}
# Only the simulator and explicit verification harnesses collect episodes.
var monitor: Witness
const Payments := preload("res://scripts/spells/UpgradeTrace.gd")
var receipts: Payments
var statuses := {}
var controlled := {}
var holds := {}
var immunity := {}
var intervals := {}
var forced := {}
var inspections := 0
var pieces := 0
var work := 0
var packet := 0
var tick := -1
var ready_at := 0
var _recovery_offset := 0
var stopped := false
var fault := ""
var stats := {"casts": 0, "damage": 0.0, "attempt": 0, "hits": 0, "overkill": 0.0, "kills": 0,
	"control": 0, "slow": 0.0, "displacement": 0.0, "healing": 0.0, "blocked": 0.0,
	"peak_live": 0, "peak_links": 0, "peak_queue": 0, "peak_queries": 0,
	"peak_tests": 0, "peak_pieces": 0, "peak_work": 0, "peak_adjacency": 0, "peak_states": 0}
var _id := 0
var _order := 0
var _invoked := false
var _hurt := -1
var _hurt_due := false
var _weapon_target := 0
var _weapon_due := 0
var _todo := []
var _fact := 0
var _retiring := {}
var _dense_tick := false
var unavailable_until := -1
var unavailable_reason := ""
var _seen_packets := {}
var coverage := {}
var last_launch := {}
var manual := 1
var still_ticks := 0
var _walk_length := 0.0
var _last_walk := 0.0
var _transition := ""
var close_count := -1
var approach: Variant = null
var step_origin := Vector2.ZERO
var step_motion := Vector2.ZERO
var tracks_owner := false
var owner_path := PackedVector2Array()
var has_route := false
var gains := {}
var tracks_injury := false
var tracks_movers := false
var tracks_guards := false
var accepts_pickups := false
var follows_sites := false
var counts_steps := false
var strides := 0
var step_fraction := 0.0
var crossed_step := false

func _init(compiled: Compiler.Compiled, field: World) -> void:
	spell = compiled.data
	d = spell.effective
	world = field
	tracks_guards = d.bodies.any(func(b):return b.get("utility",{}).get("kind")=="guard_helper")
	tracks_movers = d.rules.any(func(r):return r.get("condition","") in ["foe_moving","foe_still"])
	tracks_injury = d.bodies.any(func(b):return b.get("ramp",{}).get("on")=="hero_hurt")
	follows_sites = d.bodies.any(func(b):return b.has("visits"))
	counts_steps = d.rules.any(func(r):return Choices.STEPS.has(r.get("condition","")))
	if d.bodies.any(func(b):return b.has("utility")):
		stats.merge({"travel":0.0,"swaps":0,"retrieved":0})
		tracks_owner = d.bodies.any(func(b):return b.get("utility",{}).get("kind","")=="backtrack")
		accepts_pickups = d.bodies.any(func(b):return b.get("utility",{}).get("kind")=="refill_barrier")

func collected(serial: int) -> void:
	if accepts_pickups and not stopped and world.valid(): Utility.collected(self,serial)

func next_id() -> int:
	_id += 1
	return _id

func planned_id(offset: int) -> int:
	return _id + offset + 1

func exists(h: int) -> bool:
	if h == OWNER: return world.valid()
	if h < 0: return world.targetable(-h)
	return bodies.has(h) and not bodies[h].gone

func pos(h: int) -> Vector2:
	if h == OWNER: return world.caster
	if h < 0 and world.foes.has(-h): return world.foes[-h].pos
	if h > 0 and bodies.has(h): return bodies[h].pos
	# Optional lookups use exists(). A required position that cannot be
	# resolved invalidates the run and the trial, never a default origin.
	fail("MISSING_POSITION")
	return Vector2.INF

func observe(handle: int, kind: String, instance := 0) -> void:
	if monitor and instance: monitor.note(instance,kind)
	evidence[str(handle)+"."+kind] = true

# The generic absorb signal drives reactions. Only an actual, positive HP
# payment can establish protection. Bind the evidence to its paying body,
# and for a helper verify that both bodies belong to the current cast.
var hero_absorbed := 0.0
var helper_absorbed := 0.0
var paid_guards := {}

func paid_guard(source: Dictionary, amount: float, helper := 0) -> void:
	if amount<=0.0 or not bodies.has(source.id) or source.gone or not roots.has(source.root): return
	var kind: String = source.def.get("utility",{}).get("kind","")
	var fact := "hero_absorb"
	if helper:
		if kind!="guard_helper" or helper==source.id or not bodies.has(helper): return
		var patient: Dictionary = bodies[helper]
		if patient.gone or patient.root!=source.root or patient.get("hp",0)<=0: return
		fact = "helper_absorb"
		helper_absorbed += amount
	else:
		if kind not in ["barrier","refill_barrier"]: return
		hero_absorbed += amount
	paid_guards[str(source.type)+"."+fact] = true
	if monitor: monitor.note(source.id,fact)

func view_range(kind: String, point: Vector2, radius: int) -> void:
	if not show_ranges or radius<=0 or ranges.size()>=24: return
	# One ring per operation and location, even for eight recipients.
	ranges[[kind,point,radius]] = {"kind":kind,"pos":point,"radius":radius}

func record(type: String, data := {}) -> void:
	if stopped: return
	if type in ["return","hit","absorb","catch","retrieve"] and bodies.has(data.get("id",0)):
		var b: Dictionary = bodies[data.id]
		if b.def.has("ramp"): Progress.listen(self,b,type)
	if (type in Evidence.MARKERS or type=="recovery") and bodies.has(data.get("id",0)):
		var source: int = bodies[data.id].type
		if type=="recovery":
			if data.amount>0: observe(source,"mend" if data.has("helper") else "heal")
		else: observe(source,type)
		if type=="wall" and data.speed>0: observe(source,"reflection")
	if monitor: monitor.event(type,data)
	if receipts: receipts.event(tick,type,data)
	data.kind = type
	data.tick = tick
	events.append(data)

func reserve(root: Dictionary, key: String, amount := 1) -> bool:
	if stopped or not roots.has(root.id): return false
	var used: int = root.used.get(key, 0) + amount
	if used > spell.bounds[key]:
		fail("OVER_" + key.to_upper())
		return false
	root.used[key] = used
	return true

func fail(reason: String) -> void:
	if stopped: return
	fault = reason
	record("fault", {"code": reason})
	stop()

func stop() -> void:
	if stopped: return
	stopped = true
	clear_input()
	_hurt = -1
	_hurt_due = false
	_weapon_target = 0
	_weapon_due = 0
	for id in holds.keys(): Effects.release(self, id, false)
	for id in world.foes:
		if world.foes[id].slow or world.foes[id].stagger: world.control(id, 0.0, false)
	queue.clear()
	_todo.clear()
	roots.clear()
	bodies.clear()
	statuses.clear()
	controlled.clear()
	holds.clear()
	coverage.clear()
	intervals.clear()
	immunity.clear()
	_retiring.clear()
	_seen_packets.clear()
	owner_path.clear()
	has_route = false
	gains.clear()
	world.active = false

func invoke() -> void:
	_invoked = true

func switch_mode() -> bool:
	if stopped or spell.choice.get("mode")!="manual": return false
	manual = 3-manual
	unavailable_until = -1
	return true

func next_slot() -> int:
	return Choices.slot(spell.choice,world.run_seed,spell.draw_key,stats.casts,manual)

func _ready(root: Dictionary) -> bool:
	var slot: int = root.slot
	var needs: bool = d.cast.requires_target if not slot else spell.choice.needs[slot]
	if needs and world.pick(world.caster,480,1).is_empty(): return false
	var healing: Dictionary = spell.bounds.get("recovery",{}) if not slot else spell.bounds.get("branch_recovery",{}).get(slot,{})
	var pure: bool = healing.get("only",false)
	var last: int = healing.by_launch.get(0,-1) if pure else -1
	var launch := _cast_event(root,0,"cast")
	var any := false
	var eligible := false
	for rid in rules(0,"cast"):
		var r: Dictionary = d.rules[rid-1]
		if slot and r.branch.slot!=slot: continue
		any = true
		if not Actions.eligible_cast(self,root,rid,launch): continue
		if not pure: return true
		eligible = true
		last = maxi(last,healing.by_launch.get(rid,-1))
	if any and not eligible: return false
	# Project only existing payments. Their occupied credit is monotone
	# decreasing, so zero room at the last eligible claim proves every
	# earlier one would be empty too. Never spend projected credit here.
	if last>=0 and world.recovery_room(last)<=0:
		_recovery_offset = last
		root.unavailable = "recovery_window"
		return false
	return true

func hurt() -> void:
	_hurt = tick + 1
	if tracks_injury and not stopped: Progress.survived(self)

func weapon_hit(receipt: Dictionary) -> void:
	# A committed hit by the ordinary weapon can cause one reaction on
	# the next tick. Never observe a spell, pet, hostile shot or dry contact.
	if stopped or spell.trigger!="weapon_hit" or _weapon_target: return
	if receipt.get("credit")!="gun" or not receipt.get("accepted",false) or receipt.get("applied",0)<=0: return
	if receipt.get("serial",0)<=0: return
	_weapon_target = -receipt.serial
	record("weapon_hit",{"target":_weapon_target,"amount":receipt.applied,"source":receipt.source})

func prayer_hit(receipt:Dictionary) -> void:
	if stopped or spell.trigger!="weapon_hit" or _weapon_target: return
	if receipt.get("credit")!="spell" or not receipt.get("accepted",false) or receipt.get("applied",0)<=0 or receipt.get("serial",0)<=0: return
	_weapon_target=-receipt.serial
	record("weapon_hit",{"target":_weapon_target,"amount":receipt.applied,"source":receipt.source})

func absorb(amount: float) -> float:
	return Utility.absorb(self,amount) if spell.bounds.get("barrier",0)>0 else amount

func conceal(root: Dictionary, b: Dictionary) -> void:
	Effects.conceal(self,root,b)

func move_player() -> void:
	# Sample walking after the player's own collisions but before any
	# evasive action, teleport, recoil or path playback. A stationary
	# wall press and a discontinuous relocation do not add distance.
	if spell.trigger in C.WALK_EDGES and not stopped:
		# Read locomotion once, before spell movement. A held key against
		# a wall and a teleport are not steps. Changes on cooldown expire.
		_last_walk = _walk_length
		_walk_length = world.caster.distance_to(world.before)
		_transition = ""
		if _walk_length>Choices.STRIDE:
			_walk_length = 0.0
		elif _walk_length>0.01 and _last_walk<=0.01:
			_transition = "start_walking"
		elif _walk_length<=0.01 and _last_walk>0.01:
			_transition = "stop_walking"
	if counts_steps and not stopped:
		crossed_step = false
		var travel := world.caster.distance_to(world.before)
		if travel<=Choices.STRIDE: step_fraction += travel
		if step_fraction>=Choices.STRIDE:
			step_fraction -= Choices.STRIDE
			strides += 1
			crossed_step = true
			record("stride",{"step":strides,"pos":world.caster})
	if not stopped and spell.bounds.get("travel",0)>0: Utility.move(self)
	if not stopped and spell.bounds.get("veils",0)>0: Effects.update_cover(self)

func exchange(id: int) -> bool:
	var here := world.caster
	var there := pos(-id)
	if not world.exchange(id): return false
	if tracks_owner: Utility.interrupt(self)
	Dynamics.shift_frames(self, {OWNER: world.caster-here, -id: pos(-id)-there})
	return true

func clear_input() -> void:
	_invoked = false

func before_movement() -> void:
	if stopped: return
	tick += 1
	if monitor: monitor.now = tick
	# A second contact can occur before stage(). Preserve the damage
	# receipt already due and leave a separate slot for the next tick.
	if unavailable_reason=="recovery_window" and world.recovery_room(_recovery_offset+1)>0:
		unavailable_until = -1
		unavailable_reason = ""
	_transition = ""
	_hurt_due = _hurt == tick
	_hurt = -1
	_weapon_due = _weapon_target
	_weapon_target = 0
	events.clear()
	ranges.clear()
	_seen_packets.clear()
	forced.clear()
	pieces = 0
	work = 0
	inspections = 0
	_fact = 0
	world.dense = false
	world.queries = 0
	world.target_tests = 0
	world.grid_reads = 0
	_dense_tick = false
	Effects.advance(self)

func stage(previous: Vector2, contacts: Array) -> void:
	if stopped: return
	world.before = previous
	# Queued rules, including timers, run after world.complete() seals
	# the sweep. Retain physical movement for those same-tick decisions.
	step_origin = previous
	step_motion = world.caster-previous
	if monitor:
		monitor.walk = step_motion
		monitor.trigger = spell.trigger
		monitor.mode = spell.choice.get("mode","")
	world.prepare()
	# Measure the recipient before any effect can push, swap or freeze it.
	# Both the live bridge and practice retain this through contact and draw.
	if tracks_movers:
		for foe in world.foes.values(): foe.moving_this_tick = foe.pos.distance_squared_to(foe.previous)>0.0001
	if tracks_owner: Utility.remember(self,previous)
	still_ticks = mini(480,still_ticks+1) if world.caster.distance_squared_to(previous)<=0.0001 else 0
	close_count = -1
	approach = null
	if not world.valid():
		stop()
		return
	Dynamics.stage(self, contacts)
	if stopped: return
	var intent: bool = _transition==spell.trigger or spell.trigger == "auto" or (spell.trigger == "invoke" and _invoked) \
			or (spell.trigger == "hurt" and _hurt_due) or (spell.trigger == "weapon_hit" and _weapon_due<0)
	_hurt_due = false
	_invoked = false
	if intent and tick >= ready_at:
		var root := _candidate(next_slot())
		var eligible := not world.dense and _ready(root)
		if world.dense:
			_density()
			return
		if not eligible:
			if root.has("unavailable"):
				unavailable(root.unavailable)
				return
			if spell.trigger == "auto": ready_at = tick+(1 if counts_steps else 6)
			var conditions := []
			for rid in rules(0,"cast"):
				var rule: Dictionary = d.rules[rid-1]
				if not root.slot or rule.branch.slot==root.slot: conditions.append(rule.get("condition","target"))
			var waiting: String = conditions[0] if conditions.size()==1 else "target"
			if tracks_owner and not has_route and waiting=="target": waiting = "walked"
			if not counts_steps or crossed_step: record("waiting",{"condition":waiting})
		elif world.room_for(Actions.launch_requests(self,root)):
			_launch(root)
	if world.dense: _density()

func _density() -> void:
	if _dense_tick: return
	_dense_tick = true
	# Do not refund an already-paid effect, remove other roots or poison
	# future casts. The next tick starts with a new complete search budget.
	unavailable("crowd_limit")

func unavailable(reason: String) -> void:
	if tick>unavailable_until or reason!=unavailable_reason:
		record("waiting",{"condition":reason})
	unavailable_reason = reason
	unavailable_until = tick+36

func stage_hostile(shot, before: Vector2, after: Vector2, contacts: Array) -> void:
	if stopped: return
	Dynamics.hostile(self, shot, before, after, contacts)

func resolve(item: Dictionary) -> void:
	if stopped or not world.valid(): return
	var h: int = item.body
	if not exists(h): return
	var b: Dictionary = bodies[h]
	if b.cutoff or b.born == tick: return
	if item.kind in ["bite","strike"]:
		Dynamics.wound(self,b,item)
		return
	if item.kind=="wall":
		Dynamics.reflect(self,b,item)
		return
	if item.kind=="warning":
		if b.has(item.event): return
		var seen: Array = item.detected.filter(func(foe):return world.targetable(-foe))
		if seen.size()<(3 if item.event=="surrounded" else 1): return
		b[item.event] = true
		var closest: int = seen.front()
		var e := event(b,item.event,closest,item.pos)
		e.time = item.time
		e.dir = Motion.direction(pos(closest)-item.pos,b.dir)
		record(item.event,{"id":b.id,"target":-closest,"pos":item.pos,"at":pos(closest),"count":seen.size()})
		dispatch(e)
		return
	if item.kind=="meet":
		if not exists(item.target) or spent(b,item.rule): return
		var other: Dictionary = bodies[item.target]
		if other.root!=b.root or other.cutoff or other.get("reclaimed",false): return
		var e := event(b,"meet",0,item.pos)
		e.time = item.time
		e.required = item.rule
		e.peer = item.target
		record("meet",{"id":b.id,"target":other.id,"pos":item.pos,"root":b.root,"time":item.time})
		dispatch(e)
		return
	if item.kind == "shield":
		if item.shot.done: return
		var e := event(b, "catch", 0, item.pos)
		e.damage = item.shot.damage
		e.time = item.time
		# The live claim is synchronous, never retained in a rule or a job.
		for rid in rules(b.type, "catch"):
			if item.shot.done: break
			if Actions.claim(self, roots[b.root], e, rid, item.shot): break
		return
	if item.kind == "return":
		if b.leg != "back": return
		b.leg = "rest"
		b.cutoff = true
		b.pos = Dynamics.home_site(self,b)
		b.bank_open = not Dynamics.to_launch(b)
		var arrival := {"id": h, "pos": b.pos, "pass": b.pass_id}
		if b.def.has("home"):
			arrival.origin = b.origin
			arrival.hero = world.caster
			arrival.destination = b.def.home.destination
		record("return",arrival)
		publish(event(b, "return", OWNER if b.bank_open else 0, b.pos))
		return
	if item.subject and not exists(item.subject): return
	if b.def.has("region") and item.event in ["contact","enter","stay"] and item.subject<0 and not Dynamics.contains(b,pos(item.subject),tick): return
	var e := event(b, item.event, item.subject, item.pos)
	e.time = item.time
	e.dir = item.get("dir", b.dir)
	e.encounter = item.get("encounter", 0)
	e.gate = item.kind == "gate"
	e.required = item.get("rule", 0)
	if item.event=="contact" and not e.gate and item.subject<0:
		# A lethal first touch can invalidate its child. A later contact
		# from this body is never a substitute for that first subject.
		if not b.has("first_foe"): b.first_foe = item.subject
		e.first_foe = b.first_foe
	# A physical touch is separate from a paid hit. At most one
	# non-executable presentation marker per instance, even on immunity.
	if item.event in ["contact","enter"] and not e.gate and item.subject<0 and not b.has("touched") and b.def.get("cue",{}).get("when")=="touch":
		b.touched = true
		record("touch",{"id":h,"pos":item.pos,"target":-item.subject,"recipient_at":pos(item.subject),"actor_at":b.pos})
	var before_hits: int = b.get("paid_hits",0)
	dispatch(e)
	if not exists(h): return
	if item.event == "exit":
		Effects.leave(self, b, item.subject)
	if item.event == "contact" and not e.gate and item.subject < 0:
		# Check the receipt before turning. A gated or immune touch, a
		# delayed burn and a hit by another body cannot turn this one.
		if b.leg=="out" and b.def.get("home",{}).get("turn")=="paid_hit" and b.get("paid_hits",0)>before_hits:
			observe(b.type,"hit_turn",h)
			Dynamics.turn(self,b,false,item.pos)
		if b.def.get("path", {}).get("kind") == "rebound" and not b.visited.has(item.subject):
			if b.def.has("handoff") and b.get("paid_hits",0)==before_hits: return
			Dynamics.bounce(self, b, item.subject, item.pos)

func finish() -> void:
	if stopped: return
	# Seal movement before displacements so impulses enter the next sweep.
	world.complete()
	for b in bodies.values():
		if b.gone or b.born >= tick or b.get("reclaimed",false): continue
		Dynamics.sample(self, b)
		if b.def.get("utility",{}).get("kind") in ["sanctuary","mend"]: Utility.occupy(self,roots[b.root],b)
		if b.get("capacity",0)>0 and (b.def.has("fetch") or (tick-b.born)%12==0): Utility.collect(self,roots[b.root],b)
		_timers(b)
	for root in roots.values():
		_root_timer(root, 0)
		if root.get("copy_at", -1) >= 0: _root_timer(root, 100)
	Effects.periodic(self)
	_due()
	_drain()
	if stopped: return
	var dying := []
	for b in bodies.values():
		if b.gone: continue
		if b.get("reclaimed",false):
			retire(b.id)
		elif tick >= b.end or ((b.get("outside",false) or b.get("wall_end",false)) and not rules(b.type,"miss").is_empty()):
			dying.append(b.id)
			if b.def.get("track", 0):
				roots[b.root].tracks[b.def.track].sealed = true
			if b.get("paid_hits",0)==0 and not rules(b.type,"miss").is_empty():
				record("miss",{"id":b.id,"pos":b.pos})
				publish(event(b,"miss",0,b.pos))
			if tick>=b.end:
				if monitor: monitor.note(b.id,"expired")
				if b.def.get("cue",{}).get("when")=="expiry": record("expiry",{"id":b.id,"pos":b.pos})
				publish(event(b, "expire", 0, b.pos))
		elif b.get("outside", false) or b.get("wall_end",false): retire(b.id)
	_drain()
	for id in dying: retire(id)
	_clean_links()
	for id in roots.keys():
		if tick >= roots[id].deadline:
			for h in roots[id].members.keys(): retire(h)
			Effects.clear_root(self, id)
			roots.erase(id)
			for key in coverage.keys():
				if key.x == id: coverage.erase(key)
	queue = queue.filter(_live_job)
	if world.dense: _density()
	if stopped: return
	var edges := 0
	for root in roots.values(): edges += root.edges.size()
	stats.peak_live = maxi(stats.peak_live, bodies.size() - edges)
	stats.peak_links = maxi(stats.peak_links, edges)
	stats.peak_queue = maxi(stats.peak_queue, queue.size())
	stats.peak_queries = maxi(stats.peak_queries, world.queries)
	stats.peak_tests = maxi(stats.peak_tests, world.target_tests)
	stats.peak_pieces = maxi(stats.peak_pieces, pieces)
	stats.peak_work = maxi(stats.peak_work, work)
	stats.peak_adjacency = maxi(stats.peak_adjacency, inspections)
	stats.peak_states = maxi(stats.peak_states, statuses.size())
	if pieces > C.AGGREGATE.pieces or inspections > C.AGGREGATE.adjacency: fail("GEOMETRY_LIMIT")

func step(press := false, damaged := false, hostiles := []) -> void:
	if stopped: return
	if press: invoke()
	if damaged: hurt()
	before_movement()
	move_player()
	resolve_practice(hostiles)

## Synthetic arenas share swept projectiles and the same chronological order.
## The live bridge additionally merges conventional gunfire and player hits.
func resolve_practice(hostiles: Array) -> float:
	if stopped: return 0
	var lost := 0.0
	var contacts := []
	stage(world.before, contacts)
	for shot in hostiles:
		stage_hostile(shot, shot.before, shot.after, contacts)
		var t := Grid.impact(shot.before - world.before, shot.after - world.caster, 24)
		if t < INF:
			contacts.append({"kind": "hostile", "time": Grid.time_key(t), "priority": 0,
				"source": shot.serial, "target": 0, "shot": shot})
	contacts.sort_custom(Grid.order)
	for item in contacts:
		if stopped: break
		if item.kind == "hostile":
			if item.shot.claim():
				var amount := absorb(item.shot.damage)
				world.hp -= amount
				if amount>0 and world.hp>0: hurt()
				lost += amount
		else: resolve(item)
	finish()
	world.facts.clear()
	return lost

func rules(type: int, name: String) -> Array:
	return spell.children.get(type, {}).get(name, [])

func spent(b: Dictionary, rid: int) -> bool:
	return not Actions.available(self,roots[b.root],rid,b.id)

func _candidate(slot: int) -> Dictionary:
	return {"id": planned_id(0), "born": tick, "deadline": tick + spell.bounds.last,
		"slot":slot, "first_picks":{}, "cast_ordinal":stats.casts,
		"origin": Motion.quantize(world.caster), "focus": Dynamics.Geometry.focus(world), "aim": Motion.direction(world.aim, world.heading),
		"members": {}, "edges": {}, "incident": {}, "tracks": {}, "slots": {}, "used": {},
		"per_rule": {}, "per_source": {}, "policies": {}, "visits": {}, "claimed": {},
		"copied": false, "copy_at": -1, "formations": 0, "hard": 0, "encounters": 0}

func _launch(root: Dictionary) -> void:
	unavailable_until = -1
	var id := next_id()
	var slot: int = root.slot
	roots[id] = root
	if counts_steps and crossed_step: root.stride = strides
	ready_at = tick + spell.cooldown
	stats.casts += 1
	last_launch = {"cast": id, "aim": root.aim, "tick": tick, "origin": root.origin}
	if _transition!="":
		root.stride_before = _last_walk
		root.stride_now = _walk_length
		last_launch.stride_before = _last_walk
		last_launch.stride_now = _walk_length
	if _weapon_due: last_launch.target = _weapon_due
	if slot: last_launch.slot = slot
	if root.has("stride"): last_launch.stride = strides
	record("cast", last_launch.duplicate())
	publish(_cast_event(root, 0, "cast"))

func _cast_event(root: Dictionary, type: int, name: String) -> Dictionary:
	var copied := type == 100
	return {"root": root.id, "source": 0, "type": type, "name": name,
		"pos": root.copy_origin if copied else root.origin, "dir": spell.copy_aim if copied else root.aim,
		"subject": 0, "gen": 0, "leg": "out", "pass_id": 0, "phase": 0, "role": 0, "parent": 0,
		"ordinal": 1, "time": 65536, "credit": "spell", "age": tick - root.born, "exclude": {},
		"routes": {}, "series": 0, "pulse": 0, "encounter": 0}

func event(b: Dictionary, name: String, subject: int, at: Vector2) -> Dictionary:
	return {"root": b.root, "source": b.id, "type": b.type, "name": name, "pos": at, "dir": b.dir,
		"subject": subject, "gen": b.gen, "leg": b.leg, "pass_id": b.pass_id, "phase": b.phase,
		"role": b.role, "parent": b.parent, "ordinal": b.ordinal, "time": 65536, "credit": b.credit,
		"age": tick - b.born, "exclude": b.exclude, "routes": b.routes, "series": b.series,
		"pulse": b.id, "encounter": 0}

# Each dispatch owns its selector, delivery reservation and gate. Pass
# gameplay facts to descendants, never routing state from the parent job.
func receipt(e: Dictionary, name: String, type: int, subject: int) -> Dictionary:
	var result := {"root":e.root, "source":e.source, "name":name, "type":type, "subject":subject,
		"pos":e.pos, "dir":e.dir, "gen":e.gen, "leg":e.leg, "pass_id":e.pass_id,
		"phase":e.phase, "role":e.role, "parent":e.parent, "ordinal":e.ordinal,
		"time":e.time, "credit":e.credit, "age":e.age, "exclude":e.exclude,
		"routes":e.routes, "series":e.series, "pulse":e.pulse, "encounter":0}
	if receipts and e.has("cause_chain"): result.cause_chain = e.cause_chain
	return result

func _root_timer(root: Dictionary, type: int) -> void:
	var age: int = tick - (root.born if type == 0 else root.copy_at)
	for rid in rules(type, "timer"):
		_scheduled(rid,age,root,type)

func _timers(b: Dictionary) -> void:
	for rid in rules(b.type, "timer"):
		_scheduled(rid,tick-b.born,b,b.type)
	for rid in rules(b.type, "distance"):
		var r: Dictionary = d.rules[rid-1]
		var last: Dictionary = b.progress.get(rid, {"at": 0, "tick": b.born - 6})
		if tick - last.tick >= 6 and b.travelled >= last.at + r.at:
			b.progress[rid] = {"at": last.at + r.at, "tick": tick}
			var e := event(b, "distance", 0, b.pos)
			e.required = rid
			publish(e)

func _scheduled(rid: int, age: int, source: Dictionary, type: int) -> void:
	var r: Dictionary = d.rules[rid-1]
	var offset: int = age - r.at
	if offset < 0 or offset and (not r.gap or offset % r.gap != 0): return
	var ordinal := 1 + floori(offset / float(maxi(1, r.gap)))
	if ordinal > r.repeat: return
	# Build the event only for the ticks on which this timer fires.
	var e := _cast_event(source,type,"timer") if type in [0,100] else event(source,"timer",0,source.pos)
	e.ordinal = ordinal
	e.series = rid
	e.required = rid
	publish(e)

func publish(e: Dictionary) -> void:
	_route(e,true)

func dispatch(e: Dictionary) -> void:
	_route(e,false)

func _listens(e: Dictionary, rid: int) -> bool:
	if e.get("required",0) and e.required!=rid: return false
	return e.get("gate",false)==(not Graph.named(d.rules[rid-1].actions,"transfer").is_empty())

# Physical events run synchronously. Receipts wait for the next layer.
# Both must select before *any* listener changes endpoints or severs an
# edge. Queued events and delayed deliveries never come back through here.
func _route(e: Dictionary, queued: bool) -> void:
	if stopped or not roots.has(e.root): return
	var listeners := rules(e.type,e.name)
	if queued and listeners.is_empty(): return
	# A threshold or periodic tick may be a shallow copy of another event.
	e.erase("linked")
	for rid in listeners:
		if d.rules[rid-1].select.kind!="connected" or not _listens(e,rid): continue
		if not Actions.available(self,roots[e.root],rid,e.source): continue
		if not Actions.snapshot_links(self,roots[e.root],rid,e):
			fail("LINK_ORIGIN")
			return
	if queued: _todo.append({"kind": "emit", "root": e.root, "event": e})
	else: _deliver_event(e)

func _deliver_event(e: Dictionary) -> void:
	if stopped or not roots.has(e.root): return
	if monitor: monitor.stamp(e,tick)
	for rid in rules(e.type, e.name):
		if not _listens(e,rid): continue
		# An empty selection is final. Do not reserve a delayed slot that
		# would block a later event with a real recipient.
		if e.has("linked") and e.linked.has(rid) and e.linked[rid].is_empty(): continue
		if e.source and not exists(e.source) and e.type > 0 and e.name not in ["arrival", "expire"]: continue
		if not roots.has(e.root): return
		Actions.schedule(self, roots[e.root], rid, e)

func enqueue(job: Dictionary) -> void:
	if stopped: return
	if job.due <= tick:
		_todo.append(job)
		return
	if queue.size() >= C.AGGREGATE.queued:
		fail("QUEUE_LIMIT")
		return
	_order += 1
	job.order = _order
	queue.append(job)

func _live_job(job: Dictionary) -> bool:
	if not roots.has(job.root) or job.due > roots[job.root].deadline: return false
	if job.kind == "hop":
		if not exists(job.dest): return false
		if job.from and (not exists(job.from) or not exists(job.via)):
			if job.dest > 0: bodies[job.dest].lit = "cold"
			return false
	return true

func _due() -> void:
	var pending := []
	var due := []
	for job in queue:
		if not _live_job(job): continue
		if job.due <= tick: due.append(job)
		else: pending.append(job)
	queue = pending
	due.sort_custom(func(a, b):
		if a.due != b.due: return a.due < b.due
		if a.root != b.root: return a.root < b.root
		if a.kind != b.kind: return a.kind < b.kind
		if a.kind == "hop" and a.dest != b.dest: return a.dest < b.dest
		return a.order < b.order)
	_todo.append_array(due)

func _facts() -> void:
	while _fact < world.facts.size():
		var fact: Dictionary = world.facts[_fact]
		_fact += 1
		if fact.boss: continue
		var name := "arena_death" if fact.kind == "death" else "arena_birth"
		for b in bodies.values():
			if follows_sites and b.def.has("visits") and not b.gone and b.born<tick and name=="arena_death":
				# Copy only a defeat serial and a bounded world position. No
				# enemy handle, reward, resurrection or reaction at storage.
				if b.sites_seen.size()<b.def.visits and not b.sites_seen.has(fact.enemy) and fact.get("credit","")!="ally" and b.pos.distance_squared_to(fact.pos)<=480*480:
					b.sites_seen[fact.enemy] = true
					var site := Dynamics.Geometry.safe(fact.pos)
					b.waypoints.append({"pos":site,"defeat":fact.enemy,"tick":tick})
					record("remember",{"id":b.id,"target":fact.enemy,"pos":site,"from":b.pos})
			if rules(b.type, name).is_empty() or b.born >= tick or b.gone: continue
			if not Dynamics.contains(b, fact.pos, tick): continue
			var e := event(b, name, -fact.enemy, fact.pos)
			e.silhouette = fact.get("silhouette", "fast")
			e.credit = fact.get("credit", "any")
			e.defeat = fact.enemy
			e.time = fact.get("time", 65536)
			publish(e)

func _drain() -> void:
	_facts()
	var layer := 0
	while not _todo.is_empty() and not stopped:
		layer += 1
		if layer > 20:
			fail("DEPTH")
			return
		var current := _todo
		_todo = []
		for job in current:
			if stopped or not world.valid(): return
			if not roots.has(job.root): continue
			var root: Dictionary = roots[job.root]
			match job.kind:
				"emit": _deliver_event(job.event)
				"hop": Links.arrive(self, root, job)
				"delivery": Actions.deliver(self, root, job.rid, job.event)
				"copy":
					if job.handle and not exists(job.handle): continue
					root.copy_at = tick
					root.copy_origin = pos(job.handle) if job.handle else job.point
					record("copy", {"pos": root.copy_origin, "snapshot": spell.copy_id})
					publish(_cast_event(root, 100, "cast"))
		_clean_links()
		_facts()

func _clean_links() -> void:
	for root in roots.values():
		for edge in root.edges.values():
			if not exists(edge.a) or not exists(edge.b) or pos(edge.a).distance_to(pos(edge.b)) > edge.def.span:
				retire(edge.id)

func retire(id: int) -> void:
	if not bodies.has(id) or _retiring.has(id): return
	_retiring[id] = true
	var b: Dictionary = bodies[id]
	var root: Dictionary = roots[b.root]
	b.gone = true
	if b.def.has("ramp"): Progress.settle_swing(self,b)
	if b.carried: Effects.release(self, -b.carried, false)
	if b.def.kind == "link": Links.remove(root, b)
	for edge in root.incident.get(id, []).duplicate(): retire(edge)
	Effects.lost(self, b)
	root.members.erase(id)
	bodies.erase(id)
	_retiring.erase(id)
	record("retire", {"id": id, "pos": b.pos, "type": b.type})
