extends "res://scripts/spells/BodyMotion.gd"
## Build an immutable contact snapshot. Commit checks the live pair again.
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const SENSE := ["contact", "enter", "exit", "stay", "cross", "coverage"]
const PRIORITY := {"exit": 3, "contact": 4, "enter": 5, "cross": 6, "stay": 7, "coverage": 8}

static func _radius(b: Dictionary, tick: int) -> float:
	var shape: Dictionary = b.def.shape
	if b.has("earned_radius"): return b.previous_radius if tick<b.updated else b.earned_radius
	if shape.kind == "annulus":
		return lerpf(shape.start, shape.end, clampf((tick-b.born)/float(b.def.life), 0, 1))
	return shape.get("radius", shape.get("width", 0))

static func contains(b: Dictionary, point: Vector2, tick: int) -> bool:
	var distance: float = b.pos.distance_to(point)
	var r := _radius(b, tick)
	if b.def.get("region")=="outside": return distance>Graph.Options.boundary(b.def) and distance<=r
	if b.def.shape.kind == "annulus": return absf(distance - r) <= b.def.shape.width
	return distance <= r

static func _item(contacts: Array, b: Dictionary, h: int, name: String, t: float,
		at: Vector2, dir: Vector2, encounter := 0, required := 0) -> void:
	contacts.append({"time": Grid.time_key(t), "priority": PRIORITY[name], "kind": "sense",
		"source": b.id, "target": absi(h), "body": b.id, "subject": h, "event": name,
		"pos": Motion.quantize(at), "dir": dir, "encounter": encounter,
		"rule": required, "order": contacts.size()})

static func _link(engine, b: Dictionary, contacts: Array) -> void:
	# Rebuild a sparse map from this tick's eligible candidates only.
	# Missing targets, dead lines and discontinuities break continuity.
	var previous: Dictionary = b.get("on_line",{})
	b.erase("on_line")
	var root: Dictionary = engine.roots[b.root]
	if b.def.sense_until and engine.tick-root.born >= b.def.sense_until: return
	if b.pa == b.pb or b.lit != "cold": return
	var low: Vector2 = b.pa.min(b.old_a).min(b.pb).min(b.old_b)
	var high: Vector2 = b.pa.max(b.old_a).max(b.pb).max(b.old_b)
	var pad: Vector2 = Vector2.ONE*b.def.width
	var events: Dictionary = engine.spell.children[b.type]
	var crossing := events.has("cross")
	var occupancy := events.has("contact") or events.has("enter") or events.has("exit") or events.has("stay")
	if not crossing and not occupancy: return
	var fixed: bool = b.pa == b.old_a and b.pb == b.old_b
	var axis: Vector2 = b.pb-b.pa
	var old_axis: Vector2 = b.old_b-b.old_a
	if crossing and not fixed:
		for h in [b.a,b.b]:
			if not engine.exists(h): return
			var prev: Vector2 = b.old_a if h==b.a else b.old_b
			if h==engine.OWNER and not prev.is_equal_approx(engine.world.before): crossing = false
			elif h>0 and engine.bodies[h].discontinuous: crossing = false
			elif h<0 and h!=engine.OWNER and not prev.is_equal_approx(engine.world.foes[-h].previous): crossing = false
	for id in engine.world.candidates(low-pad, high+pad, false):
		if -id == b.a or -id == b.b or not engine.world.foes.has(id): continue
		var f: Dictionary = engine.world.foes[id]
		var start := old_axis.cross(f.previous-b.old_a) if crossing else 0.0
		var end := axis.cross(f.pos-b.pa) if crossing else 0.0
		var may_cross: bool = crossing and (not fixed or start*end<=0)
		if not (may_cross or occupancy) or not engine.world.targetable(id): continue
		if may_cross:
			var t := INF
			if start==0 or end==0:
				var memo: Dictionary = previous.get(id,{})
				var side: int = memo.side if memo.get("point")==f.previous and memo.tick==engine.tick-1 else 0
				var boundary := Motion.cross_boundary(b.old_a,b.pa,b.old_b,b.pb,f.previous,f.pos,side)
				t = boundary.x
				if boundary.y!=0:
					if not b.has("on_line"): b.on_line = {}
					b.on_line[id] = {"point":f.pos,"tick":engine.tick,"side":int(boundary.y)}
			else:
				t = Motion.cross_time(b.old_a,b.pa,b.old_b,b.pb,f.previous,f.pos)
			if t < INF:
				root.encounters += 1
				_item(contacts, b, -id, "cross", t, f.previous.lerp(f.pos,t), b.dir, root.encounters)
		if occupancy:
			var spans := _capsule(b.old_a,b.pa,b.old_b,b.pb,f.previous,f.pos,b.def.width+f.radius)
			_occupancy(engine, b, id, spans, events, contacts, {})

static func _capsule(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2, p0: Vector2,
		p1: Vector2, radius: float) -> Array:
	# Conservative advancement over relative endpoint speed. A static strip
	# uses the same computation as the two live ends of a link.
	var speed := maxf((p1-p0-a1+a0).length(), (p1-p0-b1+b0).length())
	var t := 0.0
	var start := -1.0
	var spans := []
	for k in 40:
		var p := p0.lerp(p1,t)
		var delta := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a0.lerp(a1,t),b0.lerp(b1,t))) - radius
		if delta <= 0.01:
			if start < 0: start = t
		elif start >= 0:
			spans.append(Vector2(start, t))
			start = -1
		if t >= 1.0 or speed < 0.001: break
		t = minf(1.0, t + maxf(0.0001, maxf(0.02,absf(delta))/speed))
	if start >= 0: spans.append(Vector2(start,1.0))
	return spans

static func _spans(engine, b: Dictionary, f: Dictionary) -> Array:
	var shape: Dictionary = b.def.shape
	var band: bool = shape.kind == "annulus"
	var r0 := _radius(b, engine.tick-1)
	var r1 := _radius(b, engine.tick)
	var width: float = shape.width + f.radius if band else -1.0
	var ext: float = 0 if band else f.radius
	var spans := []
	for piece in b.pieces:
		var t0: float = piece.t0
		var t1: float = piece.t1
		var before: Vector2 = f.previous.lerp(f.pos, t0) - piece.a
		var after: Vector2 = f.previous.lerp(f.pos, t1) - piece.b
		for span in Motion.intervals(before, after, lerpf(r0,r1,t0)+ext, lerpf(r0,r1,t1)+ext, width):
			spans.append(Vector2(lerpf(t0,t1,span.x), lerpf(t0,t1,span.y)))
	if shape.kind == "strip" and not b.discontinuous:
		for i in range(1, b.trail.size()):
			var a: Vector2 = b.trail[i-1]
			var k: Vector2 = b.trail[i]
			spans.append_array(_capsule(a,a,k,k,f.previous,f.pos,shape.width+f.radius))
	if spans.size() < 2: return spans
	spans.sort_custom(func(a,k): return a.x < k.x)
	var result := [spans[0]]
	for i in range(1,spans.size()):
		if spans[i].x <= result.back().y + 0.000001: result.back().y = maxf(result.back().y, spans[i].y)
		else: result.append(spans[i])
	return result

static func _at(b: Dictionary, t: float) -> Vector2:
	for piece in b.pieces:
		if t <= piece.t1 and piece.t1 > piece.t0:
			return piece.a.lerp(piece.b, clampf((t-piece.t0)/(piece.t1-piece.t0),0,1))
	return b.pos

static func _occupancy(engine, b: Dictionary, id: int, spans: Array, events: Dictionary,
		contacts: Array, groups: Dictionary) -> void:
	var root: Dictionary = engine.roots[b.root]
	var f: Dictionary = engine.world.foes[id]
	var inside: bool = b.inside.has(id)
	var encounter: int = b.inside.get(id, {}).get("encounter", 0)
	var entering_side: int = b.inside.get(id, {}).get("side", 0)
	var band: bool = b.def.get("shape", {}).get("kind") == "annulus"
	var at_start: bool = not spans.is_empty() and (spans[0].x <= 0.000001 or b.def.has("region"))
	if inside and not at_start:
		if events.has("exit"): _item(contacts,b,-id,"exit",0,b.before,b.dir,encounter)
		inside = false
	for span in spans:
		if not inside:
			root.encounters += 1
			encounter = root.encounters
			if band:
				entering_side = signi(roundi(f.previous.distance_to(b.before)-_radius(b,engine.tick-1)))
			if events.has("enter"): _item(contacts,b,-id,"enter",span.x,_at(b,span.x),b.dir,encounter)
		if events.has("contact"): _item(contacts,b,-id,"contact",span.x,_at(b,span.x),b.dir,encounter)
		if events.has("stay"): _item(contacts,b,-id,"stay",span.x,_at(b,span.x),b.dir,encounter)
		if events.has("coverage"):
			for rid in events.coverage:
				var key := Vector3i(b.root,rid,id)
				if not groups.has(key): groups[key] = []
				groups[key].append({"a": span.x, "b": span.y, "emitter": b.parent if b.parent else b.id, "body": b.id})
		inside = span.y >= 0.999999
		if not inside:
			if band and events.has("cross") and entering_side * (f.pos.distance_to(b.pos)-_radius(b,engine.tick)) < 0:
				_item(contacts,b,-id,"cross",span.y,_at(b,span.y),b.dir,encounter)
			if events.has("exit"): _item(contacts,b,-id,"exit",span.y,_at(b,span.y),b.dir,encounter)
	if inside: b.inside[id] = {"encounter": encounter, "side": entering_side}
	else: b.inside.erase(id)

static func _sense(engine, b: Dictionary, contacts: Array, groups: Dictionary) -> void:
	if b.has("holder"): return
	# A group dispersing around a pivot cannot spend its contact
	# crossing the pivot during formation. Wait for actual orbital motion.
	if b.has("entry_axis") and (b.approach or b.angle_at>=engine.tick): return
	var listeners: Dictionary = engine.spell.children.get(b.type, {})
	if not SENSE.any(func(key): return listeners.has(key)): return
	if b.def.kind == "link":
		_link(engine,b,contacts)
		return
	if b.def.kind == "point": return
	var shape: Dictionary = b.def.shape
	if shape.kind == "sector":
		shape = b.get("blade",shape)
		var age: int = engine.tick - b.born - shape.windup
		if age < 1 or age > shape.active: return
		var impacts := Motion.melee(engine.world, b.old_center,b.center,b,shape,b.def.path.kind,
			(age-1.0)/shape.active,age/float(shape.active))
		for hit in impacts:
			if b.def.get("only_victim",false) and b.frame!=-hit.id: continue
			if b.def.get("recipient")=="same_foe" and b.trigger_foe!=-hit.id: continue
			if b.exclude.has(-hit.id): continue
			_item(contacts,b,-hit.id,"contact",hit.t,_at(b,hit.t),b.dir,engine.tick)
		return
	var low: Vector2 = b.pos
	var high: Vector2 = b.pos
	for piece in b.pieces:
		low = low.min(piece.a).min(piece.b)
		high = high.max(piece.a).max(piece.b)
	if shape.kind == "strip" and not b.discontinuous:
		for point in b.trail:
			low = low.min(point)
			high = high.max(point)
		engine.pieces += maxi(0,b.trail.size()-1)
	var reach := maxf(_radius(b,engine.tick),_radius(b,engine.tick-1))
	if shape.kind == "annulus": reach += shape.width
	var pad := Vector2.ONE * reach
	var candidates: Array = engine.world.candidates(low-pad,high+pad,false)
	# Keep the full broad phase and its safety limits. A spent field with
	# only one contact rule cannot produce more effects. Nothing else can
	# read its overlap state. Bounces and multi-event sensors still run.
	if b.def.kind=="zone" and shape.kind=="disk" and b.def.path.kind!="rebound" and \
			listeners.size()==1 and listeners.has("contact") and listeners.contact.size()==1 and \
			engine.spent(b,listeners.contact[0]): return
	var disk: bool = shape.kind=="disk" and b.pieces.size()==1 and b.pieces[0].t0==0 and b.pieces[0].t1==1
	var tested := {}
	for id in candidates:
		if b.has("pair") and -id not in b.pair: continue
		if b.def.get("only_victim",false) and b.frame!=-id: continue
		if b.def.get("recipient")=="same_foe" and b.trigger_foe!=-id: continue
		if b.def.get("guidance",{}).get("contact")=="locked" and b.lock!=-id: continue
		if b.exclude.has(-id) or b.visited.has(-id) or not engine.world.targetable(id): continue
		var f: Dictionary = engine.world.foes[id]
		# Regions sample the enemy center at the fixed-step boundary.
		# Swept contact of a large sprite with a rim is a different test.
		# Explicitly skip the swept endpoint fallback in this case.
		if b.def.has("region"):
			tested[id] = true
			var here := contains(b,f.pos,engine.tick)
			if here or b.inside.has(id):
				_occupancy(engine,b,id,[Vector2.ONE] if here else [],listeners,contacts,groups)
			continue
		var spans: Array
		if disk:
			var segment: Dictionary = b.pieces[0]
			var a: Vector2 = f.previous-segment.a
			var z: Vector2 = f.pos-segment.b
			var r: float = reach+f.radius
			# A positive margin keeps grazes and growth on the exact path.
			# Convexity proves full occupancy for two interior endpoints.
			if minf(a.x,z.x)>r+0.01 or maxf(a.x,z.x)<-r-0.01 or minf(a.y,z.y)>r+0.01 or maxf(a.y,z.y)<-r-0.01:
				continue
			if b.get("landed",false) and engine.tick==b.born+b.airtime:
				# A drop touches the ground only at the end of this tick.
				spans = [Vector2(1,1)] if z.length_squared()<=r*r else []
				if spans.is_empty(): continue
			elif not b.has("earned_radius") and maxf(a.length_squared(),z.length_squared())<(r-0.01)*(r-0.01):
				spans = [Vector2(0,1)]
			else: spans = _spans(engine,b,f)
		else: spans = _spans(engine,b,f)
		tested[id] = true
		if spans.is_empty() and not b.inside.has(id):
			# An exact end-point hit has no positive occupancy interval.
			# Physical contact is inclusive, entry/crossing remain strict.
			if listeners.has("contact") and shape.kind in ["disk","point"]:
				for piece in b.pieces:
					var t := Grid.impact(piece.a-f.previous.lerp(f.pos,piece.t0),
						piece.b-f.previous.lerp(f.pos,piece.t1),reach+f.radius)
					if t == INF: continue
					engine.roots[b.root].encounters += 1
					_item(contacts,b,-id,"contact",lerpf(piece.t0,piece.t1,t),
						piece.a.lerp(piece.b,t),b.dir,engine.roots[b.root].encounters)
					break
			continue
		_occupancy(engine,b,id,spans,listeners,contacts,groups)
	for id in b.inside.keys():
		if not tested.has(id):
			if engine.world.targetable(id): _occupancy(engine,b,id,[],listeners,contacts,groups)
			else: b.inside.erase(id)

static func _cover(engine, groups: Dictionary, contacts: Array) -> void:
	for key in engine.coverage.keys():
		if engine.coverage[key].active and not groups.has(key):
			engine.coverage[key] = {"active": false, "fell": engine.tick}
	for key in groups:
		var entries: Array = groups[key]
		var r: Dictionary = engine.d.rules[key.y-1]
		var filter := Graph.named(r.tests,"coverage")
		var common := Motion.overlap(entries, filter.count)
		var state: Dictionary = engine.coverage.get(key, {"active": false, "fell": -10000})
		if state.active and common.x != 0:
			state.active = false
			state.fell = engine.tick
		if common.x >= 0:
			if not state.active and engine.tick-state.fell >= filter.rearm:
				var b: Dictionary = engine.bodies[entries[0].body]
				_item(contacts,b,-key.z,"coverage",common.x,engine.pos(-key.z),b.dir,engine.tick,key.y)
				engine.record("overlap", {"target":key.z,"count":filter.count,"pos":engine.pos(-key.z)})
			state.active = common.y >= 0.999999
			if not state.active: state.fell = engine.tick
		engine.coverage[key] = state

static func _gate_contacts(engine, b: Dictionary, contacts: Array) -> void:
	if b.def.kind != "shot" or b.routes.size() >= 2: return
	var root: Dictionary = engine.roots[b.root]
	for edge in root.edges.values():
		if edge.def.relation != "pair" or b.routes.has(edge.id): continue
		for h in [edge.a, edge.b]:
			if h <= 0 or h == b.id or not engine.exists(h): continue
			var gate: Dictionary = engine.bodies[h]
			if not gate.def.get("shape", {}).has("radius"): continue
			var radius: float = b.def.shape.get("radius",0)+gate.def.shape.radius
			for piece in b.pieces:
				var t := Grid.impact(piece.a-gate.before.lerp(gate.pos,piece.t0),piece.b-gate.before.lerp(gate.pos,piece.t1),radius)
				if t == INF: continue
				contacts.append({"kind":"gate", "source":b.id, "target":h, "priority":2,
					"time":Grid.time_key(lerpf(piece.t0,piece.t1,t)), "body":b.id, "event":"contact",
					"subject":h, "pos":Motion.quantize(piece.a.lerp(piece.b,t)), "dir":b.dir})
				break

static func _bites(engine, b: Dictionary, contacts: Array) -> void:
	# A surviving foe can bite at most once every half-second per familiar.
	# A curved path is tested piece by piece rather than across a chord.
	var radius: float = b.def.shape.radius
	var low: Vector2 = b.pos
	var high: Vector2 = b.pos
	for piece in b.pieces:
		low = low.min(piece.a).min(piece.b)
		high = high.max(piece.a).max(piece.b)
	for id in engine.world.candidates(low-Vector2.ONE*radius,high+Vector2.ONE*radius,false):
		if not engine.world.targetable(id) or b.next_bite.get(id,0)>engine.tick: continue
		var f: Dictionary = engine.world.foes[id]
		if f.boss or f.order!="" or f.stagger or f.damage<=0: continue
		for piece in b.pieces:
			var t := Grid.impact(piece.a-f.previous.lerp(f.pos,piece.t0),piece.b-f.previous.lerp(f.pos,piece.t1),radius+f.radius)
			if t==INF: continue
			contacts.append({"kind":"bite","priority":8,"time":Grid.time_key(lerpf(piece.t0,piece.t1,t)),
				"source":b.id,"target":id,"body":b.id,"pos":piece.a.lerp(piece.b,t)})
			break

static func wound(engine, b: Dictionary, item: Dictionary) -> void:
	if not b.has("hp") or b.hp<=0: return
	var amount: float
	if item.kind=="bite":
		var id: int = item.target
		if not engine.world.targetable(id) or b.next_bite.get(id,0)>engine.tick or engine.holds.has(id): return
		var f: Dictionary = engine.world.foes[id]
		if f.boss or f.order!="" or f.stagger: return
		b.next_bite[id] = engine.tick+30
		amount = f.damage
	else:
		amount = item.shot.damage
		if amount>16 or amount<=0 or not item.shot.claim(): return
		engine.stats.blocked += amount
	if engine.tracks_guards:
		amount = Utility.protect(engine,b,amount,item.kind=="bite")
		if amount<=0: return
	var paid := minf(b.hp,amount)
	b.hp -= paid
	engine.record("wound",{"id":b.id,"pos":item.pos,"amount":paid,"left":b.hp,"cause":item.kind})
	if b.hp>0: return
	b.pos = item.pos
	engine.record("destroyed",{"id":b.id,"pos":item.pos,"type":b.type})
	engine.dispatch(engine.event(b,"destroyed",0,item.pos))
	engine.retire(b.id)

static func _meet(engine, b: Dictionary, contacts: Array) -> void:
	# Both disks belong to this exact root. Use relative motion over this
	# physics tick, including a moving receiver. Overlap at birth is not an
	# approach. The earliest eligible entry owns the per-source allowance.
	for rid in engine.rules(b.type,"meet"):
		var rule: Dictionary = engine.d.rules[rid-1]
		if engine.spent(b,rid): continue
		for key in engine.roots[b.root].members:
			var peer: Dictionary = engine.bodies[key]
			if peer.type!=rule.peer or peer.gone or peer.born>=engine.tick or peer.get("reclaimed",false): continue
			var start: Vector2 = b.before-peer.before
			var radius: float = b.def.shape.radius+peer.def.shape.radius
			if start.length_squared()<=radius*radius: continue
			var t := Grid.impact(start,b.pos-peer.pos,radius)
			if t==INF: continue
			var left: Vector2 = b.before.lerp(b.pos,t)
			var right: Vector2 = peer.before.lerp(peer.pos,t)
			var touch := left.lerp(right,b.def.shape.radius/radius)
			contacts.append({"kind":"meet","time":Grid.time_key(t),"priority":3,"source":b.id,"target":key,
				"body":b.id,"rule":rid,"pos":Motion.quantize(touch),"order":contacts.size()})

static func _closing(engine,b: Dictionary,contacts: Array) -> void:
	var armed := []
	for name in ["alarm","surrounded"]:
		if not b.has(name) and not engine.rules(b.type,name).is_empty(): armed.append(name)
	if armed.is_empty(): return
	# A stationary foe, one being overtaken by the hero, or a foe already
	# touching the owner's body is not a warning. Check both the absolute
	# enemy displacement and the relative closing distance before hits.
	var center: Vector2 = b.pos
	var moving := func(h: int) -> bool:
		var foe: Dictionary = engine.world.foes[-h]
		var remaining: float = foe.pos.distance_to(center)
		return remaining>foe.radius+20 and foe.previous.distance_to(center)>remaining+0.01 and foe.previous.distance_to(b.before)>remaining+0.01
	var approaching: Array = engine.world.pick(center,192,3,"nearest",{},false,moving)
	for name in armed:
		if approaching.size()<(3 if name=="surrounded" else 1): continue
		var foe: int = approaching.front()
		contacts.append({"time":Grid.time_key(1.0),"priority":3,"kind":"warning","event":name,"body":b.id,"source":b.id,
			"subject":foe,"target":-foe,"pos":center,"detected":approaching,"order":contacts.size()})

static func stage(engine, contacts: Array) -> void:
	for b in engine.bodies.values(): move(engine,b)
	var groups := {}
	for b in engine.bodies.values():
		if b.born >= engine.tick or b.gone: continue
		if Geometry.airborne(b): continue
		if b.def.has("recoverable") and Geometry.retrieve(engine,b): continue
		if b.has("hp"): _bites(engine,b,contacts)
		if b.leg == "rest": continue
		if b.has("wall_hit"): contacts.append(b.wall_hit)
		if b.leg == "back":
			var t := Grid.impact(b.before-home_site(engine,b,true),b.pos-home_site(engine,b),16)
			if t < INF:
				contacts.append({"kind":"return", "time":Grid.time_key(t), "priority":9, "source":b.id,
					"target":0, "body":b.id})
		_gate_contacts(engine,b,contacts)
		if not engine.rules(b.type,"meet").is_empty(): _meet(engine,b,contacts)
		if b.def.kind in ["zone","actor"]: _closing(engine,b,contacts)
		_sense(engine,b,contacts,groups)
		if engine.world.dense: return
	_cover(engine,groups,contacts)

static func hostile(engine, shot, before: Vector2, after: Vector2, contacts: Array) -> void:
	for b in engine.bodies.values():
		if b.born >= engine.tick or Geometry.airborne(b) or b.get("reclaimed",false): continue
		if b.has("hp") and shot.damage<=16:
			for piece in b.pieces:
				var contact := Grid.impact(before.lerp(after,piece.t0)-piece.a, before.lerp(after,piece.t1)-piece.b,
					float(b.def.shape.radius)+8)
				if contact==INF: continue
				contacts.append({"kind":"strike","priority":2,"time":Grid.time_key(lerpf(piece.t0,piece.t1,contact)),
					"source":b.id,"target":shot.serial,"body":b.id,"shot":shot,"pos":piece.a.lerp(piece.b,contact)})
				break
		if engine.rules(b.type, "catch").is_empty(): continue
		var t := Grid.impact(before - b.before, after - b.pos, _radius(b,engine.tick)+8)
		if t == INF: continue
		contacts.append({"kind":"shield", "priority":1, "time":Grid.time_key(t), "body":b.id,
			"source":b.id, "target":shot.serial, "shot":shot, "pos":before.lerp(after,t)})
