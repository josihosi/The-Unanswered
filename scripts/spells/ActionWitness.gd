extends RefCounted
## Optional observer for paired trials and combat verification. A fact is
## attached to one spawned object, even when a delayed burn outlives it.
## The witness has no reference to the world after any callback returns.
const Planar := preload("res://scripts/spells/Battlefield.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
var _radii := {}
var _no_target := {}
var _casts := {}
var _first_casts := {}
var _first_dose := {}
var _objects := {}
var _bearings := {}
var _seen := {}
var _flaws := {}
var _gates := {}
var _pending_reset := {}
var _serial := 0
var _volleys := {}
var _timed := {}
var _events := {}
var walk := Vector2.ZERO
var now := 0
var trigger := ""
var mode := ""

func stamp(e: Dictionary,tick: int) -> void:
	# The same emission is shared by rules handling one occurrence. A
	# later occurrence on the same parent must never complete this one.
	_serial += 1
	e.emission = _serial
	e.event_tick = tick

func context(b: Dictionary,a: Dictionary,e: Dictionary,root: Dictionary,arena,selection: Array,at: Vector2) -> void:
	b.emission = e.get("emission",0)
	b.facing = arena.heading
	b.lag = b.born-e.get("event_tick",b.born)
	b.cause_number = e.get("hit_number",0)
	if e.get("roll_source",false): b.roll_source = true
	# The relay can be retired before its hit rules run. The witness
	# retains its visit count and final paid recipient without the body.
	if e.name=="hit" and e.subject<0 and _objects.has(e.source):
		var parent: Dictionary = _objects[e.source]
		if parent.has("legs") and parent.legs==b.cause_number and _seen.get(e.source,0)==-e.subject and parent.facts.has("handoff"):
			b.last_holder = -e.subject
	if b.def.has("at_site") and selection.is_empty() and a.get("heading","")=="aim": b.aimed = true
	# Compare against the live world without making another selection,
	# moving the spatial cursor, or consuming a draw.
	var candidate: int = b.frame if b.frame<0 and b.frame!=-2000000000 else selection.front() if not selection.is_empty() else 0
	if candidate<0 and arena.targetable(-candidate):
		var origin: Vector2 = e.pos if a.get("at","")=="target" else at
		var distance: float = arena.foes[-candidate].pos.distance_squared_to(origin)
		b.nearest_seen = candidate
		for key in arena.foes:
			if arena.targetable(key) and arena.foes[key].pos.distance_squared_to(origin)<distance-0.001:
				b.erase("nearest_seen")
				break
	match a.get("heading",""):
		"move":
			# The movement is sealed before queued emissions are installed.
			# Retain the measured displacement from stage(), never facing.
			if walk.length()>0.001:
				b.axis = walk.normalized()
				b.relative = "movement"
		"tangent":
			b.axis = e.dir
			b.relative = "parent_direction"
		"aim":
			b.axis = root.aim
			b.relative = "cursor"
		"nearest":
			if not selection.is_empty() and arena.foes.has(-selection.front()):
				b.axis = at.direction_to(arena.foes[-selection.front()].pos)
				b.relative = "enemy_direction"

func _timing(b: Dictionary, row: Dictionary) -> void:
	var series := Vector2i(b.parent,b.type)
	var volley := Vector2i(b.get("emission",0),b.type)
	if not _volleys.has(volley): _volleys[volley] = []
	_volleys[volley].append(row)
	if b.cause=="timer":
		if not _timed.has(series): _timed[series] = []
		var stops: Array = _timed[series]
		if stops.is_empty() or (stops.back().tick<b.born and stops.back().point.distance_to(b.origin)>4):
			stops.append({"tick":b.born,"point":b.origin,"row":row})
		if stops.size() in [3,5]:
			for step in stops: step.row.facts["sites_"+str(stops.size())] = true
	if b.get("lag",0) in [18,30,60]: row.facts["delay_"+str(b.lag)] = true
	if b.get("cause_number",0)>0: row.facts["hit_"+str(b.cause_number)] = true

func _direction(b: Dictionary,delta: Vector2) -> void:
	if not b.has("axis") or delta.length()<10: return
	var dot: float = delta.normalized().dot(b.axis)
	if dot>0.7: note(b.id,b.relative)
	if b.relative=="movement" and dot< -0.7: note(b.id,"against_movement")
	if b.relative=="enemy_direction" and dot< -0.7: note(b.id,"away_from_enemy")

static func _form(def: Dictionary) -> String:
	# Read the actual collider and path. A substitution in a later edit
	# must not inherit another actor's proof merely by keeping its index.
	var path: String = def.get("path",{}).get("kind","")
	match def.kind:
		"point": return "linked_pair" if def.get("layout","")=="span" else "other"
		"shot": return "retrace" if path=="playback" else "projectile"
		"actor": return "familiar"
		"zone":
			match def.shape.kind:
				"strip": return "trail"
				"annulus": return "surrounding_ring" if def.shape.start==def.shape.end else "expanding_ring"
				"disk": return "area"
		"blade":
			if def.has("hinge"): return "closing_pair"
			return "sweep" if path=="swing" else "thrust"
	return "other"

func _axis_placement(id: int, row: Dictionary, point: Vector2) -> void:
	if not row.has("axis_foe"): return
	var to: Vector2 = row.axis_foe-row.axis_origin
	var relative: Vector2 = point-row.axis_origin
	var projection := relative.dot(to.normalized())
	if to.length()<1 or absf(relative.cross(to.normalized()))>0.05: return
	if absf(projection-to.length()*0.5)<0.05: note(id,"between_hero_and_nearest")
	elif projection>to.length()+0.1: note(id,"beyond_nearest")

func birth(b: Dictionary, root: Dictionary, outlines := []) -> void:
	if not _casts.has(b.root): _casts[b.root] = []
	var cluster: Array = _casts[b.root]
	var owner: int = _objects.get(b.parent,{}).get("index",-1)
	var row := {"index":cluster.size(),"actor":b.type,"parent":owner,"facts":{},"origin":root.born,"at":{},
		"cast_number":root.get("cast_ordinal",0)+1}
	if _first_casts.has(b.root) and b.type<=4:
		var arrivals: Dictionary = _first_casts[b.root]
		if not arrivals.has(b.type):
			arrivals[b.type] = {"tick":b.born,"at":b.pos,"dir":b.dir,"index":cluster.size()}
	if owner>=0 and b.get("cause") in ["expire","destroyed","wall","contact","hit","land","lap"]:
		row.start = b.pos
		row.emitter = b.parent
		row.different = not outlines.is_empty() and outlines[_objects[b.parent].actor-1][b.type-1]
	if b.has("nearest_seen"): row.nearest = -b.nearest_seen
	if b.def.has("flight") and b.selected==0:
		# Compare the eventual landing with the cast-time focus, including
		# reach and copy offset. A straight launch toward the cursor is
		# insufficient and the player may move the cursor during flight.
		var center: Vector2 = b.origin+(root.focus-b.origin).limit_length(480.0)
		var room := Planar.ARENA.grow(-5)
		row.expected_focus = (center+b.scatter).clamp(room.position,room.end)
	if b.def.get("push_direction","")=="away_from_owner": row.hero_impulse = true
	if b.has("last_holder"): row.holder = b.last_holder
	if b.def.has("handoff"): row.legs = b.def.path.legs
	if not _events.has(b.root): _events[b.root] = {}
	var group: Dictionary = _events[b.root]
	var key: int = b.get("emission",0)
	if not group.has(key): group[key] = group.size()
	row.emission = group[key]
	if b.has("cause"): _timing(b,row)
	if b.has("peer"): row.peer = _objects.get(b.peer,{}).get("index",-1)
	if b.def.kind=="link" and _objects.has(b.a) and _objects.has(b.b) and _objects[b.a].form=="linked_pair" and _objects[b.b].form=="linked_pair":
		row.ends = [b.a,b.b]
		# A static line has a measurable facing even when the hero is
		# standing still. Compare its normal and midpoint, not its travel.
		var normal: Vector2 = (b.pb-b.pa).orthogonal().normalized()
		var midpoint: Vector2 = (b.pa+b.pb)*0.5
		for endpoint in row.ends:
			note(endpoint,"connected_pair")
			var dir: Vector2 = _bearings[endpoint]
			if absf(normal.dot(dir))<0.98: continue
			_axis_placement(endpoint,_objects[endpoint],midpoint)
			if absf(dir.x)>0.7: note(endpoint,"right" if dir.x>0 else "left")
			if absf(dir.y)>0.7: note(endpoint,"down" if dir.y>0 else "up")
			if (midpoint-root.origin).dot(dir)>20: note(endpoint,"ahead")
	_objects[b.id] = row
	cluster.append(row)
	_bearings[b.id] = b.dir
	note(b.id,"present")
	if b.dir.dot(b.get("facing",Vector2.ZERO))>0.98: note(b.id,"facing")
	# A common multiple proves neither cadence by itself. Attribute a
	# counted step only to the rule that fired and its own descendants.
	var interval: int = b.get("stride_interval",0)
	if owner>=0: interval = _objects[b.parent].get("stride_interval",0)
	if interval>0 and root.get("stride",0)>0 and root.stride%interval==0:
		row.stride_interval = interval
		note(b.id,"stride_"+str(interval))
	if b.get("roll_source",false): note(b.id,"roll_source")
	if b.get("aimed",false): note(b.id,"aim_site")
	if b.frame<0 and b.frame==b.get("trigger_foe",0): note(b.id,"original_frame")
	if owner>=0:
		var prior: Dictionary = _objects[b.parent]
		if b.get("cause")=="land" and prior.has("landing") and b.pos.distance_to(prior.landing)<0.05:
			note(b.id,"at_landing_site")
		if b.get("cause")=="lap" and prior.has("lap_point"):
			# Check the actual birth position against this specific emitter.
			# Neither the rule name nor another copy proves a launch site.
			if b.pos.distance_to(prior.lap_point)<0.05: note(b.id,"lap_at_body")
			if b.pos.distance_to(prior.lap_pivot)<0.05: note(b.id,"lap_at_center")
		if b.get("cause","")=="expire" and prior.facts.has("has_hp") and prior.facts.has("expired") and not prior.facts.has("destroyed"):
			note(b.id,"survived_source")
		if b.get("cause","") in ["expire","destroyed"] and (_form(b.def)!=prior.form or prior.path!=b.def.get("path",{}).get("kind","")):
			note(b.id,"role_changed")
			if not outlines.is_empty() and outlines[prior.actor-1][b.type-1]:
				note(b.id,"replacement")
		note(b.id,"child")
		note(b.parent,"emitted")
		if b.born>_objects[b.parent].at.present+root.born: note(b.id,"after_parent")
	if b.has("nearest_seen"):
		if b.has("site_foe") and b.selected==b.nearest_seen:
			row.axis_origin = b.site_from
			row.axis_foe = b.site_foe
			if not b.def.has("layout"): _axis_placement(b.id,row,b.pos)
		note(b.id,"nearest_pick")
		if b.frame==b.nearest_seen: note(b.id,"nearest_frame")
	if b.def.kind=="shot" and b.def.shape.kind=="disk":
		disk_size(b,false)
	else:
		if b.def.get("art_extent",100)>100: note(b.id,"oversize")
		if b.def.get("art_extent",100)<100: note(b.id,"undersize")
	if b.frame==0 and b.origin.distance_to(root.origin)<0.5: note(b.id,"cast_site")
	if root.has("stride_before"):
		if root.stride_before<=0.01 and root.stride_now>0.01: note(b.id,"start_walking_cast")
		if root.stride_before>0.01 and root.stride_now<=0.01: note(b.id,"stop_walking_cast")
	elif trigger!="" and trigger not in ["start_walking","stop_walking"]:
		note(b.id,trigger+"_cast")
	if mode!="" and root.slot>0:
		note(b.id,mode+"_selection")
		if mode=="seeded": note(b.id,"branch_"+str(root.slot))
	note(b.id,b.get("cause","cast")+"_source")
	row.form = _form(b.def)
	row.path = b.def.get("path",{}).get("kind","")
	note(b.id,"form_"+row.form)
	if b.has("trigger_foe"): note(b.id,"has_subject")
	if b.def.has("layout"): note(b.id,b.def.layout)
	if b.credit=="ally": note(b.id,"ally")
	if b.frame>0 and b.frame==b.parent: note(b.id,"parent_frame")
	if b.frame<0 and b.frame!=-2000000000:
		note(b.id,"foe_frame")
		if b.def.get("only_victim",false): row.anchor_foe = -b.frame
	if b.frame==-2000000000: note(b.id,"hero_frame")
	if b.frame==0: note(b.id,"world_frame")
	var placement: Vector2 = b.origin-root.origin
	var projection: float = placement.dot(b.get("facing",Vector2.ZERO))
	if absf(projection)>20: note(b.id,"placed_in_front" if projection>0 else "placed_behind")
	# A planted object has no travel vector. Measure the actual cast-to-site
	# offset, including short placements in a row, against the walk axis.
	if placement.dot(b.dir)>20 and b.def.get("path",{}).get("kind")=="fixed":
		_direction(b,placement)
	if placement.dot(b.dir)>100:
		_direction(b,placement)
		note(b.id,"ahead")
		if b.def.get("path",{}).get("kind")=="fixed":
			if absf(placement.x)>=100: note(b.id,"left" if placement.x<0 else "right")
			if absf(placement.y)>=100: note(b.id,"up" if placement.y<0 else "down")
	if b.born>=root.born+30: note(b.id,"later")
	if b.def.has("vitality"): note(b.id,"has_hp")

# Small ranges of physical collider sizes for the same definition. Keep
# the per-instance evidence separate so a later growth cannot prove size
# at birth, or substitute the first hit of a different shot.
static func _size(ranges: Dictionary, part: int, moment: String, radius: float) -> void:
	if not ranges.has(part): ranges[part] = {}
	var bounds: Array = ranges[part].get(moment,[radius,radius])
	ranges[part][moment] = [minf(radius,bounds[0]),maxf(radius,bounds[1])]

func disk_size(b: Dictionary, contact: bool) -> void:
	if not _objects.has(b.id): return
	var radius: float = b.get("earned_radius",b.def.shape.radius)
	_size(_radii,b.type,"first_hit" if contact else "launch",radius)
	var tag := "oversize" if radius>C.SHOT_RADII.medium else "undersize" if radius<C.SHOT_RADII.medium else ""
	if contact:
		var facts: Dictionary = _objects[b.id].facts
		for required in ["oversize","undersize"]:
			if facts.has(required): note(b.id,required+"_on_hit" if required==tag else "lost_"+required)
	elif tag!="": note(b.id,tag)

func no_target(part: int) -> void:
	_no_target[part] = true

func note(id: int, key: String) -> void:
	if _objects.has(id):
		var row: Dictionary = _objects[id]
		# Keep the segment's physical receipts separate from a touch
		# at an endpoint. Only its actual two live endpoints inherit them.
		if row.has("ends") and key in ["paid","crossed","damage","stun","slow","wet","shock","venom_tick","fire_tick","outward","inward","owner_push","away_from_hero","panic","fear","charm","ally_hit","transfigure","shrink"]:
			for endpoint in row.ends: note(endpoint,"link_"+key)
		if key=="burn" and row.facts.has(key) and row.at.get(key,-1)<now-row.origin: row.facts.several_ticks = true
		row.facts[key] = true
		if not row.at.has(key): row.at[key] = now-row.origin

func flaw(id: int, key: String) -> void:
	if _objects.has(id): _flaws[str(_objects[id].actor)+"."+key] = true

func condition(id: int, test: String, passed: bool) -> void:
	var key := str(id)+"."+test
	_gates[key] = _gates.get(key,0) | (1 if passed else 2)

func movement(b: Dictionary, mode: String, age: int) -> void:
	if age==1 and b.def.kind=="blade" and _pending_reset.has(b.type):
		var prior: int = _pending_reset[b.type]
		_pending_reset.erase(b.type)
		# The next swing's actual reach, not simply a reset notification.
		if b.get("blade",b.def.shape).reach==b.def.shape.reach:
			note(prior,"next_swing_reset")
	if b.get("carried",0)<0:
		var carrier: Dictionary = _objects[b.id]
		if carrier.get("passenger",0)==-b.carried:
			if not carrier.has("picked_up"): carrier.picked_up = b.pos
			if b.pos.distance_to(carrier.picked_up)>=12: note(b.id,"carried_live")
	if mode in ["orbit","spiral"] and not b.approach and not b.discontinuous and not b.detached and not b.cutoff and b.def.get("curve")!="figure_eight":
		# Compare physical positions about the moving pivot. A travelling
		# pivot or a mirrored sign in the authored graph proves nothing.
		var incoming: Vector2 = b.before-b.old_center
		var outgoing: Vector2 = b.pos-b.center
		if incoming.length_squared()>1.0 and outgoing.length_squared()>1.0:
			var turn := incoming.angle_to(outgoing)
			if absf(turn)<PI*0.5 and absf(turn)>0.0001:
				var key := "clockwise" if turn>0 else "counterclockwise"
				var row: Dictionary = _objects[b.id]
				row[key] = row.get(key,0.0)+absf(turn)
				if row[key]>=0.28: note(b.id,key)
	if b.def.kind=="blade":
		# The tip traverses an arc. Its tangent is not the forward axis of a
		# swing. Use the live reach vector near the middle of the strike.
		var c: Dictionary = b.get("blade",b.def.shape)
		if absi(2*(age-c.windup)-c.active)<=1: _direction(b,b.pos-b.center)
	if age<3: return
	if age==3 and b.frame==0 and b.pos.distance_to(b.origin)<0.1 and mode=="fixed": note(b.id,"stationary")
	if age>=60: note(b.id,"lived_second")
	var facts: Dictionary = _objects[b.id].facts
	if b.has("site_from") and b.pos.distance_to(b.origin)<0.1: note(b.id,"stationary")
	if b.def.has("at_center") and mode=="fixed" and b.frame==0 and b.pos.distance_to(Planar.ARENA.get_center())<0.01: note(b.id,"midpoint")
	if mode=="orbit" and not b.approach:
		if b.def.has("curve"):
			var q: Vector2 = (b.pos-b.center)/float(b.def.path.radius)
			if b.def.curve=="figure_eight":
				if q.length()<0.1: note(b.id,"cross_center")
				if absf(q.x)>0.5 and absf(q.y)>0.25: note(b.id,"left_lobe" if q.x<0 else "right_lobe")
			else:
				if absf(q.x)>0.95: note(b.id,"long_axis")
				if absf(q.x)<0.1 and absf(q.y)>0.45: note(b.id,"short_axis")
		if not facts.has("orbit_arc") and b.travelled>=24 and absf(angle_difference(b.base,(b.pos-b.center).angle()))>0.28: note(b.id,"orbit_arc")
	elif mode=="follow" and b.travelled>=12:
		note(b.id,"follow_motion")
		if b.frame==-2000000000: note(b.id,"follows_hero")
	elif mode=="fixed" and b.frame!=0 and b.travelled>=12:
		note(b.id,"follow_motion")
		# This actor must still be moving with the very enemy it hit.
		# A brief collision, a nearby hit or a different sibling is insufficient.
		var row: Dictionary = _objects[b.id]
		if age>=6 and row.has("anchor_foe") and row.anchor_foe==-b.frame and b.pos.distance_squared_to(b.center)<0.01 \
				and row.get("targets",{}).has(row.anchor_foe) and row.targets.size()==1:
			note(b.id,"attached_after_hit")
	elif mode=="spiral" and b.travelled>=24: note(b.id,"spiral")
	elif mode=="playback" and b.travelled>=12: note(b.id,"playback")
	if b.def.shape.kind=="strip" and b.travelled>=12: note(b.id,"strip_motion")
	if b.def.shape.kind=="annulus" and age>=12: note(b.id,"holds_radius" if b.def.shape.start==b.def.shape.end else "ring_expanded")
	if b.travelled>=16 and not facts.has("forward"):
		note(b.id,"travel")
		var delta: Vector2 = b.pos-b.origin
		if _objects[b.id].has("start") and not _objects[b.id].has("outgoing") and delta.length()>12:
			_objects[b.id].outgoing = delta.normalized()
		if b.def.kind!="blade": _direction(b,delta)
		if delta.dot(_bearings[b.id])>=12: note(b.id,"forward")
		if absf(delta.x)>=12: note(b.id,"left" if delta.x<0 else "right")
		if absf(delta.y)>=12: note(b.id,"up" if delta.y<0 else "down")
	if b.def.has("steps") and b.get("stage","")=="dwell" and b.speed<0.05: note(b.id,"still_phase")

# An emitter can be travelling forward while a contacted foe is sent
# backward. Retain the signed displacement of the subject separately.
func _recipient(id: int, who: String, delta: Vector2) -> void:
	if delta.length()<0.001: return
	var unit := delta.normalized()
	if absf(unit.x)>0.7: note(id,who+("_left" if unit.x<0 else "_right"))
	if absf(unit.y)>0.7: note(id,who+("_up" if unit.y<0 else "_down"))
	if walk.length()>0.001:
		var projected := unit.dot(walk.normalized())
		if absf(projected)>0.7: note(id,who+("_movement" if projected>0 else "_against_movement"))

func event(kind: String, data: Dictionary) -> void:
	if kind=="cast" and _first_casts.size()<4 and data.has("cast"): _first_casts[data.cast] = {}
	var id: int = data.get("id",0)
	if not _objects.has(id): return
	if kind in ["fled","push","pull"]: _recipient(id,"foe",data.pos-data.origin)
	elif kind in ["dash","recoil","glide","grapple","backtrack","steer","exchange","evade"]: _recipient(id,"player",data.pos-data.from)
	if kind=="retire":
		_objects[id].departed = now
		_objects[id].ended_at = data.pos
	if kind=="handoff" and _objects[id].facts.has("handoff"): note(id,"many_handoffs")
	if kind=="miss_reset": _pending_reset[_objects[id].actor] = id
	if kind=="grow" and data.has("reach") and data.level>1: note(id,"stacked_reach")
	if kind=="retrieve":
		var entry: Dictionary = _objects[id]
		if not entry.has("materials"): entry.materials = {}
		entry.materials[data.serial] = true
		if data.has("carrier") and data.carrier.distance_to(data.from)<=14 and data.start.distance_to(data.from)>20: note(id,"fetched")
	match kind:
		"hold":
			_objects[id].passenger = data.target
			_objects[id].erase("picked_up")
		"remember":
			if not _objects[id].has("sites"): _objects[id].sites = {}
			_objects[id].sites[data.target] = {"at":data.pos,"from":data.from}
			note(id,"remember")
		"visited":
			var row: Dictionary = _objects[id]
			var record: Dictionary = row.get("sites",{}).get(data.target,{})
			if not record.is_empty() and data.duration>0 and data.pos.distance_to(record.at)<0.1:
				row.sites.erase(data.target)
				if row.facts.has("visited"): note(id,"several_visits")
				note(id,"visited")
				if record.from.distance_to(data.pos)>20: note(id,"traveled_to_site")
		"fled":
			if data.pos.distance_to(data.at)>data.origin.distance_to(data.at):
				note(id,"fled_object" if data.object else "fled_hero")
		"lap":
			if data.degrees>=359.95:
				note(id,"full_turn")
				_objects[id].lap_point = data.pos
				_objects[id].lap_pivot = data.at
		"recovery":
			if data.amount>0:
				if _first_dose.is_empty() and (not data.has("helper") or _objects.has(data.helper)):
					_first_dose = {"cast_number":_objects[id].cast_number,"source_part":_objects[id].actor,"hp":data.amount,
						"recipient_part":_objects[data.helper].actor if data.has("helper") else "hero"}
					if data.has("radius") and data.has_all(["pos","at"]):
						_first_dose.distance_px = roundi(data.pos.distance_to(data.at))
						_first_dose.radius_px = data.radius
						_first_dose.dwell_ticks = data.get("duration",0)
				if data.has("helper"):
					if data.helper!=id and _objects.has(data.helper) and data.before>0 and data.after>data.before and data.duration>=12 and data.pos.distance_to(data.at)<=data.radius:
						note(id,"mend")
					return
				if data.get("bank",0)>0 and _objects[id].facts.has("return"): note(id,"return_heal")
				_objects[id].payments = _objects[id].get("payments",0)+1
				note(id,"heal")
				if data.get("inside",false) and data.pos.distance_to(data.at)<=data.radius: note(id,"sanctuary")
		"hit":
			if data.has("boundary"):
				var distance: float = data.actor_at.distance_to(data.recipient_at)
				if distance<=data.reach: note(id,"inside_hit" if distance<=data.boundary else "outside_hit")
			var row: Dictionary = _objects[id]
			if not row.has("targets"): row.targets = {}
			if not row.targets.has(data.target): row.targets[data.target] = now
			if row.has("emitter"):
				# Store only anonymous comparisons. The parent must have
				# actually affected this recipient on an earlier tick.
				var paid: Dictionary = _objects[row.emitter].get("targets",{})
				if paid.has(data.target) and paid[data.target]<now:
					note(id,"same_recipient_later")
				elif not paid.is_empty():
					note(id,"foreign_followup")
			if data.target==row.get("holder",0): note(id,"last_holder_hit")
			if data.target==_objects[id].get("nearest",0): note(id,"nearest_hit")
			if data.amount>0: note(id,"damage")
			if data.get("crossed",false): note(id,"crossed")
			note(id,"paid")
			if _seen.has(id) and _seen[id]!=data.target: note(id,"distinct")
			_seen[id] = data.target
		"recoil","dash","glide":
			if (data.pos-data.from).dot(_bearings[id])*(-1 if kind=="recoil" else 1)>0.01: note(id,kind)
			else: flaw(id,"travel_reversed")
		"evade":
			if data.gap>data.previous_gap+0.001 and data.pos.distance_to(data.from)>0: note(id,"evade")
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
			if hero_change>0.001:
				note(id,"away_from_hero")
				if kind=="push" and _objects[id].get("hero_impulse",false) and data.at.distance_to(data.from)<0.001:
					note(id,"owner_push")
			if hero_change< -0.001: note(id,"toward_hero")
			if kind=="push" and change>0.001 and not _objects[id].get("hero_impulse",false): note(id,"object_push")
		"wall":
			note(id,"wall")
			if data.speed>0: note(id,"reflection")
		"absorb","refill":
			if data.amount>0: note(id,kind)
			if data.amount>0 and data.get("runner_up",-1.0)>=0 and data.helper!=id:
				if data.distance+0.01<data.runner_up: note(id,"shield_nearest")
				if data.distance>data.runner_up+0.01: note(id,"shield_farthest")
		"stage": note(id,"stage_"+data.motion)
		"return":
			if not data.has("destination"): note(id,"returned_hero")
			elif data.hero.distance_to(data.origin)>16:
				if data.pos.distance_to(data.origin)<0.1: note(id,"returned_launch")
				if data.pos.distance_to(data.hero)<0.1: note(id,"returned_hero")
			note(id,"return")
		"land":
			_objects[id].landing = data.pos
			note(id,"land")
			if data.target==0 and _objects[id].has("expected_focus") and data.pos.distance_to(_objects[id].expected_focus)<0.05:
				note(id,"aim_landing")
		"rebound","attach","close","wound","destroyed","handoff","catch","converge","ally_hit",\
			"turn","retrieve","exchange","backtrack","divert","steer","reclaim","pursue","reset_speed","grow","accelerate","decelerate","miss_reset":
			note(id,kind)
			if data.get("cause")=="hero_hurt" and kind in ["accelerate","decelerate"]:
				note(id,"faster_on_hero_damage" if data.speed>data.base else "slower_on_hero_damage")

# Keep cast order before deduplication. This describes one trial only.
# A launch coincidence is not a claim about later movement or damage.
func _preview() -> Dictionary:
	var first := []
	var pairs := []
	var info := {}
	for key in _first_casts:
		var parts: Dictionary = _first_casts[key]
		first.append(parts.keys())
		for n in parts:
			var start: Dictionary = parts[n]
			for m in parts:
				if m>=n or [m,n] in pairs: continue
				var other: Dictionary = parts[m]
				if start.tick==other.tick and start.at.is_equal_approx(other.at) and start.dir.is_equal_approx(other.dir):
					pairs.append([m,n])
			var rows: Array = _casts[key]
			var row: Dictionary = rows[start.index]
			if info.has("switch") or row.parent<0 or not row.facts.has("replaced_in_place"): continue
			var source: Dictionary = rows[row.parent]
			if not parts.has(source.actor) or parts[source.actor].index!=row.parent: continue
			info["switch"] = {"cast_number":row.cast_number,"from":source.actor,"to":n,"retired":source.departed-source.origin,
				"born":row.at.present,"source_displacement_px":roundi(source.ended_at.distance_to(parts[source.actor].at)),
				"source_first_hit":source.at.get("paid","none"),"next_first_hit":row.at.get("paid","none")}
	if not first.is_empty(): info.spawned_parts_by_cast = first
	if not pairs.is_empty(): info.same_start_tick_point_and_heading = pairs
	if not _first_dose.is_empty(): info.paid_heal = _first_dose.duplicate()
	return info

func result() -> Dictionary:
	# Renumber the parent inside each cast. Discard coordinates, serials
	# and global time. Deduplicate equivalent observations, never union two casts.
	var casts := []
	var pieces := {}
	for volley_key in _volleys:
		var volley: Array = _volleys[volley_key]
		if volley.size() not in [1,2,3]: continue
		for item in volley: item.facts["copies_"+str(volley.size())] = true
		if volley.size()==1 and volley.front().has("emitter"):
			var child: Dictionary = volley.front()
			var previous: Dictionary = _objects[child.emitter]
			# Only same-tick succession where the source actually vanished.
			# Contact uses a swept position within the last simulation step.
			if previous.get("departed",-1)==child.origin+child.at.get("present",-2) and child.facts.has("after_parent") and child.start.distance_to(previous.ended_at)<=12:
				child.facts.replaced_in_place = true
				child.at.replaced_in_place = child.at.present
				if child.different:
					child.facts.new_outline = true
					child.at.new_outline = child.at.present
		# Count identical copies per type, but allow several deliberately
		# different projectile types to split off on the same contact.
		for item in volley:
			if not item.has("emitter") or item.form!="projectile" or not volley_key.x: continue
			var key := Vector3i(volley_key.x,item.emitter,item.origin+item.at.present)
			if not pieces.has(key): pieces[key] = []
			pieces[key].append(item)
	for volley in pieces.values():
		# A split is the disappearance of a particular emitter and
		# diverging trajectories from a shared point. A simultaneous
		# cast, a row, or an emitter that survives is not a shatter.
		if volley.size()<2 or not volley.front().has("emitter"): continue
		var origin: Dictionary = volley.front()
		var emitter: Dictionary = _objects[origin.emitter]
		if emitter.get("departed",-1)!=origin.origin+origin.at.get("present",-2): continue
		if not volley.all(func(obj):return obj.form=="projectile" and obj.get("emitter")==origin.emitter and obj.has("outgoing") and obj.start.distance_to(origin.start)<4): continue
		if not volley.any(func(obj):return obj.outgoing.dot(origin.outgoing)<0.75): continue
		for item in volley:
			item.facts.fragmented = true
			item.at.fragmented = item.at.travel
	for rows in _casts.values():
		var episode := []
		for row in rows:
			var keys: Array = row.facts.keys()
			if row.has("materials"):
				var size: int = row.materials.size()
				if size in [1,2,3]: keys.append("materials_"+["","one","two","three"][size])
				if size>1: keys.append("materials_several")
			if row.has("targets"):
				var count: int = row.targets.size()
				if count in [1,2,3]: keys.append("targets_"+["","one","two","three"][count])
				if count>1: keys.append("targets_several")
			if row.get("payments",0)>0: keys.append("once" if row.payments==1 else "multiple_payments")
			keys.sort()
			# Relative first observation times allow an independent order
			# check, even on the same object. Never store wall clock or IDs.
			var record := [row.actor,row.parent,keys,row.get("peer",-1),row.emission,row.at.duplicate()]
			episode.append(record)
		if episode not in casts: casts.append(episode)
	return {"episodes":casts,"preview":_preview(),"reversed":_flaws.keys(),"gates":_gates.duplicate(),
		"shot_radii":_radii.duplicate(true),"no_target":_no_target.keys()}

static func merge(target: Dictionary, sample: Dictionary) -> void:
	var view: Dictionary = sample.get("preview",{})
	if not view.is_empty():
		# Choose one actual encounter. Never splice casts from different
		# trials to suggest a working sequence. Keep the first on ties.
		var best: Dictionary = target.get("preview",{})
		if _detail(view)>_detail(best): target.preview = view
	for id in sample.get("shot_radii",{}):
		if not target.has("shot_radii"): target.shot_radii = {}
		for moment in sample.shot_radii[id]:
			for radius in sample.shot_radii[id][moment]: _size(target.shot_radii,id,moment,radius)
	for id in sample.get("no_target",[]):
		if not target.has("no_target"): target.no_target = []
		if id not in target.no_target: target.no_target.append(id)
	for episode in sample.episodes:
		if episode not in target.episodes: target.episodes.append(episode)
	for k in sample.reversed:
		if k not in target.reversed: target.reversed.append(k)
	for key in sample.gates:
		target.gates[key] = target.gates.get(key,0) | sample.gates[key]

static func _detail(scene: Dictionary) -> int:
	return scene.get("spawned_parts_by_cast",[]).size()+5*int(scene.has("paid_heal"))+5*int(scene.has("switch"))
