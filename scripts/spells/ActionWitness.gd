extends RefCounted
## Optional observer for paired trials and combat verification. A fact is
## attached to one spawned object, even when a delayed burn outlives it.
## The witness has no reference to the world after any callback returns.
var _casts := {}
var _objects := {}
var _bearings := {}
var _seen := {}
var _flaws := {}
var _gates := {}

func birth(b: Dictionary, root: Dictionary) -> void:
	if not _casts.has(b.root): _casts[b.root] = []
	var cluster: Array = _casts[b.root]
	var owner: int = _objects.get(b.parent,{}).get("index",-1)
	var row := {"index":cluster.size(),"actor":b.type,"parent":owner,"facts":{}}
	if b.has("peer"): row.peer = _objects.get(b.peer,{}).get("index",-1)
	_objects[b.id] = row
	cluster.append(row)
	_bearings[b.id] = b.dir
	note(b.id,b.get("cause","cast")+"_source")
	if b.has("trigger_foe"): note(b.id,"has_subject")
	if b.def.has("layout"): note(b.id,b.def.layout)
	if b.credit=="ally": note(b.id,"ally")
	if b.frame>0 and b.frame==b.parent: note(b.id,"parent_frame")
	if b.frame<0 and b.frame!=-2000000000: note(b.id,"foe_frame")
	if b.frame==-2000000000: note(b.id,"hero_frame")
	if b.frame==0: note(b.id,"world_frame")
	var placement: Vector2 = b.origin-root.origin
	if placement.dot(b.dir)>100:
		note(b.id,"ahead")
		if b.def.get("path",{}).get("kind")=="fixed":
			if absf(placement.x)>=100: note(b.id,"left" if placement.x<0 else "right")
			if absf(placement.y)>=100: note(b.id,"up" if placement.y<0 else "down")
	if b.born>=root.born+30: note(b.id,"later")
	if b.def.has("vitality"): note(b.id,"has_hp")

func note(id: int, key: String) -> void:
	if _objects.has(id): _objects[id].facts[key] = true

func flaw(id: int, key: String) -> void:
	if _objects.has(id): _flaws[str(_objects[id].actor)+"."+key] = true

func condition(id: int, test: String, passed: bool) -> void:
	var key := str(id)+"."+test
	_gates[key] = _gates.get(key,0) | (1 if passed else 2)

func movement(b: Dictionary, mode: String, age: int) -> void:
	if age<3: return
	var facts: Dictionary = _objects[b.id].facts
	if mode=="orbit":
		if b.def.has("curve"):
			var q: Vector2 = (b.pos-b.center)/float(b.def.path.radius)
			if b.def.curve=="figure_eight":
				if q.length()<0.1: note(b.id,"cross_center")
				if absf(q.x)>0.5 and absf(q.y)>0.25: note(b.id,"left_lobe" if q.x<0 else "right_lobe")
			else:
				if absf(q.x)>0.95: note(b.id,"long_axis")
				if absf(q.x)<0.1 and absf(q.y)>0.45: note(b.id,"short_axis")
		if not facts.has("orbit_arc") and b.travelled>=24 and absf(angle_difference(b.base,(b.pos-b.center).angle()))>0.28: note(b.id,"orbit_arc")
	elif mode=="follow" and b.travelled>=12: note(b.id,"follow_motion")
	elif mode=="fixed" and b.frame!=0 and b.travelled>=12: note(b.id,"follow_motion")
	elif mode=="spiral" and b.travelled>=24: note(b.id,"spiral")
	elif mode=="playback" and b.travelled>=12: note(b.id,"playback")
	if b.def.shape.kind=="strip" and b.travelled>=12: note(b.id,"strip_motion")
	if b.def.shape.kind=="annulus" and age>=12: note(b.id,"holds_radius" if b.def.shape.start==b.def.shape.end else "ring_expanded")
	if b.travelled>=16 and not facts.has("forward"):
		note(b.id,"travel")
		var delta: Vector2 = b.pos-b.origin
		if delta.dot(_bearings[b.id])>=12: note(b.id,"forward")
		if absf(delta.x)>=12: note(b.id,"left" if delta.x<0 else "right")
		if absf(delta.y)>=12: note(b.id,"up" if delta.y<0 else "down")
	if b.def.has("steps") and b.get("stage","")=="dwell" and b.speed<0.05: note(b.id,"still_phase")

func event(kind: String, data: Dictionary) -> void:
	var id: int = data.get("id",0)
	if not _objects.has(id): return
	match kind:
		"recovery":
			if data.amount>0: note(id,"heal")
		"hit":
			if data.amount>0: note(id,"damage")
			note(id,"paid")
			if _seen.has(id) and _seen[id]!=data.target: note(id,"distinct")
			_seen[id] = data.target
		"recoil","dash","glide":
			if (data.pos-data.from).dot(_bearings[id])*(-1 if kind=="recoil" else 1)>0.01: note(id,kind)
			else: flaw(id,"travel_reversed")
		"grapple":
			if data.pos.distance_to(data.at)<data.from.distance_to(data.at): note(id,"grapple")
			else: flaw(id,"travel_reversed")
		"push","pull":
			if data.has("axis"):
				var moved: Vector2 = data.pos-data.origin
				if moved.dot(data.axis)>0.001:
					note(id,data.basis)
					if data.basis=="along_aim":
						if absf(moved.x)>0.1: note(id,"right" if moved.x>0 else "left")
						if absf(moved.y)>0.1: note(id,"down" if moved.y>0 else "up")
				else: flaw(id,"reversed")
				return
			var change: float = data.pos.distance_to(data.from)-data.origin.distance_to(data.from)
			if change*(1 if kind=="push" else -1)>0.001: note(id,"outward" if kind=="push" else "inward")
			elif change*(1 if kind=="push" else -1)<-0.001: flaw(id,"reversed")
			var hero_change: float = data.pos.distance_to(data.at)-data.origin.distance_to(data.at)
			if hero_change>0.001: note(id,"away_from_hero")
			if hero_change< -0.001: note(id,"toward_hero")
		"wall":
			note(id,"wall")
			if data.speed>0: note(id,"reflection")
		"absorb","refill":
			if data.amount>0: note(id,kind)
		"stage": note(id,"stage_"+data.motion)
		"return","rebound","attach","land","close","wound","destroyed","handoff","catch","release","converge","ally_hit",\
			"turn","retrieve","exchange","backtrack","divert","steer","reclaim","pursue","reset_speed","grow","accelerate","miss_reset":
			note(id,kind)

func result() -> Dictionary:
	# Renumber the parent inside each cast. Discard coordinates, serials
	# and time. Deduplicate equivalent observations, never union two casts.
	var casts := []
	for rows in _casts.values():
		var episode := []
		for row in rows:
			var keys: Array = row.facts.keys()
			keys.sort()
			var record := [row.actor,row.parent,keys]
			if row.has("peer"): record.append(row.peer)
			episode.append(record)
		if episode not in casts: casts.append(episode)
	return {"episodes":casts,"reversed":_flaws.keys(),"gates":_gates.duplicate()}

static func merge(target: Dictionary, sample: Dictionary) -> void:
	for episode in sample.episodes:
		if episode not in target.episodes: target.episodes.append(episode)
	for k in sample.reversed:
		if k not in target.reversed: target.reversed.append(k)
	for key in sample.gates:
		target.gates[key] = target.gates.get(key,0) | sample.gates[key]
