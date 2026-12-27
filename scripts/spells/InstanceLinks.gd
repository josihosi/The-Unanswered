extends RefCounted
## A link belongs to the casting root. Its maker has no ownership of it.
## Graph mutations update both endpoint indexes at a single commit point.

static func attach(root: Dictionary, link: Dictionary) -> void:
	root.edges[link.id] = link
	for h in [link.a, link.b]:
		if not root.incident.has(h): root.incident[h] = []
		root.incident[h].append(link.id)

static func remove(root: Dictionary, link: Dictionary) -> void:
	for h in [link.a, link.b]:
		root.incident[h].erase(link.id)
		if root.incident[h].is_empty(): root.incident.erase(h)
	root.edges.erase(link.id)

static func incident(root: Dictionary, node: int, group: int) -> Array:
	var result := []
	for edge in root.incident.get(node, []):
		if root.edges[edge].def.group == group: result.append(edge)
	return result

static func between(root: Dictionary, a: int, b: int, group := 0) -> int:
	for id in root.incident.get(a, []):
		var edge: Dictionary = root.edges[id]
		if group and edge.def.group != group: continue
		if edge.a == b or edge.b == b: return id
	return 0

static func other(edge: Dictionary, node: int) -> int:
	return edge.b if edge.a == node else edge.a

static func neighbors(root: Dictionary, node: int, group: int, segments: bool) -> Array:
	var result := []
	if segments:
		if not root.edges.has(node): return result
		var edge: Dictionary = root.edges[node]
		if edge.def.group != group: return result
		for endpoint in [edge.a, edge.b]:
			if edge.def.relation == "forward" and endpoint == edge.a: continue
			for id in incident(root, endpoint, group):
				if id == node: continue
				var link: Dictionary = root.edges[id]
				if link.def.relation == "forward" and link.a != endpoint: continue
				result.append({"id": id, "via": endpoint})
	else:
		for id in incident(root, node, group):
			var link: Dictionary = root.edges[id]
			if link.def.relation == "forward" and link.a != node: continue
			result.append({"id": other(link, node), "via": id})
	result.sort_custom(func(a,b): return absi(a.id) < absi(b.id))
	return result

# For a lethal event the arena has removed the enemy already. Its
# snapshotted location is a point, never a live handle or damage target.
static func connected(engine, root: Dictionary, start: int, group: int, hops: int, limit: int, origin := Vector2.INF) -> Array:
	if not origin.is_finite():
		if not engine.exists(start):
			engine.fail("LINK_ORIGIN")
			return []
		origin = engine.pos(start)
	var result := []
	var frontier := [start]
	var seen := {start: true}
	for hop in hops:
		var next := []
		for member in frontier:
			var adjacent := neighbors(root, member, group, false)
			engine.inspections += adjacent.size()
			var at: Vector2 = origin if member==start else engine.pos(member)
			for entry in adjacent:
				if seen.has(entry.id) or not engine.exists(entry.id): continue
				var edge: Dictionary = root.edges[entry.via]
				if at.distance_to(engine.pos(entry.id))>edge.def.span: continue
				next.append(entry.id)
				seen[entry.id] = true
		next.sort_custom(func(a, b):
			var ad := origin.distance_squared_to(engine.pos(a))
			var bd := origin.distance_squared_to(engine.pos(b))
			return ad < bd or ad == bd and absi(a) < absi(b))
		for id in next:
			if id < 0: result.append(id)
			if result.size() == limit: return result
		frontier = next
		if frontier.is_empty(): break
	return result

static func start(engine, root: Dictionary, seed: int, action: Dictionary, rid: int, emitted: Dictionary = {}) -> void:
	if not engine.exists(seed) or not engine.reserve(root, "traversals"): return
	var segments: bool = root.edges.has(seed)
	var graph := {}
	var frontier := [seed]
	var reached := {seed: true}
	for depth in range(action.hops + 1):
		var next := []
		for node in frontier:
			graph[node] = neighbors(root, node, action.group, segments)
			for item in graph[node]:
				if reached.has(item.id) or not engine.exists(item.id): continue
				reached[item.id] = true
				next.append(item.id)
		frontier = next
	var traversal := {"id": root.used.traversals, "action": action, "graph": graph, "claimed": {}}
	if engine.receipts:
		traversal.rule = rid
		var chain: Dictionary = emitted.get("cause_chain",{})
		if chain.get("clock",false): traversal.clock = chain.path
	_admit(engine, root, traversal, seed, 0, 0, 0)

static func _admit(engine, root: Dictionary, path: Dictionary, id: int, parent: int, via: int, depth: int) -> void:
	if path.claimed.has(id) or path.claimed.size() >= path.action.visits: return
	if not engine.exists(id) or not engine.reserve(root, "arrivals"): return
	path.claimed[id] = true
	if id > 0: engine.bodies[id].lit = "pending"
	var due: int = engine.tick + (path.action.delay if depth > 0 else 0)
	engine.enqueue({"kind": "hop", "root": root.id, "due": due, "from": parent,
		"via": via, "dest": id, "path": path, "depth": depth, "start": engine.tick})

static func arrive(engine, root: Dictionary, job: Dictionary) -> void:
	if not engine.exists(job.dest) or job.from and (not engine.exists(job.from) or not engine.exists(job.via)):
		if engine.exists(job.dest) and job.dest > 0: engine.bodies[job.dest].lit = "cold"
		return
	var path: Dictionary = job.path
	var action: Dictionary = path.action
	var pos: Vector2 = engine.pos(job.dest)
	if job.dest > 0: engine.bodies[job.dest].lit = "spent"
	engine.record("arrival", {"tick": engine.tick, "id": job.dest, "pos": pos, "depth": job.depth})
	# Topology advances before any optional damage selector. An empty disk
	# cannot prevent the front from traveling through this member.
	if job.depth < action.hops:
		var fan := 0
		for edge in path.graph.get(job.dest, []):
			engine.inspections += 1
			if fan >= action.fan or path.claimed.has(edge.id): continue
			if not engine.exists(edge.id) or not engine.exists(edge.via): continue
			_admit(engine, root, path, edge.id, job.dest, edge.via, job.depth + 1)
			if engine.stopped: return
			fan += 1
	if job.dest > 0 and engine.exists(job.dest):
		var node: Dictionary = engine.bodies[job.dest]
		var e: Dictionary = engine.event(node,"arrival",0,pos)
		if engine.receipts and path.has("clock"): e.signal_path = path.clock
		if engine.receipts and job.depth>0:
			e.signal_rule = path.rule
			e.signal_depth = job.depth
		engine.publish(e)
