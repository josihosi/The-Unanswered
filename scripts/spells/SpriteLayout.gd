extends RefCounted
## A semantic sketch is an arrangement of independently chosen primitives.
## Pack each accent into a visible socket before the ordinary raster checks.
## Sprite space never supplies a reach, collision shape or gameplay anchor.
const Raster := preload("res://scripts/spells/SpriteCompiler.gd")
const SHAPES := ["ellipse","diamond","capsule","triangle","wedge","crescent","arc","rectangle","taper","line"]
const PLACES := ["face","top","bottom","front","back","upper_pair","side_pair","lower_pair","feet_pair","horn_pair"]
const SLOTS := [Vector2i(3,-1),Vector2i(0,-7),Vector2i(0,7),Vector2i(7,0),Vector2i(-7,0),
	Vector2i(6,-3),Vector2i(7,0),Vector2i(6,3),Vector2i(4,6),Vector2i(4,-6)]
const PAIRS := [9,5,6,7,8]

static func _part(role: String, shape: String, w: int, h: int, pos: Vector2i, ink: int) -> Dictionary:
	return {"role":role,"shape":shape,"parent":0 if role=="body" else 1,"w":w,"h":h,
		"pivot":4,"socket":4,"x":pos.x,"y":pos.y,"z":0 if role=="body" else 1,"turn":0,
		"mirror":"none","ink":ink,"pose":"still","travel":0,"swing":0,"phase":0}

# Reserve pairs first. Two parts asking for the same location use the nearest
# free socket, with stable tie breaking. No requested piece gets discarded.
static func _positions(details: Array) -> Array:
	var out := []
	out.resize(details.size())
	var used := {}
	for paired in [true,false]:
		for i in details.size():
			var desired := PLACES.find(details[i].place)
			if (desired in PAIRS)!=paired: continue
			var best := -1
			var distance := 1000
			for index in (PAIRS if paired else range(SLOTS.size())):
				var v: Vector2i = SLOTS[index]
				if used.has(v) or paired and used.has(Vector2i(-v.x,v.y)): continue
				var difference := v.distance_squared_to(SLOTS[desired])
				if difference<distance:
					best = index
					distance = difference
			if best<0: return []
			var at: Vector2i = SLOTS[best]
			used[at] = true
			if paired: used[Vector2i(-at.x,at.y)] = true
			out[i] = best
	return out

static func _figure(sketch: Dictionary, slots: Array, compact: bool) -> Dictionary:
	var span: Vector2i = {"round":Vector2i(12,12),"wide":Vector2i(14,9),"tall":Vector2i(9,14)}[sketch.aspect]
	# A square capsule degenerates to a circle. Retain a short flat span
	# so it remains distinguishable even in the round aspect.
	if sketch.silhouette=="capsule" and sketch.aspect=="round": span = Vector2i(13,11)
	var base := _part("body",sketch.silhouette,span.x,span.y,Vector2i.ZERO,1)
	base.pose = "breathe"
	base.travel = 1
	if sketch.motion=="bank": base.swing = 1
	var art := {"size":24,"scale":150,"palette":sketch.palette,"motion":sketch.motion,"period":24,
		"stride":16,"parts":[base],"sockets":[{"name":"grip","part":1,"x":0,"y":0}]}
	var emitter := 1
	var gaze := 1
	var trail := 1
	for i in sketch.details.size():
		var detail: Dictionary = sketch.details[i]
		var role: String = detail.role
		var place: Vector2i = SLOTS[slots[i]]
		var width := 5
		var height := 3
		match role:
			"eye": width = 3
			"head","shell","wing": height = 5
			"limb","tail","crest","appendage": height = 2
		if compact:
			width = 3
			height = 3
		# A hollow arc sampled on an integer center needs at least four
		# rows to have a visible band between its inner and outer radii.
		if detail.shape=="arc":
			width = 4
			height = 4
		var p := _part(role,detail.shape,width,height,place,{"dark":0,"accent":2,"glow":3}[detail.ink])
		if detail.place.ends_with("_pair"): p.mirror = "part"
		p.turn = posmod(roundi(atan2(place.y,place.x)*8.0/PI),16) if role in ["wing","limb","crest","tail","appendage"] else 0
		p.pose = detail.pose
		p.phase = 0 if compact else i%4
		p.travel = 0 if p.pose in ["still","blink","rotate"] else 1
		p.swing = 1 if p.pose in ["sway","stride","rotate","flap"] else 0
		art.parts.append(p)
		if role=="eye": gaze = i+2
		if role in ["appendage","head","effect"]: emitter = i+2
		if role in ["tail","wing"]: trail = i+2
	art.sockets.append_array([{"name":"emit","part":emitter,"x":0,"y":0},
		{"name":"gaze","part":gaze,"x":0,"y":0},{"name":"trail","part":trail,"x":0,"y":0}])
	return art

static func layout(sketch: Dictionary) -> Dictionary:
	# Input has passed DesignTools.check. Host-generated joints still pass
	# the same per-pose visibility, world size and attachment validation.
	var slots := _positions(sketch.details)
	if slots.size()!=sketch.details.size(): return {"code":"LAYOUT"}
	for compact in [false,true]:
		var art := _figure(sketch,slots,compact)
		var image := Raster.raster(art)
		if image.has("code"): continue
		var positions := []
		for i in slots.size():
			var v: Vector2i = SLOTS[slots[i]]
			positions.append([v.x,v.y])
		return {"drawing":art,"silhouette":image.metrics,"positions":positions,"compact":compact}
	return {"code":"LAYOUT","hint":"Use fewer moving accents or a wider silhouette. No drawing was saved."}

static func accent(shape: String, palette: String) -> Dictionary:
	# Secondary forms use a small independent image. No creature lookups.
	return {"size":16,"scale":100,"palette":palette,"motion":"still","period":24,"stride":16,
		"parts":[_part("body",shape,12,10,Vector2i.ZERO,2),
			_part("ornament",shape,5,4,Vector2i.ZERO,3)],"sockets":[]}
