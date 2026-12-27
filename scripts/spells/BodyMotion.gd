extends RefCounted
## One definition may produce any number of independently moving instances.
## Each step yields an ordered list of *continuous* segments for sensing.
const Geometry := preload("res://scripts/spells/SpellGeometry.gd")
const Motion := preload("res://scripts/spells/SpellMotion.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Links := preload("res://scripts/spells/InstanceLinks.gd")
const Grid := preload("res://scripts/spells/SpatialIndex.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Utility := preload("res://scripts/spells/SpellUtility.gd")
const Progress := preload("res://scripts/spells/SpellProgress.gd")

static func build(engine, root: Dictionary, type: int, e: Dictionary, at: Vector2,
		dir: Vector2, frame: int, gen: int, id: int) -> Dictionary:
	var def: Dictionary = engine.d.bodies[type-1]
	var m: Dictionary = def.get("path", {})
	var center := at
	var initial := at
	if frame: center = engine.pos(frame)
	var local := at - center
	var approaching: bool = m.get("approach", 0) > 0
	if m.get("kind") in ["orbit", "spiral"]:
		if approaching: local = Vector2.ZERO
		else: initial = Motion.curve(at, dir.angle(), m, 0,def.get("curve",""))
	if m.get("kind") == "playback":
		initial = root.tracks[m.track].points.back().pos
	if def.kind == "blade":
		initial = Motion.pose(at, dir.angle(), m.kind, def.shape, 0)
	initial = Motion.quantize(initial)
	if def.has("walls"):
		var safe := World.ARENA.grow(-float(def.shape.radius))
		initial = initial.clamp(safe.position,safe.end)
	return {"id": id, "root": root.id, "type": type, "def": def,
		"born": engine.tick, "end": engine.tick + def.life, "gen": gen, "frame": frame,
		"parent": e.source, "series": e.series, "ordinal": e.ordinal, "credit": "ally" if e.credit == "ally" else "spell",
		"pos": initial, "before": initial, "origin": at, "center": center+local, "local": local,
		"dir": dir, "base": dir.angle(), "old_center": center+local, "approach": approaching,
		"angle_at": engine.tick, "visited": {}, "exclude": e.exclude.duplicate(), "lock": 0, "retargets": 0,
		"role": 0, "phase": 0, "leg": "out", "pass_id": 0, "trip_at": engine.tick, "bank_open": false,
		"carried": 0, "banks": {}, "pips": 0, "lit": "cold", "gone": false, "cutoff": false,
		"progress": {}, "travelled": 0.0, "pieces": [], "trail": [initial], "inside": {},
		"routes": e.routes.duplicate(), "recorded": false, "formation": 0, "outside": false,
		"updated": engine.tick, "frozen": false, "detached": false, "discontinuous": false}

static func install(engine, root: Dictionary, b: Dictionary) -> void:
	if engine.monitor: engine.monitor.birth(b,root,engine.spell.outline_changes)
	root.members[b.id] = true
	engine.bodies[b.id] = b
	if b.def.kind == "link": Links.attach(root, b)
	if b.def.has("visits"):
		b.sites_seen = {}
		b.waypoints = []
	if b.def.has("vitality"):
		b.hp = float(b.def.vitality)
		b.next_bite = {}
	if b.def.get("track", 0):
		root.tracks[b.def.track] = {"points": [{"pos": b.pos, "dir": b.dir, "at": 0,
			"fraction": 0, "jump": false}], "sealed": false}
	engine.record("spawn", {"id": b.id, "pos": b.pos, "type": b.type, "gen": b.gen,
		"parent": b.parent, "ordinal": b.ordinal, "credit": b.credit, "dir": b.dir})
	if b.has("pair"):
		b.pulled = {}
		engine.record("pair",{"id":b.id,"pos":b.pos,"first":-b.pair[0],"second":-b.pair[1]})
	if b.def.has("layout"):
		engine.record("formation",{"id":b.id,"index":b.index,"count":b.total,"pos":b.pos,"dir":b.dir})
		engine.observe(b.type,b.def.layout)
	if b.has("goal"):
		engine.record("destination",{"id":b.id,"pos":b.pos,"at":b.goal,"target":-b.selected,"duration":b.airtime}.merged(b.get("rank",{})))
	if b.has("site_from"):
		var placement := {"id":b.id,"pos":b.pos,"from":b.site_from,"target":-b.selected}.merged(b.get("rank",{}))
		if b.has("site_foe"): placement.at = b.site_foe
		engine.record("placed",placement)
		if b.pos.distance_to(b.site_from)>4: engine.observe(b.type,"placed",b.id)
	if b.parent>0 and engine.exists(b.parent):
		var parent: Dictionary = engine.bodies[b.parent]
		if not parent.has("emissions"): parent.emissions = {}
		var first: Dictionary = parent.emissions.get(b.type,{})
		if first.is_empty(): parent.emissions[b.type] = {"at":engine.tick,"pos":parent.pos}
		elif engine.tick>first.at and parent.pos.distance_squared_to(first.pos)>=64:
			engine.observe(b.type,"moving_emission",b.id)
	if b.has("trigger_foe"):
		engine.record("bind_target",{"id":b.id,"parent":b.parent,"target":-b.trigger_foe,"pos":b.pos})
	if b.def.has("utility"): Utility.start(engine,root,b)

static func legal_frame(engine, b: Dictionary, frame: int) -> bool:
	for depth in range(5):
		if not frame: return true
		if frame == b.id or not engine.exists(frame): return false
		if frame < 0: return true
		frame = engine.bodies[frame].frame
	return false

# A launch point is immutable world space, even for a child born
# far from the player. Keep the swept test, steering and final snap
# in the same frame. The regular return follows the moving hero.
static func to_launch(b: Dictionary) -> bool:
	return b.def.get("home",{}).get("destination")=="launch"

static func home_site(engine,b: Dictionary,previous := false) -> Vector2:
	if to_launch(b): return b.origin
	return engine.world.before if previous else engine.world.caster

static func turn(engine, b: Dictionary, depart: bool, at: Vector2) -> void:
	b.leg = "out" if depart else "back"
	b.pass_id += 1
	b.pos = at
	b.trip_at = engine.tick
	b.lock = 0
	b.cutoff = true
	b.bank_open = false
	if depart:
		b.dir = engine.world.heading
		b.visited.clear()
		b.retargets = 0
		if b.def.path.kind == "sortie": _seek(engine, b, b.def.path, true)
	else: b.dir = Motion.direction(home_site(engine,b) - b.pos, -b.dir)
	b.inside.clear()
	engine.record("depart" if depart else "turn", {"id": b.id, "pos": at, "pass": b.pass_id})
	if not depart: engine.publish(engine.event(b, "turn", 0, at))

static func _seek(engine, b: Dictionary, m: Dictionary, immediate := false) -> void:
	var guidance: Dictionary = b.def.get("guidance",{})
	var fixed: bool = guidance.get("contact")=="locked" and b.def.path.kind!="rebound"
	if not engine.exists(b.lock) or b.pos.distance_to(engine.pos(b.lock)) > m.reach:
		b.lock = 0
		# A committed pursuer never adopts an unmarked bystander when the
		# selected enemy dies or leaves range. Rebounds explicitly change legs.
		if fixed and b.has("committed"): return
		if b.retargets > 4: return
		var skip: Dictionary = b.exclude.duplicate()
		skip.merge(b.visited)
		var picks: Array = []
		if b.def.get("recipient")=="same_foe":
			if engine.exists(b.trigger_foe) and b.pos.distance_to(engine.pos(b.trigger_foe))<=m.reach:
				picks.append(b.trigger_foe)
		else:
			var order: String = guidance.get("order","nearest")
			picks = engine.world.pick(b.pos,m.reach,2 if order in ["strongest","largest","smallest"] else 1,order,skip)
			if order in ["strongest","largest","smallest"]: Geometry.rank(engine,b,picks,order)
		if not picks.is_empty():
			b.lock = picks[0]
			if fixed: b.committed = b.lock
			b.retargets += 1
			if m.turn>0:
				engine.observe(b.type,"homing",b.id)
				if not guidance.is_empty() or b.def.get("cue",{}).get("when")=="acquire":
					engine.record("acquire",{"id":b.id,"pos":b.pos,"target":-b.lock,"at":engine.pos(b.lock)}.merged(b.get("rank",{})))
				# A locked attack first commits to the selected target, then steers.
				if guidance.get("contact")=="locked": immediate = true
	if b.lock:
		var desired := Motion.direction(engine.pos(b.lock) - b.pos, b.dir)
		b.dir = desired if immediate else Motion.steer(b.dir, desired, m.turn)

static func bounce(engine, b: Dictionary, target: int, at: Vector2) -> void:
	b.pos = at
	b.visited[target] = true
	b.cutoff = true
	b.lock = 0
	if b.visited.size() >= b.def.path.legs:
		engine.retire(b.id)
		return
	if b.def.has("handoff"):
		b.holder = target
		b.depart_at = engine.tick+b.def.handoff
		engine.record("attach",{"id":b.id,"target":-target,"duration":b.def.handoff,"pos":at})
		return
	_seek(engine, b, b.def.path, true)
	if not b.lock:
		engine.retire(b.id)
		return
	b.pass_id += 1
	engine.record("rebound", {"id": b.id, "pos": at, "target": -b.lock, "dir": b.dir})

static func _path(engine, b: Dictionary, m: Dictionary, age: int) -> void:
	var speed: float = b.get("earned_speed",m.get("speed",0)) / 60.0
	if b.frozen: return
	if b.has("goal"):
		Geometry.advance(engine,b,age)
		return
	if b.has("holder"):
		if engine.tick<b.depart_at:
			if engine.exists(b.holder): b.pos = engine.pos(b.holder)
			return
		_seek(engine,b,m,true)
		if not b.lock: return
		b.pass_id += 1
		b.previous_foe = b.holder
		b.erase("holder")
		engine.record("rebound",{"id":b.id,"pos":b.pos,"source":-b.previous_foe,"target":-b.lock,"dir":b.dir})
	if b.def.has("walls"):
		_advance_to_wall(b,wall_speed(b)/60.0)
		return
	if b.detached:
		b.pos += b.dir * b.detach_speed
		return
	if b.leg == "back":
		b.dir = Motion.direction(home_site(engine,b) - b.pos, -b.dir)
		b.pos = b.pos.move_toward(home_site(engine,b), speed)
		return
	if b.leg == "rest":
		b.pos = home_site(engine,b)
		return
	var carry: Vector2 = b.center - b.old_center
	if b.has("stage"):
		match b.stage:
			"dwell":
				b.pos += carry
				return
			"straight","homing":
				if b.stage=="homing": _seek(engine,b,{"reach":480,"turn":540})
				b.pos += carry + b.dir * speed
				return
	match m.kind:
		"fixed": b.pos = b.center
		"line", "return": b.pos += carry + b.dir * speed
		"seek", "sortie", "rebound":
			# A plain bounce redirects once at impact. Only guided legs track.
			if m.turn>0: _seek(engine, b, m)
			b.pos += carry + b.dir * speed
		"follow":
			if b.def.has("fetch") and Utility.seek_drop(engine,b,speed): return
			if b.def.has("visits") and not b.waypoints.is_empty():
				var site: Dictionary = b.waypoints.front()
				b.pos = b.pos.move_toward(site.pos,speed)
				if b.pos.is_equal_approx(site.pos):
					b.waypoints.pop_front()
					engine.record("visited",{"id":b.id,"target":site.defeat,"pos":b.pos,"duration":engine.tick-site.tick})
					engine.publish(engine.event(b,"visited",0,b.pos))
				return
			var behind: Vector2 = engine.world.heading * m.distance * maxi(1, b.formation)
			var target: Vector2 = b.center - behind
			if b.formation: target = engine.world.caster - behind
			target = target.clamp(World.ARENA.position + Vector2(12,12), World.ARENA.end - Vector2(12,12))
			b.pos = b.pos.move_toward(target, speed)
		"spiral", "orbit":
			if b.approach:
				var dir: Vector2 = b.entry_axis if b.has("entry_axis") else Motion.direction(b.pos-b.center,b.dir)
				var desired: Vector2 = b.center + dir*m.radius
				var remaining := maxi(1,b.get("entry_due",engine.tick)-engine.tick+1)
				var step: float = m.approach/60.0
				if remaining>1: step = minf(step,b.pos.distance_to(desired)/remaining)
				b.pos = b.pos.move_toward(desired,step)
				if remaining==1 and b.pos.distance_to(desired) <= 0.01:
					b.approach = false
					b.angle_at = engine.tick
					b.base = dir.angle()
					if engine.monitor and b.frame<0 and b.frame!=engine.OWNER and b.origin.distance_to(b.pos)>16:
						engine.monitor.note(b.id,"approached_orbit")
					engine.record("orbit", {"id": b.id, "pos": b.pos, "anchor": b.frame})
			else:
				var start_radius: float = b.get("orbit_radius",m.radius)
				var shifts: bool = b.def.has("orbit_shift")
				var shape := m
				if shifts:
					# Smooth radial displacement of the same instance. Bound
					# the chord error using the largest endpoint of this tick.
					var next: float = m.radius
					if engine.still_ticks==0:
						next = m.radius+48 if b.def.orbit_shift=="out" else maxf(24,m.radius-48)
					b.orbit_radius = move_toward(start_radius,next,3.0)
					if b.orbit_radius!=start_radius and b.orbit_radius==next:
						engine.record("orbit_shift",{"id":b.id,"radius":next,"pos":b.pos,"value":int(engine.still_ticks==0)})
						if engine.still_ticks==0: b.reached_running = true
						elif b.get("reached_running",false):
							engine.observe(b.type,"moving_orbit")
							engine.observe(b.type,"widen_running" if b.def.orbit_shift=="out" else "narrow_running",b.id)
					shape = m.duplicate()
					shape.radius = maxf(start_radius,b.orbit_radius)
				var count := Motion.substeps(shape, b.def.life,b.def.get("curve",""))
				for i in range(1, count+1):
					var t := i / float(count)
					var point: Vector2 = b.old_center.lerp(b.center, t)
					if shifts: shape.radius = lerpf(start_radius,b.orbit_radius,t)
					var out := Motion.curve(point, b.base, shape, engine.tick - b.angle_at - 1.0 + t,b.def.get("curve",""))
					_piece(b, Motion.quantize(out), (i-1.0)/count, t)
		"swing", "thrust":
			var c: Dictionary = b.get("blade",b.def.shape)
			var progress := clampf((age - c.windup)/float(c.active), 0.0, 1.0)
			b.pos = Motion.pose(b.center, b.base, m.kind, c, 1.0-progress if b.get("reverse",false) else progress)
			if b.def.has("hinge") and age==c.windup+c.active:
				engine.record("close",{"id":b.id,"pos":b.pos,"reverse":b.reverse})
				engine.observe(b.type,"hinge")
		"playback":
			var samples: Array = engine.roots[b.root].tracks[m.track].points
			var step: int = b.def.life - age + 1
			for i in range(samples.size()-1, 0, -1):
				var point: Dictionary = samples[i]
				if point.at != step: continue
				var previous: Dictionary = samples[i-1]
				if point.jump:
					b.pos = previous.pos
					b.discontinuous = true
					b.trail.clear()
					b.inside.clear()
					engine.record("jump", {"id": b.id, "from": point.pos, "pos": b.pos})
				else:
					_piece(b, previous.pos, 1.0-point.fraction/65536.0, 1.0)
				b.dir = -previous.dir

static func _piece(b: Dictionary, at: Vector2, t0: float, t1: float) -> void:
	b.pieces.append({"a": b.pos, "b": at, "t0": t0, "t1": t1})
	b.pos = at

# Move the coordinate frame, never the swept path. Resolve parent and
# endpoint translations first so the result is independent of creation
# order. Bodies spawned after the exchange already use the new frame.
static func shift_frames(engine, shifts: Dictionary) -> void:
	for id in engine.bodies: _shift(engine,id,shifts)

static func _shift(engine, id: int, shifts: Dictionary) -> Vector2:
	if shifts.has(id): return shifts[id]
	if id<=0 or not engine.bodies.has(id): return Vector2.ZERO
	shifts[id] = Vector2.ZERO
	var b: Dictionary = engine.bodies[id]
	var delta := Vector2.ZERO
	if b.def.kind=="link":
		var left := _shift(engine,b.a,shifts)
		var right := _shift(engine,b.b,shifts)
		if left==Vector2.ZERO and right==Vector2.ZERO: return Vector2.ZERO
		b.pa += left
		b.pb += right
		b.inside.clear()
		delta = (left+right)*0.5
	elif b.def.kind!="point" and b.leg!="back" and not b.approach and b.def.path.kind not in ["follow","playback"]:
		if b.leg=="rest" and to_launch(b): return Vector2.ZERO
		delta = _shift(engine,engine.OWNER if b.leg=="rest" else b.frame,shifts)
	if delta.is_zero_approx(): return Vector2.ZERO
	var prior: Vector2 = b.pos
	b.pos = Motion.quantize(b.pos+delta)
	delta = b.pos-prior
	b.center += delta
	b.old_center += delta
	b.before = b.pos
	b.inside.clear()
	b.trail = [b.pos]
	b.discontinuous = true
	shifts[id] = delta
	if b.def.get("track",0):
		var sample_point: Dictionary = engine.roots[b.root].tracks[b.def.track].points.back()
		sample_point.pos = b.pos
		sample_point.jump = sample_point.at > 0
	return delta

static func move(engine, b: Dictionary) -> void:
	if b.updated == engine.tick or b.gone: return
	b.updated = engine.tick
	if b.def.has("ramp"): Progress.advance(engine,b)
	b.before = b.pos
	b.old_center = b.center
	b.pieces.clear()
	b.cutoff = false
	b.recorded = false
	b.discontinuous = false
	if b.def.kind == "link":
		if not engine.exists(b.a) or not engine.exists(b.b):
			engine.retire(b.id)
			return
		for endpoint in [b.a, b.b]:
			if endpoint > 0: move(engine, engine.bodies[endpoint])
		if b.gone: return
		b.old_a = b.pa
		b.old_b = b.pb
		b.pa = engine.pos(b.a)
		b.pb = engine.pos(b.b)
		if b.pa.distance_to(b.pb) > b.def.span:
			engine.retire(b.id)
			return
		b.pos = Motion.quantize(b.pa.lerp(b.pb,0.5))
		engine.pieces += 1
		return
	if b.def.kind == "point": return
	if b.frame > 0 and engine.exists(b.frame): move(engine, engine.bodies[b.frame])
	if b.frame and not engine.exists(b.frame):
		match b.def.loss:
			"expire":
				engine.retire(b.id)
				return
			"freeze": b.frozen = true
			"detach":
				b.detached = true
				b.detach_speed = b.get("speed", 0.0)
		b.frame = 0
	if b.frame: b.center = Motion.quantize(engine.pos(b.frame) + b.local)
	var age: int = engine.tick - b.born
	var start: Vector2 = b.pos
	_path(engine, b, b.def.path, age)
	if b.pieces.is_empty():
		var end := Motion.quantize(b.pos)
		b.pos = start
		_piece(b, end, 0, 1)
	b.speed = b.pieces.back().a.distance_to(b.pos)
	if b.has("measure_rate"): Progress.measured_step(engine,b)
	if not b.def.has("walls") and not b.pos.is_equal_approx(b.pieces.back().a):
		b.dir = Motion.direction(b.pos - b.pieces.back().a, b.dir)
	engine.pieces += b.pieces.size()
	b.outside = b.def.kind == "shot" and not World.ARENA.has_point(b.pos)

# Accumulate signed angle around the actual moving anchor. Cancellation,
# a lost reference and an early touch cannot produce a completed circuit.
static func _lap(engine, b: Dictionary) -> void:
	if b.get("ended_lap",false) or b.def.has("curve") or b.approach: return
	if b.cutoff or b.detached or b.discontinuous or (b.frame and b.frame!=engine.OWNER and not engine.exists(b.frame)):
		b.ended_lap = true
		return
	var ray: Vector2 = b.pos-b.center
	if absf(ray.length()-b.def.path.radius)>0.1:
		b.ended_lap = true
		return
	var bearing := ray.angle()
	var swept: float = angle_difference(b.get("last_ray",b.base),bearing)
	b.last_ray = bearing
	var projected := swept*signf(float(b.def.path.angular))
	if projected< -0.0001 or projected>deg_to_rad(absf(float(b.def.path.angular))/60.0)+0.001:
		b.ended_lap = true
		return
	b.wound_angle = b.get("wound_angle",0.0)+projected
	if b.wound_angle<TAU-0.0001: return
	b.ended_lap = true
	var who: int = b.frame if b.frame<0 and b.frame!=engine.OWNER else 0
	if engine.rules(b.type,"lap").is_empty():
		if engine.monitor: engine.monitor.note(b.id,"full_turn")
		return
	engine.record("lap",{"id":b.id,"target":-who,"pos":b.pos,"at":b.center,"degrees":rad_to_deg(b.wound_angle),"duration":engine.tick-b.born})
	engine.publish(engine.event(b,"lap",who,b.center))

static func sample(engine, b: Dictionary) -> void:
	if b.def.kind in ["point", "link"]: return
	var delta := 0.0
	for piece in b.pieces: delta += piece.a.distance_to(piece.b)
	if b.cutoff: delta = b.get("entry", b.pos).distance_to(b.before)
	b.travelled += delta
	var mode: String = b.def.path.kind
	if engine.monitor: engine.monitor.movement(b,mode,engine.tick-b.born)
	if mode=="orbit" and b.travelled>=24: engine.observe(b.type,"orbit_arc")
	if mode=="orbit" and (engine.monitor or not engine.rules(b.type,"lap").is_empty()): _lap(engine,b)
	if (mode=="follow" or (mode=="fixed" and b.frame==engine.OWNER)) and b.travelled>=12:
		engine.observe(b.type,"follow_motion")
	if b.discontinuous: b.trail.clear()
	b.trail.append(b.pos)
	while b.trail.size() > b.def.shape.get("points", 8): b.trail.pop_front()
	if b.def.track and not b.recorded:
		var points: Array = engine.roots[b.root].tracks[b.def.track].points
		points.append({"pos": b.pos, "dir": b.dir, "at": engine.tick-b.born, "fraction": 65536, "jump": false})
	if b.leg=="out" and b.def.get("home",{}).get("turn")=="paid_hit": return
	if b.def.path.kind == "sortie":
		if b.leg == "back" and engine.tick-b.trip_at >= b.def.path.back:
			engine.retire(b.id)
		elif b.leg == "out" and engine.tick-b.trip_at >= b.def.path.out: turn(engine, b, false, b.pos)
	if b.def.path.kind == "return" and b.leg == "out" and engine.tick - b.trip_at == b.def.path.age:
		turn(engine, b, false, b.pos)
	if b.def.has("steps") and b.leg=="out":
		for step in b.def.steps:
			if engine.tick-b.born!=step.age: continue
			b.stage = step.motion
			b.lock = 0
			engine.record("stage",{"id":b.id,"pos":b.pos,"motion":step.motion,"age":step.age})
			if step.motion=="return": turn(engine,b,false,b.pos)

static func route(engine, root: Dictionary, b: Dictionary, entry: int, group: int) -> Dictionary:
	if not engine.exists(entry) or b.routes.size() >= 2 or b.cutoff: return {}
	for edge in Links.incident(root, entry, group):
		var link: Dictionary = root.edges[edge]
		if link.def.relation != "pair" or b.routes.has(edge): continue
		var exit := Links.other(link, entry)
		if exit <= 0 or not engine.exists(exit): continue
		var a: Dictionary = engine.bodies[entry]
		var k: Dictionary = engine.bodies[exit]
		if not a.def.get("shape",{}).has("radius") or not k.def.get("shape",{}).has("radius"): continue
		if a.phase != k.phase or a.pos.distance_to(k.pos) > link.def.span: continue
		var dir: Vector2 = b.dir.rotated(k.base-a.base)
		var distance: float = k.def.shape.radius + b.def.shape.get("radius", 0)+1
		var end := Motion.quantize(k.pos+dir*distance)
		if not World.ARENA.has_point(end) or end.distance_to(a.pos) <= a.def.shape.radius: continue
		return {"edge": edge, "exit": exit, "end": end, "dir": dir}
	return {}

static func transfer(engine, b: Dictionary, route: Dictionary, e: Dictionary) -> void:
	b.routes[route.edge] = true
	b.entry = e.pos
	var prior: Vector2 = b.before
	b.pos = route.end
	shift_frames(engine,{b.id: b.pos-prior})
	b.dir = route.dir
	b.cutoff = true
	b.discontinuous = true
	b.outside = false
	b.inside.clear()
	b.trail.clear()
	if b.def.track:
		var points: Array = engine.roots[b.root].tracks[b.def.track].points
		var age: int = engine.tick-b.born
		points.append({"pos": e.pos, "dir": e.dir, "at": age, "fraction": e.time, "jump": false})
		points.append({"pos": b.pos, "dir": b.dir, "at": age, "fraction": e.time, "jump": true})
		b.recorded = true
	if engine.receipts: engine.receipts.transfer(route.exit,route.edge)
	engine.record("transfer", {"id": b.id, "from": e.pos, "pos": b.pos, "exit": route.exit})
	engine.publish(engine.event(b, "transfer", route.exit, b.pos))


# Each wall contact owns a time in the same ledger as hostile bullets and
# foe contacts. Hold at the boundary for the remainder of this tick. The
# resolved reflection supplies the next step's heading. A corner is one event.
static func _advance_to_wall(b: Dictionary, speed: float) -> void:
	var safe := World.ARENA.grow(-float(b.def.shape.radius))
	b.erase("wall_hit")
	var from: Vector2 = b.pos
	var delta: Vector2 = b.dir * speed
	var ratios := Vector2(INF,INF)
	for axis in 2:
		if absf(delta[axis])<0.00001: continue
		var limit: float = safe.end[axis] if delta[axis]>0 else safe.position[axis]
		ratios[axis] = maxf(0.0,(limit-from[axis])/delta[axis])
	var fraction := minf(ratios.x,ratios.y)
	if fraction>1.0:
		b.pos += delta
		return
	var axes := Vector2.ZERO
	var point := Motion.quantize(from+delta*fraction).clamp(safe.position,safe.end)
	for axis in 2:
		if absf(ratios[axis]-fraction)<0.00001:
			axes[axis] = signf(delta[axis])
			point[axis] = safe.end[axis] if delta[axis]>0 else safe.position[axis]
	if fraction>0.0: _piece(b,point,0.0,fraction)
	if fraction<1.0: _piece(b,point,fraction,1.0)
	b.wall_hit = {"kind":"wall","time":Grid.time_key(fraction),"priority":8,"source":b.id,
		"target":0,"body":b.id,"axes":axes,"pos":point,"dir":b.dir}

static func reflect(engine, b: Dictionary, item: Dictionary) -> void:
	if not b.has("wall_hit"): return
	b.erase("wall_hit")
	var done: int = b.get("reflections",0)
	var active: bool = done<b.def.walls.bounces
	if active:
		b.reflections = done+1
		b.boost = b.get("boost",0)+1
		b.dir = item.dir
		for axis in 2:
			if item.axes[axis]!=0.0: b.dir[axis] *= -1.0
		b.pass_id += 1
	else:
		b.frozen = true
		b.wall_end = true
	if engine.monitor and active and wall_speed(b)>b.def.path.speed: engine.monitor.note(b.id,"wall_gain")
	engine.record("wall",{"id":b.id,"pos":item.pos,"axes":item.axes,"ordinal":done+1,
		"out":b.dir if active else Vector2.ZERO,"speed":wall_speed(b) if active else 0})
	var signal_event: Dictionary = engine.event(b,"wall",0,item.pos)
	signal_event.time = item.time
	engine.publish(signal_event)

static func wall_speed(b: Dictionary) -> float:
	return minf(900.0,b.def.path.speed*(1.0+b.def.walls.gain*0.01*b.get("boost",0)))
