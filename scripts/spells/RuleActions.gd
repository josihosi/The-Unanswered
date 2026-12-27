extends RefCounted
## Resolve bindings, then plan and commit each small tuple. A failed spatial
## query, lost endpoint or unavailable spend leaves the whole tuple untouched.
const Arena := preload("res://scripts/spells/Battlefield.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Links := preload("res://scripts/spells/InstanceLinks.gd")
const Motion := preload("res://scripts/spells/SpellMotion.gd")
const Dynamics := preload("res://scripts/spells/SpellDynamics.gd")
const Effects := preload("res://scripts/spells/SpellEffects.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")

static func slot_key(engine, e: Dictionary, channel: int, target: int) -> Vector2i:
	var slot: Dictionary = engine.d.channels[channel-1]
	match slot.scope:
		"instance": return Vector2i(channel, e.source)
		"victim": return Vector2i(channel, target)
	return Vector2i(channel, 0)

static func read(engine, root: Dictionary, e: Dictionary, channel: int, target: int, fallback: Variant) -> Variant:
	var key := slot_key(engine, e, channel, target)
	if root.slots.has(key) and root.slots[key].end > engine.tick: return root.slots[key].value
	return fallback

static func write(engine, root: Dictionary, e: Dictionary, channel: int, target: int, value: Variant) -> void:
	var key := slot_key(engine, e, channel, target)
	var slot: Dictionary = engine.d.channels[channel-1]
	root.slots[key] = {"value": value, "end": mini(root.deadline + 1, engine.tick + slot.life)}

static func _context(engine, root: Dictionary, e: Dictionary, target: int) -> Dictionary:
	var carrier: Dictionary = engine.bodies.get(e.source, {})
	return {"refs": {"source": e.source, "target": target, "subject": e.subject,
		"parent": e.parent, "owner": engine.OWNER, "carried": carrier.get("carried", 0)},
		"points": {"cast": root.origin, "impact": e.pos}, "new": {}, "ops": [],
		"links": [], "counts": {}, "dead": {}, "spend": {}, "e": e, "target": target}

static func _ref(engine, root: Dictionary, ctx: Dictionary, name: String) -> int:
	var handle: int = ctx.refs.get(name, engine.INVALID)
	if name.begins_with("slot"):
		var key := int(name.right(1))
		var value = read(engine, root, ctx.e, key, ctx.target, engine.INVALID)
		if not value is int: return engine.INVALID
		handle = value
	return engine.INVALID if ctx.dead.has(handle) else handle

static func _point(engine, root: Dictionary, ctx: Dictionary, name: String) -> Variant:
	if ctx.points.has(name): return ctx.points[name]
	if name=="subject" and ctx.e.has("linked") and ctx.e.has("subject_at") and not engine.exists(ctx.e.subject): return ctx.e.subject_at
	if name.begins_with("slot"):
		var key := int(name.right(1))
		var value = read(engine, root, ctx.e, key, ctx.target, null)
		if value is Vector2: return value
	var h := _ref(engine, root, ctx, name)
	if ctx.dead.has(h): return null
	if ctx.new.has(h): return ctx.new[h].pos
	if h == 0 and name in ["source", "target"]: return ctx.e.pos
	if engine.exists(h): return engine.pos(h)
	return null

static func _body(engine, ctx: Dictionary, h: int) -> Dictionary:
	if ctx.dead.has(h): return {}
	return ctx.new.get(h, engine.bodies.get(h, {}))

static func _filters(engine, root: Dictionary, r: Dictionary, e: Dictionary, target: int) -> bool:
	if r.has("condition"):
		var foe: int = e.subject if r.select.kind=="self" else target
		# Later and overlapping deliveries retain the ordinal of the spell
		# that launched them. Neither waiting nor a missed input is a cast.
		var passed: bool = (root.cast_ordinal+1)%Choices.PERIOD[r.condition]==0 if Choices.PERIOD.has(r.condition) else Choices.permits(engine,r.condition,foe,e.pos)
		if engine.monitor:
			for action in r.actions:
				engine.monitor.condition(action.get("body",r.source),r.condition,passed)
		if not passed: return false
	if r.has("hit_number") and e.get("hit_number",0)!=r.hit_number: return false
	for test in r.tests:
		match test.kind:
			"phase", "role":
				var value: int = engine.bodies.get(e.source, e)[test.kind]
				if value != test.value: return false
			"leg":
				if e.leg != test.value: return false
			"before":
				if e.age >= test.age: return false
			"credit":
				if test.value != "any" and e.credit != test.value: return false
			"generation":
				if e.gen > test.max: return false
			"ordinary":
				if target >= 0 or target == engine.OWNER or engine.world.foes.get(-target, {}).get("boss", false):
					return false
			"amount":
				if read(engine, root, e, test.channel, target, 0) < test.min: return false
			"mark":
				if Effects.stacks(engine, root.id, e.source, target, test.channel) < test.min: return false
			"exists":
				if not engine.exists(_ref(engine, root, _context(engine, root, e, target), test.ref)): return false
			"shot":
				if e.get("damage", INF) > test.max_hp: return false
			"distance":
				if not engine.exists(target) or e.pos.distance_to(engine.pos(target)) > test.reach: return false
	return true

# Capture ordered, bounded recipients before cleanup removes the defeated
# endpoint or a later event can attach new links. Never retain Nodes. Delays
# keep this exact selection and test each recipient again at payment.
static func snapshot_links(engine, root: Dictionary, rid: int, e: Dictionary) -> bool:
	var q: Dictionary = engine.d.rules[rid-1].select
	# A return names the owner for settlement, but its endpoint is the
	# returning body. Contacts name a foe and may be far from its center.
	var foe: bool = e.subject<0 and e.subject!=engine.OWNER
	var start: int = e.subject if foe else e.source
	if start==0 or start==engine.OWNER: return false
	if foe and not e.has("subject_at"):
		e.subject_at = engine.pos(start) if engine.exists(start) else e.pos
	var at: Vector2 = e.subject_at if foe else e.pos
	if not at.is_finite(): return false
	if not e.has("linked"): e.linked = {}
	e.linked[rid] = Links.connected(engine,root,start,q.group,q.hops,q.limit,at)
	return true

static func _select(engine, root: Dictionary, rid: int, r: Dictionary, e: Dictionary) -> Array:
	var q: Dictionary = r.select
	var result := []
	var h: int = e.source
	match q.kind:
		"self": return [h]
		"owner": return [engine.OWNER]
		"subject": h = e.subject
		"parent": h = e.parent
		"carried": h = engine.bodies.get(h, {}).get("carried", 0)
		"stored": h = read(engine, root, e, q.channel, e.subject, 0)
		"incident": return Links.incident(root, h, q.group).slice(0, q.limit)
		"partner":
			for id in Links.incident(root, h, q.group):
				if root.edges[id].def.relation == "pair": return [Links.other(root.edges[id], h)]
			return []
		"connected":
			if not e.get("linked",{}).has(rid):
				engine.fail("LINK_ORIGIN")
				return []
			return e.linked[rid].filter(func(id):return engine.exists(id))
		"endpoints":
			if root.edges.has(h): return [root.edges[h].a, root.edges[h].b]
			return []
		"members":
			for id in root.members:
				if engine.bodies[id].type == q.body: result.append(id)
			if q.order == "last": result.reverse()
			return result.slice(0, q.limit)
		"near":
			var skip: Dictionary = e.exclude.duplicate()
			skip[h] = true
			if q.order in ["other", "unvisited"]: skip[e.subject] = true
			if q.order == "unvisited": skip.merge(root.visits)
			if q.body == 0:
				var ordinary := not Graph.named(r.tests, "ordinary").is_empty()
				var accept := Callable()
				if r.get("condition","") in Choices.FOE:
					accept = func(id): return Choices.permits(engine,r.condition,id)
				return engine.world.pick(e.pos, q.radius, q.limit, q.order, skip, ordinary, accept)
			for id in root.members:
				if skip.has(id) or engine.bodies[id].type != q.body: continue
				if q.order == "nonadjacent" and Links.between(root, h, id): continue
				if q.order in ["nonadjacent", "free"] and root.incident.get(id, []).size() >= 4: continue
				if e.pos.distance_squared_to(engine.pos(id)) <= q.radius*q.radius: result.append(id)
			result.sort_custom(func(a,b):
				var ad: float = e.pos.distance_squared_to(engine.pos(a))
				var bd: float = e.pos.distance_squared_to(engine.pos(b))
				return ad < bd or ad == bd and a < b)
			return result.slice(0, q.limit)
	if engine.exists(h): return [h]
	return []

static func available(engine, root: Dictionary, rid: int, source: int) -> bool:
	var r: Dictionary = engine.d.rules[rid-1]
	if r.has("branch") and r.branch.slot!=root.slot: return false
	var used: int = root.per_rule.get(rid, 0)
	if used >= engine.spell.bounds.rules[rid-1].quota: return false
	var key := Vector2i(rid, source)
	var per_source: int = root.per_source.get(key, 0)
	return per_source < r.each * r.repeat

# Count only spatial work remaining at launch. The initial candidate
# search and any saved launch selectors have already spent their budget.
static func launch_requests(engine, root: Dictionary) -> int:
	var queries := 0
	for rid in engine.rules(0,"cast"):
		var r: Dictionary = engine.d.rules[rid-1]
		if root.slot and r.branch.slot!=root.slot or r.delay: continue
		if r.select.kind=="near" and not root.first_picks.has(rid): queries += 1
		if r.get("condition","") in ["source_clear","source_near"]: queries += r.select.get("limit",1)
		for a in r.actions:
			if a.kind!="create": continue
			var b: Dictionary = engine.d.bodies[a.body-1]
			var recipients: int = r.select.get("limit",1)
			if a.heading in ["nearest","strongest","largest","smallest"] or b.has("pair_center") or b.has("axis_site"):
				queries += recipients
			if b.get("utility",{}).get("kind")=="exchange": queries += recipients*a.count
	return queries

# Retain chosen handles until delivery in this tick, then recheck them.
# Secondary hit and delayed triggers remain conditional at delivery time.
static func eligible_cast(engine, root: Dictionary, rid: int, e: Dictionary) -> bool:
	var r: Dictionary = engine.d.rules[rid-1]
	if engine.tracks_owner and not engine.has_route and not r.delay:
		if r.actions.all(func(a):return a.kind=="create" and engine.d.bodies[a.body-1].get("utility",{}).get("kind","")=="backtrack"):
			return false
	if r.actions.size()==1 and r.actions[0].kind=="create":
		var def: Dictionary = engine.d.bodies[r.actions[0].body-1]
		if not r.delay and def.get("utility",{}).get("kind")=="evade":
			if engine.Utility.escape(engine.world,float(def.utility.distance)/engine.Utility.STEPS).is_empty():
				if not engine.world.dense: root.unavailable = "no_route"
				return false
		if def.has("axis_site"):
			var site := Dynamics.Geometry.axial(engine,e.pos,def)
			if site.is_empty(): return false
			if not root.has("sites"): root.sites = {}
			root.sites[r.actions[0].body] = site
		if def.has("pair_center"):
			var pair := Dynamics.Geometry.pair(engine,e.pos,def.shape.radius,{})
			if pair.is_empty(): return false
			if not r.delay: root.active_pair = pair
	if r.delay:
		return not r.has("condition") or r.condition in Choices.FOE or Choices.permits(engine,r.condition,0)
	if r.select.kind=="self" and r.tests.is_empty() and not r.has("condition"): return true
	var picks := _select(engine,root,rid,r,e)
	root.first_picks[rid] = picks
	for target in picks:
		if _filters(engine,root,r,e,target): return true
	return false

static func schedule(engine, root: Dictionary, rid: int, e: Dictionary) -> void:
	if not available(engine, root, rid, e.source): return
	var r: Dictionary = engine.d.rules[rid-1]
	if r.has("one_in"):
		# Exactly one draw per real hit. Nothing is re-rolled at delivery,
		# during overlap, on a missed contact or every rendered frame.
		var number: int = e.get("hit_number",0)
		if number==0: return
		var draw := Choices.draw(engine.world.run_seed,engine.spell.draw_key,root.cast_ordinal,rid,e.source,number)
		engine.record("roll",{"id":e.source,"target":-e.subject,"ordinal":number,"slot":rid,"value":draw})
		if draw!=0: return
	var times: int = 1 if e.name == "timer" else r.repeat
	for i in times:
		var emission := e.duplicate()
		if engine.monitor and r.has("one_in"): emission.roll_source = true
		if times > 1:
			emission.ordinal = i+1
			emission.series = rid
		var delay: int = r.delay + i * r.gap
		if delay == 0:
			deliver(engine, root, rid, emission)
		else:
			var token := Vector2i(rid, e.source)
			var key := Vector2i(-rid, e.source)
			var waiting: int = root.per_source.get(key, 0)
			if waiting + root.per_source.get(token, 0) >= r.each*r.repeat: break
			if root.per_rule.get(rid, 0) + root.per_rule.get(-rid, 0) >= engine.spell.bounds.rules[rid-1].quota: break
			if (r.has("hit_number") and e.get("hit_number",0)!=r.hit_number): continue
			if r.select.kind not in ["near","connected"] and e.name not in ["timer", "spawn", "distance", "phase", "return", "turn", "threshold", "release"] \
					and not _filters(engine, root, r, emission, e.subject): continue
			root.per_source[key] = waiting+1
			root.per_rule[-rid] = root.per_rule.get(-rid, 0)+1
			emission.paid = true
			engine.enqueue({"kind": "delivery", "due": engine.tick+delay, "root": root.id, "rid": rid,
				"event": emission})

static func _policy(rid: int, r: Dictionary, e: Dictionary, target: int) -> Vector4i:
	var period: int = e.pass_id if r.policy == "pass" else (e.pulse if r.policy == "pulse" else 0)
	return Vector4i(rid, e.source, target, period)

static func _allowed(engine, root: Dictionary, rid: int, r: Dictionary, e: Dictionary, target: int) -> bool:
	if r.policy == "event": return true
	var key := _policy(rid, r, e, target)
	if not root.policies.has(key): return true
	return r.policy == "interval" and engine.tick - root.policies[key] >= r.rehit

static func claim(engine, root: Dictionary, e: Dictionary, rid: int, shot) -> bool:
	var r: Dictionary = engine.d.rules[rid-1]
	if not available(engine, root, rid, e.source) or not _filters(engine, root, r, e, e.source): return false
	if not _allowed(engine, root, rid, r, e, e.source): return false
	var plan := _prepare(engine, root, r, e, e.source)
	if plan.is_empty() or not shot.claim(): return false
	root.per_source[Vector2i(rid, e.source)] = root.per_source.get(Vector2i(rid, e.source), 0)+1
	if not engine.reserve(root, "catches"): return false
	engine.stats.blocked += e.damage
	engine.record("catch", {"id": e.source, "pos": e.pos, "damage": e.damage})
	_commit(engine, root, rid, r, e, plan)
	return true

static func deliver(engine, root: Dictionary, rid: int, e: Dictionary) -> void:
	var r: Dictionary = engine.d.rules[rid-1]
	if e.get("paid", false):
		root.per_source[Vector2i(-rid, e.source)] -= 1
		root.per_rule[-rid] -= 1
		if e.source and e.type > 0 and e.name not in ["expire", "destroyed", "arrival", "contact", "release", "transfer"]:
			if not engine.exists(e.source): return
			if engine.bodies[e.source].phase != e.phase: return
			if e.name in ["timer", "distance", "return", "spawn"]: e.pos = engine.pos(e.source)
	if not available(engine, root, rid, e.source): return
	var picks: Array
	if e.name=="cast" and not e.get("paid",false) and root.first_picks.has(rid):
		picks = root.first_picks[rid]
		root.first_picks.erase(rid)
	else:
		picks = _select(engine, root, rid, r, e)
	if engine.world.dense: return
	var fired := false
	for target in picks:
		if engine.stopped or not engine.world.valid() or not available(engine, root, rid, e.source): break
		if e.name=="cast" and target and not engine.exists(target): continue
		if not _filters(engine, root, r, e, target) or not _allowed(engine, root, rid, r, e, target): continue
		var plan := _prepare(engine, root, r, e, target)
		if engine.world.dense: return
		if plan.is_empty(): continue
		_commit(engine, root, rid, r, e, plan)
		fired = true
	if fired:
		var key := Vector2i(rid, e.source)
		root.per_source[key] = root.per_source.get(key, 0)+1

static func _heading(engine, root: Dictionary, ctx: Dictionary, a: Dictionary, at: Vector2) -> Vector2:
	var aim: Vector2 = ctx.e.dir if a.heading == "tangent" else root.aim
	if ctx.e.type == 100: aim = engine.spell.copy_aim
	match a.heading:
		"move": aim = engine.world.heading
		"radial": aim = Vector2.RIGHT
		"nearest", "strongest", "largest", "smallest":
			# Exclude the triggering enemy *before* ranking successors. Picking
			# first and filtering at impact can send the entire flight astray.
			var skip: Dictionary = ctx.e.exclude
			if a.get("exclude",false) and ctx.e.subject:
				skip = skip.duplicate()
				skip[ctx.e.subject] = true
			var targets: Array = engine.world.pick(at, C.TARGET_RADIUS, 2 if a.heading in ["strongest","largest","smallest"] else 1, a.heading, skip)
			if targets.is_empty():
				if engine.monitor and a.has("body"): engine.monitor.no_target(a.body)
				return Vector2.ZERO
			ctx.selection = targets
			aim = Motion.direction(engine.pos(targets[0])-at, aim)
		"toward":
			var goal = _point(engine, root, ctx, "target")
			if goal == null: return Vector2.ZERO
			aim = Motion.direction(goal-at, aim)
	return aim.rotated(a.angle * TAU/16.0)

static func _edge_ok(engine, root: Dictionary, ctx: Dictionary, b: Dictionary, h: int, k: int) -> bool:
	if h == k or h in [0, engine.OWNER] or k in [0, engine.OWNER]: return false
	if Links.between(root, h, k, b.group): return false
	for node in [h, k]:
		if not ctx.new.has(node) and not engine.exists(node): return false
		if node > 0 and _body(engine, ctx, node).get("def", {}).get("kind") == "link": return false
		var degree := Links.incident(root, node, b.group).size()
		for edge in ctx.links:
			if edge.def.group == b.group and node in [edge.a, edge.b]:
				if h in [edge.a,edge.b] and k in [edge.a,edge.b]: return false
				degree += 1
		if degree >= b.degree: return false
	return true

static func _prepare(engine, root: Dictionary, r: Dictionary, e: Dictionary, target: int) -> Dictionary:
	var ctx := _context(engine, root, e, target)
	var gen: int = e.gen + int(not Graph.named(r.tests, "generation").is_empty())
	for i in r.actions.size():
		var a: Dictionary = r.actions[i]
		var op := {"a": a}
		var out := "out%d" % (i+1)
		match a.kind:
			"create", "convert", "link":
				var def: Dictionary = engine.d.bodies[a.body-1]
				var at: Vector2 = e.pos
				var heading: Vector2 = e.dir
				var frame := 0
				var h := 0
				var k := 0
				var site_plan := {}
				if a.kind == "convert":
					if not e.has("defeat") or engine.world.spent_defeats.has(e.defeat) or e.credit == "ally": return {}
					frame = engine.OWNER
					if ctx.has("conversion"): return {}
					ctx.conversion = true
				elif a.kind == "link":
					h = _ref(engine, root, ctx, a.a)
					k = _ref(engine, root, ctx, a.b)
					if not _edge_ok(engine, root, ctx, def, h, k): return {}
					var pa = _point(engine, root, ctx, a.a)
					var pb = _point(engine, root, ctx, a.b)
					if pa == null or pb == null or pa.distance_to(pb) > def.span or pa.distance_to(pb) < 1: return {}
					at = pa.lerp(pb, 0.5)
				else:
					ctx.selection = []
					var point = _point(engine, root, ctx, a.at)
					if point == null: return {}
					at = point
					if a.frame != "world":
						frame = _ref(engine, root, ctx, a.frame)
						if not engine.exists(frame): return {}
					if def.has("axis_site"):
						site_plan = root.get("sites",{}).get(a.body,{})
						if site_plan.is_empty(): site_plan = Dynamics.Geometry.axial(engine,at,def)
						if site_plan.is_empty() or not engine.exists(site_plan.id): return {}
						ctx.selection = [site_plan.id]
						heading = site_plan.axis
					elif def.has("pair_center"):
						var pair: Array = root.get("active_pair",[]) if e.name=="cast" and not r.delay else []
						if pair.is_empty(): pair = Dynamics.Geometry.pair(engine,at,def.shape.radius,e.exclude)
						if pair.is_empty() or not engine.exists(pair[0]) or not engine.exists(pair[1]): return {}
						ctx.pair = pair
						at = engine.pos(pair[0]).lerp(engine.pos(pair[1]),0.5)
					elif def.get("recipient")=="same_foe":
						if e.name=="contact" and r.each==1 and e.get("first_foe",e.subject)!=e.subject: return {}
						if e.subject>=0 or e.subject==engine.OWNER or not engine.exists(e.subject): return {}
						ctx.selection = [e.subject]
						heading = Motion.direction(engine.pos(e.subject)-at,e.dir)
					else: heading = _heading(engine, root, ctx, a, at)
					if heading.is_zero_approx(): return {}
					if def.get("path", {}).get("kind") == "playback":
						if not root.tracks.get(def.path.track, {}).get("sealed", false): return {}
				op.instances = []
				var n: int = a.get("count", 1)
				for j in n:
					var angle := 0.0
					if n > 1 and not def.has("layout") and not def.has("flight") and not def.has("hinge"):
						angle = (TAU*j/n if not a.spread else deg_to_rad(a.spread)*(j/float(n-1)-0.5))
					var dir := heading.rotated(angle)
					var center: Vector2 = at + dir * a.get("offset", 0)
					if def.has("at_center"): center = Arena.ARENA.get_center()
					if def.has("at_site"):
						var site: Vector2 = root.focus if ctx.selection.is_empty() else engine.pos(ctx.selection.front())
						center = Dynamics.Geometry.safe(at+(site-at).limit_length(Dynamics.Geometry.REACH))
					if not site_plan.is_empty(): center = site_plan.positions[j]
					elif def.has("layout"): center = Dynamics.Geometry.place(center,heading,j,n,def.layout)
					var b := Dynamics.build(engine, root, a.body, e, center, dir, frame, gen,
						engine.planned_id(ctx.new.size()))
					if engine.monitor:
						b.cause = e.name
						# The walking gate belongs to this accepted rule. Other
						# actions can share the cast without sharing its condition.
						if Choices.STEPS.has(r.get("condition","")):
							b.stride_interval = Choices.STEPS[r.condition]
						if e.has("peer"): b.peer = e.peer
						engine.monitor.context(b,a,e,root,engine.world,ctx.get("selection",[]),at)
					if n>1 and b.approach:
						# Independent rays prevent several copies converging on
						# the same near edge. Allow enough time for the far edge.
						var radial := Motion.direction(at-b.center,-heading)
						b.entry_axis = radial.rotated(angle)
						b.entry_due = engine.tick+ceili((at.distance_to(b.center)+def.path.radius)*60.0/def.path.approach)
					if def.has("hinge"): Dynamics.Geometry.close_blade(b,j)
					if def.has("pair_center"): b.pair = ctx.pair
					if not site_plan.is_empty():
						b.selected = site_plan.id
						b.site_from = at
						b.site_foe = site_plan.foe
					if def.has("at_center"):
						b.selected = 0
						b.site_from = at
					if def.has("at_site"):
						b.selected = ctx.selection.front() if not ctx.selection.is_empty() else 0
						b.site_from = at
						if a.heading in ["strongest","largest","smallest"]: Dynamics.Geometry.rank(engine,b,ctx.selection,a.heading)
					if def.has("layout"):
						b.index = j
						b.total = n
					if def.has("flight"):
						var selected: int = ctx.selection.front() if not ctx.selection.is_empty() else 0
						var site: Vector2 = engine.pos(selected) if selected else root.focus
						Dynamics.Geometry.plan(b,center,site,selected,j,n)
						if a.heading in ["strongest","largest","smallest"]: Dynamics.Geometry.rank(engine,b,ctx.selection,a.heading)
					if a.get("heading") == "toward" and target < 0 and target != engine.OWNER:
						b.lock = target
					if a.kind == "link":
						b.a = h
						b.b = k
						b.pa = _point(engine, root, ctx, a.a)
						b.pb = _point(engine, root, ctx, a.b)
						ctx.links.append(b)
					if a.kind == "convert":
						b.credit = "ally"
						b.silhouette = e.get("silhouette", "fast")
						b.defeat = e.defeat
						b.formation = root.formations+1
					if a.get("exclude", false) and e.subject: b.exclude[e.subject] = true
					if def.has("recipient"): b.trigger_foe = e.subject
					if j == 0: ctx.refs[out] = b.id
					ctx.new[b.id] = b
					op.instances.append(b)
			"store":
				if engine.d.channels[a.channel-1].type == "point":
					op.value = _point(engine, root, ctx, a.ref)
					if op.value == null: return {}
				else:
					op.value = _ref(engine, root, ctx, a.ref)
					if not ctx.new.has(op.value) and not engine.exists(op.value): return {}
			"add", "consume":
				var before: int = ctx.counts.get(a.channel, read(engine, root, e, a.channel, target, 0))
				var cap: int = engine.d.channels[a.channel-1].cap
				if a.kind == "consume" and before < a.amount: return {}
				if a.kind == "add" and before == cap: return {}
				op.value = mini(cap, before+a.amount) if a.kind == "add" else before-a.amount
				ctx.counts[a.channel] = op.value
			"apply":
				op.origin = _point(engine, root, ctx, a.origin)
				if op.origin == null: return {}
				# The sampled tip is for collision. A sweep moves targets away
				# from its pivot, including a weapon held by another actor.
				if a.origin=="source" and e.source>0:
					var carrier := _body(engine,ctx,e.source)
					if not carrier.is_empty() and carrier.def.kind=="blade":
						op.origin = carrier.center
				if not Effects.eligible(engine, root, e, target, a.payload, ctx.spend): return {}
			"swap":
				op.h = _ref(engine, root, ctx, a.a)
				op.k = _ref(engine, root, ctx, a.b)
				if op.h == op.k or _body(engine, ctx, op.h).is_empty() or _body(engine, ctx, op.k).is_empty(): return {}
			"phase", "role", "retire":
				op.h = _ref(engine, root, ctx, a.ref)
				if _body(engine, ctx, op.h).is_empty(): return {}
				if a.kind == "retire":
					ctx.dead[op.h] = true
					# Retiring an endpoint synchronously retires its edges.
					# Include links created earlier in this same transaction.
					for edge in root.incident.get(op.h, []): ctx.dead[edge] = true
					for link in ctx.links:
						if op.h in [link.a,link.b]: ctx.dead[link.id] = true
			"travel":
				op.seed = target
				if not engine.exists(target) and not ctx.new.has(target): return {}
				if target > 0:
					var seed := _body(engine, ctx, target)
					if seed.is_empty() or seed.def.get("group", a.group) != a.group: return {}
			"settle", "turn", "depart", "anchor", "transfer":
				var source := _body(engine,ctx,e.source)
				if source.is_empty() or not engine.exists(e.source): return {}
				match a.kind:
					"settle":
						if not source.bank_open or ctx.has("depart") or ctx.has("settle"): return {}
						ctx.settle = true
					"turn":
						if source.leg != "out" or ctx.has("turn"): return {}
						ctx.turn = true
					"depart":
						if source.leg != "rest" or source.pass_id >= 7 or ctx.has("depart"): return {}
						ctx.depart = true
					"anchor":
						op.frame = 0 if a.frame == "world" else _ref(engine, root, ctx, a.frame)
						if not Dynamics.legal_frame(engine, source, op.frame): return {}
					"transfer":
						if ctx.has("transfer") or ctx.dead.has(e.subject): return {}
						op.route = Dynamics.route(engine, root, source, e.subject, a.group)
						if op.route.is_empty() or ctx.dead.has(op.route.edge) or ctx.dead.has(op.route.exit): return {}
						ctx.transfer = true
		ctx.ops.append(op)
	return ctx

static func _commit(engine, root: Dictionary, rid: int, r: Dictionary, e: Dictionary, ctx: Dictionary) -> void:
	if not engine.reserve(root, "executions"): return
	engine.work += 1
	if engine.work > C.AGGREGATE.per_tick:
		engine.fail("STEP_LIMIT")
		return
	root.per_rule[rid] = root.per_rule.get(rid, 0)+1
	var target: int = ctx.target
	if r.policy != "event": root.policies[_policy(rid, r, e, target)] = engine.tick
	if r.select.get("order") == "unvisited": root.visits[target] = true
	# A delayed feedback edge advances the lineage for receipts too. Newly
	# created bodies already hold this generation from the atomic plan.
	var emitted := e
	if not Graph.named(r.tests, "generation").is_empty():
		emitted = e.duplicate()
		emitted.gen += 1
	if engine.receipts:
		emitted = emitted.duplicate()
		emitted.cause_chain = engine.receipts.delivery(root,e,rid,engine.tick,target,r.event=="timer" or r.repeat>1)
		if r.event=="catch": engine.receipts.paid(engine.tick,emitted.cause_chain,0,"catch",0,e.damage)
	if engine.show_ranges and r.select.kind=="near" and not Graph.named(r.actions,"create").is_empty():
		engine.view_range("search",e.pos,r.select.radius)
	var spawn := []
	for op in ctx.ops:
		if engine.stopped or not engine.world.valid(): return
		var a: Dictionary = op.a
		match a.kind:
			"create", "link", "convert":
				for instance in op.instances:
					if not engine.reserve(root, "link_creations" if a.kind == "link" else "created"): return
					engine.next_id()
					if a.kind == "convert":
						if not engine.reserve(root, "conversions"): return
						engine.world.spent_defeats[e.defeat] = true
						root.formations += 1
					if engine.receipts: engine.receipts.created(instance,emitted)
					Dynamics.install(engine, root, instance)
					spawn.append(instance)
			"store", "add", "consume":
				write(engine, root, e, a.channel, target, op.value)
				if a.kind in ["add","consume"] and engine.exists(e.source):
					engine.bodies[e.source].pips = op.value
				if a.kind == "add":
					engine.record("charge", {"id": e.source, "value": op.value, "pos": e.pos})
					engine.publish(engine.receipt(emitted,"threshold",emitted.type,emitted.subject))
			"apply": Effects.apply(engine, root, emitted, target, a.payload, op.origin, rid)
			"retire": engine.retire(op.h)
			"role", "phase":
				if not engine.exists(op.h): continue
				var instance: Dictionary = engine.bodies[op.h]
				if instance[a.kind] != a.value:
					instance[a.kind] = a.value
					engine.record(a.kind, {"id": op.h, "value": a.value, "pos": instance.pos})
					if a.kind=="phase":
						var changed: Dictionary = engine.event(instance,"phase",0,instance.pos)
						if engine.receipts: changed.cause_chain = emitted.cause_chain
						engine.publish(changed)
			"swap":
				if not engine.exists(op.h) or not engine.exists(op.k): continue
				var role: int = engine.bodies[op.h].role
				engine.bodies[op.h].role = engine.bodies[op.k].role
				engine.bodies[op.k].role = role
				engine.record("swap", {"a": op.h, "b": op.k, "pos": engine.pos(op.h)})
			"travel": Links.start(engine, root, op.seed, a, rid, emitted)
			"transfer": Dynamics.transfer(engine, engine.bodies[e.source], op.route, e)
			"turn", "depart": Dynamics.turn(engine, engine.bodies[e.source], a.kind == "depart", e.pos)
			"settle": Effects.settle(engine, root, emitted, a.channel)
			"anchor":
				var b: Dictionary = engine.bodies[e.source]
				b.frame = op.frame
				b.center = b.pos
				b.local = b.pos-engine.pos(b.frame) if b.frame else Vector2.ZERO
	for b in spawn:
		if engine.exists(b.id): engine.publish(engine.event(b, "spawn", 0, b.pos))
	var copy: Dictionary = engine.d.copy
	if not copy.is_empty() and rid == copy.rule and not root.copied and not engine.stopped:
		root.copied = true
		var h: int = engine.OWNER if copy.origin == "owner" else (e.source if copy.origin == "source" else 0)
		engine.enqueue({"kind": "copy", "due": engine.tick+copy.delay, "root": root.id, "handle": h, "point": e.pos})
