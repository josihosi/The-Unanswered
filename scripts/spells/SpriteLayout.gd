extends RefCounted
## A semantic sketch is an arrangement of independently chosen primitives.
## Pack each accent into a visible socket before the ordinary raster checks.
## Sprite space never supplies a reach, collision shape or gameplay anchor.
const Raster := preload("res://scripts/spells/SpriteCompiler.gd")
const SHAPES := ["ellipse","diamond","capsule","triangle","wedge","crescent","arc","rectangle","taper","line",
	"ring","fork","star","trapezoid","chevron","drop","fringe","plume"]+Raster.Tiles.PARTS+Raster.Tiles.OUTLINES
# Relative placements continue the preceding joint. They rotate with
# it, including its reflected copy. No name or absolute ID is needed.
const LINKED := ["previous_tip","previous_center"]
const PLACES := ["face","top","bottom","front","back","upper_pair","side_pair","lower_pair","feet_pair","horn_pair",
	"front_top","back_top","front_bottom","back_bottom","eye_pair","center"]
# PLACES is indexed one-to-one with SLOTS. A link references another
# part, not an independent location that can be packed on the body.
const INSET := {"inside_top":Vector2i.UP,"inside_bottom":Vector2i.DOWN,"inside_front":Vector2i.RIGHT,"inside_back":Vector2i.LEFT}
const ATTACHMENTS := PLACES+LINKED+["inside_top","inside_bottom","inside_front","inside_back"]
const SLOTS := [Vector2i(3,-1),Vector2i(0,-7),Vector2i(0,7),Vector2i(7,0),Vector2i(-7,0),
	Vector2i(6,-3),Vector2i(7,0),Vector2i(6,3),Vector2i(4,6),Vector2i(4,-6),
	Vector2i(5,-5),Vector2i(-5,-5),Vector2i(5,5),Vector2i(-5,5),Vector2i(3,0),Vector2i.ZERO]
const PAIRS := [9,5,6,7,8,14]
const SPANS := {"round":Vector2i(15,15),"wide":Vector2i(18,9),"tall":Vector2i(9,18),
	"slender":Vector2i(23,5),"upright":Vector2i(5,23),"compact":Vector2i(10,10),"broad":Vector2i(21,14)}
const DIRECTIONS := ["auto","out","in","right","left","up","down","rising","falling"]
const TURNS := {"right":0,"left":8,"up":12,"down":4,"rising":14,"falling":2}
const ROLE := {"grip":"limb","jaw":"appendage","edge":"appendage","shaft":"appendage"}
const PROPORTIONS := {"thin_strip":Vector2i(17,3),"wide_panel":Vector2i(16,8),"square":Vector2i(10,10)}
const WEIGHT := {"small":0.64,"normal":1.0,"large":1.38,"huge":1.80}
const PARTS := {"eye":Vector2i(4,4),"head":Vector2i(10,9),"limb":Vector2i(9,4),"tail":Vector2i(11,5),
	"wing":Vector2i(12,6),"crest":Vector2i(8,5),"shell":Vector2i(13,8),"appendage":Vector2i(10,5),
	"ornament":Vector2i(6,5),"effect":Vector2i(7,5),"edge":Vector2i(14,6),"shaft":Vector2i(16,3),
	"grip":Vector2i(9,4),"jaw":Vector2i(10,7)}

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
			if details[i].place in LINKED or details[i].place in INSET:
				out[i] = PLACES.find("center")
				continue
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

static func _dimensions(d: Dictionary, fit: int) -> Vector2i:
	var scale: float = WEIGHT.get(d.size,1.0)*[1.0,0.82,0.66,0.54][fit]
	var span := Vector2(PARTS[d.role])
	if d.role in ["effect","ornament"] and d.shape in ["taper","line","wedge","chevron"]: span = Vector2(10,4)
	if d.role in ["effect","ornament"] and d.shape in ["triangle","diamond","star"]: span = Vector2(8,8)
	if d.role=="limb" and d.shape=="line": span = Vector2(12,4)
	if d.role=="shell" and d.shape in ["ellipse","rectangle"]: span = Vector2(12,10)
	if d.role!="eye" and d.shape=="arc": span = Vector2(maxf(10,span.x),maxf(9,span.y))
	if d.role in ["jaw","appendage"] and d.shape in ["fork","crescent"]: span = Vector2(13,13)
	if d.shape in ["arc","fork","ring","crescent","star"]: span.y = maxf(span.y,span.x*0.84)
	if d.shape in ["frame","curl","cross"]: span.y = maxf(span.y,span.x*0.86)
	if d.shape=="wave": span = Vector2(15,8)
	if d.size in PROPORTIONS: span = Vector2(PROPORTIONS[d.size])
	var width := roundi(span.x*scale)
	var height := roundi(span.y*scale)
	var minimum := 5 if d.shape in ["ring","arc","star","fork","chevron"] or d.shape in Raster.Tiles.PARTS or d.shape in Raster.Tiles.OUTLINES else 3
	return Vector2i(clampi(width,minimum,19),clampi(height,minimum,16))

static func _turn(d: Dictionary, v: Vector2) -> int:
	var key: String = d.direction
	var bearing := roundi(v.angle()*8.0/PI)
	if key=="auto":
		if d.role in ["eye","head","shell"]: return 0
		if d.shape in ["triangle","trapezoid"] and d.role in ["crest","ornament","effect"]: return 0
		key = "out"
	var turn: int = TURNS.get(key,bearing+(8 if key=="in" else 0))
	if d.shape=="triangle": turn += 4
	if d.shape=="drop": turn += 8
	return posmod(turn,16)

static func _anchor(d: Dictionary, v: Vector2, span: Vector2i, child: Vector2i, angle: int, fit: int) -> Vector2i:
	if v==Vector2.ZERO: return Vector2i.ZERO
	if d.place=="eye_pair": return Vector2i(clampi(span.x/5,2,4),-1)
	if d.place=="face": return Vector2i(clampi(span.x/4,1,5),-1)
	var normal := v.normalized()
	var root := normal*Vector2(span)*0.48
	var extent := Vector2(child)*0.5
	var axis := Vector2.from_angle(angle*TAU/16.0).abs()
	var box := Vector2(extent.dot(axis),extent.dot(Vector2(axis.y,axis.x)))
	var overhang := 0.55 if d.role in ["shell","head","eye"] else 0.80
	var center := root+normal*box*overhang
	var safe := (Vector2.ONE*(13.0+fit*0.4)-box).max(Vector2.ONE*2)
	return Vector2i(center.clamp(-safe,safe).round())

static func _span(sketch: Dictionary) -> Vector2i:
	# A substantial extension needs room on its own axis. Reserve that
	# space by slimming the core. Names, palette and randomness play no role.
	var base: Vector2i = SPANS[sketch.aspect]
	var open_x := 0
	var open_y := 0
	for d in sketch.details:
		if d.role=="eye" or d.size=="small": continue
		var extension := 2 if d.size=="normal" else 4
		if d.role in ["limb","wing","tail","shaft","grip","edge","jaw","appendage"]: extension += 1
		if d.place in ["front","back","front_bottom","front_top","back_bottom","back_top"]: open_x += extension
		elif d.place in ["side_pair","upper_pair","lower_pair"]: open_x += 2*extension
		elif d.place in ["top","bottom","horn_pair","feet_pair"]: open_y += extension
	if sketch.silhouette in ["line","taper","wedge"] and sketch.aspect=="wide": base.y -= 2
	if sketch.silhouette in ["ring","crescent","arc"]: base.y = maxi(base.y,13)
	if sketch.silhouette=="capsule" and base.x==base.y: base += Vector2i(2,-1)
	if sketch.aspect in ["upright","tall"] and sketch.details.any(func(d):return d.place=="center" and d.role in ["effect","ornament","shell"]):
		# Reserve a face for a central mark, even if one edge also has a handle.
		base.x = maxi(base.x,12)
		if sketch.silhouette=="rectangle": base.y = mini(base.y,18)
	if sketch.silhouette in ["curl","frame","cross"]:
		base = base.max(Vector2i(9,9))
	if sketch.silhouette=="wave": base = base.max(Vector2i(14,8))
	if sketch.silhouette in ["splayed","open_bars","crossbar"]:
		# Keep narrow gaps between prongs or rails at pixel scale.
		base.x = maxi(19,base.x)
		base.y = maxi(14,base.y)
		open_x = mini(2,open_x)
	base.x -= mini(maxi(base.x-9,0),open_x)
	base.y -= mini(maxi(base.y-9,0),open_y)
	return base

static func _figure(sketch: Dictionary, slots: Array, fit: int) -> Dictionary:
	var span := _span(sketch)
	if fit==3: span = Vector2i(mini(14,span.x),mini(14,span.y))
	var base := _part("body",sketch.silhouette,span.x,span.y,Vector2i.ZERO,1)
	base.pose = "perform"
	base.travel = 1
	if sketch.motion=="bank" and fit==0: base.swing = 1
	var art := {"size":32,"scale":150,"palette":sketch.palette,"motion":sketch.motion,"period":24,
		"stride":16,"parts":[base],"sockets":[{"name":"grip","part":1,"x":0,"y":0}]}
	var emitter := 1
	var action_part := 0
	var gaze := 1
	var trail := 1
	var head := 0
	for i in sketch.details.size():
		var detail: Dictionary = sketch.details[i]
		var role: String = detail.role
		var v := Vector2(SLOTS[slots[i]])
		var size := _dimensions(detail,fit)
		var turn := _turn(detail,v)
		var place := _anchor(detail,v,span,size,turn,fit)
		if fit==3:
			size = Vector2i(5,5)
			place = Vector2i((v*1.3).round())
		var p := _part(ROLE.get(role,role),detail.shape,size.x,size.y,place,{"dark":0,"accent":2,"glow":3}[detail.ink])
		if detail.place.ends_with("_pair"): p.mirror = "part"
		p.turn = turn
		if role=="head" and p.mirror=="none": head = i+2
		if role=="eye" and head and detail.place in ["face","eye_pair"] and fit<2:
			p.parent = head
			p.x = 2 if p.mirror!="none" else 1
			p.y = -1
		if fit<2 and role in ["wing","tail","limb","shaft"]: p.z = -1
		if role=="head": p.z = 2
		if role=="eye": p.z = 3
		p.pose = detail.pose
		p.phase = 0 if fit>=2 or p.pose=="extend" else (i%2)*2
		p.travel = 0 if p.pose in ["still","blink","rotate"] else (2 if fit==0 else 1)
		p.swing = (2 if fit==0 else 1) if p.pose in ["sway","stride","rotate","flap"] else 0
		art.parts.append(p)
		if role=="grip": art.sockets[0].part = i+2
		if role=="eye": gaze = i+2
		if role in ["appendage","head","effect"]: emitter = i+2
		if role in ["tail","wing"]: trail = i+2
		if p.pose in ["extend","unfold"] and role not in ["grip","eye"]: action_part = i+2
		elif detail.place=="previous_tip" and action_part==i+1: action_part = i+2
	if action_part: emitter = action_part
	art.sockets.append_array([{"name":"emit","part":emitter,"x":0,"y":0},
		{"name":"gaze","part":gaze,"x":0,"y":0},{"name":"trail","part":trail,"x":0,"y":0}])
	return art

# Reserve space for a face and separate the moving limbs from the torso.
# The ordinary layout remains available if a requested combination clips
# or occludes another joint in any of the action or recoil frames.
static func _articulate(art: Dictionary, sketch: Dictionary, key: String, step: int) -> void:
	if key not in ["free","paired_wings","legs","long_tail","curved_strip","round_core","fringed_end","lobes","upright"]: return
	var face := -1
	var wings := false
	var feet := false
	var high := false
	var forelimbs := false
	for i in sketch.details.size():
		var part: Dictionary = sketch.details[i]
		if part.role=="head" and not part.place.ends_with("_pair"): face = i
		if part.role=="wing" and part.place.ends_with("_pair"): wings = true
		if part.role=="limb" and part.place in ["feet_pair","lower_pair"]: feet = true
		if part.role in ["limb","appendage"] and part.place in ["side_pair","upper_pair"]: forelimbs = true
		if part.place=="horn_pair" or (part.place=="top" and part.role=="crest"): high = true
	if face<0: return
	var root: Dictionary = art.parts[0]
	var head: Dictionary = art.parts[face+1]
	var landmark: Dictionary = sketch.details[face]
	var top: bool = landmark.place in ["top","face"]
	var side := -1 if landmark.place.begins_with("back") else 1
	var size := clampi(roundi(11*WEIGHT.get(landmark.size,1.0)),9,14)-step
	var wide: bool = sketch.aspect in ["wide","slender","broad"]
	var narrow: bool = sketch.aspect in ["tall","upright"]
	if top:
		# Divide the vertical budget between the crown, face, torso and
		# stance. A short, wide torso is distinct from a vertical one.
		root.y = 3 if not feet or high else 1
		root.w = (14 if wide else (8 if narrow else 12)) if wings else (18 if wide else 15)
		if forelimbs: root.w = mini(root.w,13)
		root.h = (10 if wide else 14) if feet else (14 if wide else 16)
		head.x = 0
		head.y = (-4 if high else -7)-root.y
	elif landmark.place in ["front","front_top","back","back_top"]:
		root.x = -3*side
		if feet: root.y = -1
		head.x = side*(7-step)-root.x
		head.y = -3 if feet or high or landmark.place.ends_with("_top") else -1
		# Leave room for a profile without turning a directional face
		# into a forward-facing mask.
		size = mini(size,11)
	else: return
	head.w = size
	head.h = size-1 if not high else mini(9,size-1)
	head.travel = mini(1,head.travel)
	# An arc only occupies its upper half. Seat its open base on the
	# torso rather than leaving half a head's worth of blank rows.
	if top and head.shape=="arc" and head.turn==0: head.y = -root.h/2+1
	# A turn applied to the whole head would rotate its children as
	# well. Use an upright facial plane for round symmetric shapes.
	if head.shape in ["ellipse","capsule","rectangle","trapezoid","diamond"]: head.turn = 0
	for i in sketch.details.size():
		var d: Dictionary = sketch.details[i]
		var p: Dictionary = art.parts[i+1]
		var attached: bool = i>face and head.turn==0
		if attached and (d.place=="horn_pair" or (d.role=="crest" and d.place=="top")):
			p.parent = face+2
			p.x = maxi(3,size/2-1) if p.mirror!="none" else 0
			p.y = -head.h/2
			p.w = (8 if d.size=="large" else 7)-step
			p.h = 7 if d.shape in ["crescent","arc"] else 4
			if p.mirror=="none":
				p.h = 10
			p.z = 1
			p.travel = mini(1,p.travel)
			p.swing = mini(1,p.swing)
			continue
		match d.role:
			"eye":
				if i<face or d.place not in ["eye_pair","face"]: continue
				p.parent = face+2
				p.w = 3
				p.h = 4 if size>=10 else 3
				p.x = clampi(size/4,2,3) if p.mirror!="none" else side
				p.y = 0
				p.z = 4
			"jaw":
				if not attached or d.place!="face": continue
				p.parent = face+2
				p.x = 0 if top else side*4
				p.y = 3
				p.w = 7
				p.h = 5
				p.z = 3
			"wing":
				if p.mirror=="none": continue
				# A diagonal shoulder, a horizontal pair and a low wing
				# have different spans, even with the same primitive.
				p.turn = 14 if d.place=="upper_pair" else (2 if d.place=="lower_pair" else 0)
				p.x = 9-step
				p.y = -3 if top else -5
				p.w = (11 if d.size in ["large","huge"] else 9)-step
				p.h = (8 if d.shape in ["flared","plume","splayed"] else 7)-step
				p.z = -2
				p.travel = 2-step if p.pose=="flap" else 0
				p.swing = 1 if p.pose!="still" else 0
			"limb","appendage":
				if d.place in ["lower_pair","feet_pair"]:
					p.x = clampi(root.w/3,3,6)
					p.y = 9-root.y-step
					p.turn = 3 if d.direction in ["auto","out"] else p.turn
					p.w = (9 if high else 10)-step
					p.h = 5 if p.shape in ["segments","splayed","line"] else 4
					p.swing = mini(1,p.swing)
					p.travel = mini(2-step,p.travel)
					p.z = -1
				elif d.place in ["upper_pair","side_pair"]:
					p.x = 9-step
					p.y = -3 if d.place=="upper_pair" else 0
					p.w = (10 if d.size in ["large","huge"] else 8)-step
					p.h = 6
					p.swing = mini(1,p.swing)
					p.travel = mini(1,p.travel)
			"shell":
				if d.place in ["center","back"] and (feet or wings or high):
					p.x = -4*side if d.place=="back" else 0
					p.y = 0
					p.w = mini(14,root.w-3)-step
					p.h = mini(11,root.h-2)-step
					p.z = 1
			"tail":
				if d.place=="bottom":
					p.y = 10-root.y
					p.w = mini(8,p.w)
					p.travel = mini(1,p.travel)
				if d.place=="back":
					p.x = -10*side-root.x
					p.y = -1
					p.w = 9-step
					p.h = 7
					p.swing = mini(1,p.swing)
					p.travel = mini(1,p.travel)

# The middle of an arc or a crescent contains no surface. Use the
# shoulder of the cut to seat structural accents. Preserve empty space
# between the tips and do not turn particles into a solid fill.
static func _seat(art: Dictionary) -> void:
	var root: Dictionary = art.parts[0]
	if root.turn or root.shape not in ["crescent","arc"]: return
	for p in art.parts.slice(1):
		if p.parent!=1 or p.role=="eye": continue
		if root.shape=="arc":
			if p.y>0 and p.shape=="line": p.y = 1
		elif p.x>0:
			if p.role=="wing" and p.mirror!="none":
				p.x = mini(p.x,7)
				p.y = -roundi(root.h*0.35)
			elif p.role=="appendage" and absi(p.y)<3:
				p.y = -roundi(root.h*0.32)
				p.x = mini(p.x,roundi(root.w*0.31))

static func _inlay(art: Dictionary, sketch: Dictionary) -> void:
	# Preserve an outer border around the identifying mark. A large
	# emblem that spills over the edge makes a flat object look round.
	var root: Dictionary = art.parts[0]
	if root.shape not in ["trapezoid","rectangle","rimmed","diamond","ellipse","star"]: return
	if not sketch.details.any(func(d):return d.role=="ornament" and d.place=="center"): return
	if not sketch.details.all(func(d):return d.role in ["ornament","effect","edge","crest"]): return
	if sketch.aspect in ["wide","broad"]:
		root.w = 22
		root.h = 15
	elif sketch.aspect in ["tall","upright"]:
		root.w = 15
		root.h = 22
	else: return
	var pad := 5 if root.shape not in ["diamond","star"] else 7
	for i in sketch.details.size():
		var part: Dictionary = art.parts[i+1]
		var d: Dictionary = sketch.details[i]
		if d.role=="ornament" and d.place=="center":
			var cap := mini(root.w,root.h)-pad
			part.w = mini(cap,part.w)
			part.h = mini(cap,part.h)
			part.z = 2
		elif d.role=="edge" and d.place in ["top","bottom"] and part.shape=="line":
			part.turn = 0
			part.y = (root.h/2-1)*(-1 if d.place=="top" else 1)
			part.w = root.w-2
			part.h = 3

static func _spread(art: Dictionary,slots: Array) -> void:
	# Multiple requested layers may want the same face socket. Last resort
	# is a small ring with separated anchors, never deleting a joint or
	# bypassing the per-pose raster checks. Reserve bilateral joints first.
	var anchors := [Vector2i(9,0),Vector2i(7,-6),Vector2i(7,6),Vector2i(3,-9),Vector2i(3,9)]
	var reserved := []
	for mirrored in [true,false]:
		for i in slots.size():
			var p: Dictionary = art.parts[i+1]
			if (p.mirror!="none")!=mirrored: continue
			var desired: Vector2i = SLOTS[slots[i]]
			var minimum := 1000
			var best := Vector2i.ZERO
			for point in anchors:
				for hand in ([1] if mirrored else [1,-1]):
					var place := Vector2i(hand*point.x,point.y)
					if place in reserved: continue
					var dist := place.distance_squared_to(desired)
					if dist>=minimum: continue
					minimum = dist
					best = place
			p.x = best.x
			p.y = best.y
			reserved.append(best)
			if mirrored: reserved.append(Vector2i(-best.x,best.y))

# Arches and prongs point up in the source mask. The wide end of a
# flare points down. Respect the selected bearing for that end.
static func _bearing(d: Dictionary, axis: Vector2) -> int:
	var turn := _turn(d,axis)
	if d.direction=="auto": return turn
	if d.shape=="flared": return posmod(turn+12,16)
	if d.shape in ["arc","splayed"]: return posmod(turn+4,16)
	return turn

# A plate mounted within the body differs from a limb on the outside.
# Give the author the last word on proportions before binding dependents.
static func _place_details(art: Dictionary, sketch: Dictionary, fit: int) -> void:
	var root: Dictionary = art.parts[0]
	for i in sketch.details.size():
		var d: Dictionary = sketch.details[i]
		var p: Dictionary = art.parts[i+1]
		if d.pose=="unfold": p.pose = "unfold"
		if fit>=3: continue
		if d.size in PROPORTIONS:
			var size := _dimensions(d,fit)
			p.w = size.x
			p.h = size.y
			p.turn = _bearing(d,Vector2(p.x,p.y))
			if p.parent==1 and d.place in PLACES and d.place not in ["center","eye_pair","face"]:
				var normal := Vector2(SLOTS[PLACES.find(d.place)])
				var pos := _anchor(d,normal,Vector2i(root.w,root.h),size,p.turn,fit)
				p.x = pos.x
				p.y = pos.y
		if d.place in INSET:
			var normal: Vector2i = INSET[d.place]
			p.parent = 1
			p.z = i+2
			p.x = normal.x*maxi(1,root.w/4)
			p.y = normal.y*maxi(1,root.h/4)
			p.turn = 0 if d.direction=="auto" else _bearing(d,Vector2(normal))

# Center the new mark on its carrier or just inside its positive local
# x edge. On the smaller fits pull in the carrier first so a moving tip
# stays on canvas. The ordinary joint depth, clipping and visibility tests
# remain authoritative for every frame.
static func _join(art: Dictionary, sketch: Dictionary, fit: int) -> void:
	for i in sketch.details.size():
		var d: Dictionary = sketch.details[i]
		if d.place not in LINKED: continue
		var carrier: Dictionary = art.parts[i]
		var tip: Dictionary = art.parts[i+1]
		tip.parent = i+1
		tip.mirror = "none"
		if carrier.mirror=="part": carrier.mirror = "tree"
		tip.z = mini(8,carrier.z+1)
		tip.socket = 5 if d.place=="previous_tip" else 4
		tip.x = -mini(2,carrier.w/4) if tip.socket==5 else 0
		tip.y = 0
		tip.turn = _bearing(d,Vector2.RIGHT)
		if tip.socket==4:
			tip.w = mini(tip.w,maxi(3,carrier.w-2))
			tip.h = mini(tip.h,maxi(3,carrier.h-2))
		elif fit>0 and carrier.parent==1:
			carrier.x = roundi(carrier.x*(1.0-0.14*fit))
			carrier.y = roundi(carrier.y*(1.0-0.14*fit))

# Keep a second marking on the face the author selected. Generic socket
# packing is still the fallback for ambiguous or completely hidden layers.
static func _landmarks(art: Dictionary, sketch: Dictionary, key: String, fit: int) -> void:
	var root: Dictionary = art.parts[0]
	var center := 0
	var top := 0
	var side_wings := false
	var large_tail := false
	var crown := false
	for d in sketch.details:
		if d.place=="center": center+=1
		if d.place=="top": top+=1
		if d.role=="wing" and d.place in ["side_pair","upper_pair","lower_pair"]: side_wings = true
		if d.role=="tail" and d.place=="back" and d.size=="huge": large_tail = true
		if d.role in ["head","crest","eye"]: crown = true
	if key=="flared" and sketch.silhouette in ["wedge","taper","plume","fringe"]:
		if sketch.aspect in ["tall","upright"]:
			root.w = 14-fit
			root.h = 21-fit
		else:
			root.w = 21-fit
			root.h = 14-fit
	if side_wings and root.x!=0:
		# A frontal wing pair needs equal room on both sides. Move the
		# torso back under the hinges and retain a side-facing head.
		for p in art.parts.slice(1):
			if p.parent==1 and p.mirror=="none": p.x = clampi(p.x+root.x,-12,12)
		root.x = 0
		root.h = mini(root.h,10)
	elif large_tail and crown:
		for p in art.parts.slice(1):
			if p.parent==1 and p.role=="head": p.x = clampi(p.x+root.x,-11,9)
		root.x = 0
		root.w = mini(root.w,13)
	if root.shape=="ring":
		var face: bool = sketch.details.any(func(d):return d.role=="eye")
		if face and sketch.aspect in ["wide","broad"]:
			root.w = 24-fit
			root.h = 14-fit
		elif center>=2:
			root.w = 21-fit
			root.h = 21-fit
		elif sketch.aspect in ["tall","upright"]:
			root.w = 15-fit
			root.h = 22-fit
	for i in sketch.details.size():
		var d: Dictionary = sketch.details[i]
		var p: Dictionary = art.parts[i+1]
		if d.place in LINKED or d.place in INSET or p.parent!=1: continue
		if d.size in PROPORTIONS: continue
		if d.place=="center" and d.role=="shaft" and root.shape in ["taper","wedge","plume"]:
			p.z = 2
		if side_wings and d.role=="wing" and d.place=="upper_pair" and d.direction=="up":
			p.turn = _turn(d,Vector2.UP)
			p.x = 8-fit
			p.y = -5
			p.w = 10-fit
			p.h = 10-fit
			p.travel = 1
			p.swing = 1
		if large_tail and crown and d.role=="tail" and d.place=="back":
			p.x = -9+fit
			p.y = -1
			p.w = 20-2*fit if d.shape in ["splayed","flared"] else 11-fit
			p.h = 9 if d.shape in ["splayed","flared"] else 17-2*fit
			p.z = -1
		if d.place=="center" and center>1:
			p.x = 0
			p.y = 0
			p.z = 1+i
			if d.role in ["ornament","eye"]:
				p.w = mini(p.w,8)
				p.h = mini(p.h,8)
				p.z = 7
			elif d.role=="shaft":
				p.w = mini(p.w,18)
				p.h = mini(p.h,4)
				p.z = 5
			elif d.role in ["edge","shell"]: p.z = 1
		if d.place=="top" and top>1 and d.role=="effect":
			p.y = -12-root.y+fit
			p.x = 0
			p.h = 5
			p.w = mini(p.w,8)
			p.travel = mini(p.travel,1)
		# Preserve round pads on a horizontal chassis and leave a gap
		# between the chassis and the ground at the center.
		if d.place in ["lower_pair","feet_pair"] and d.role=="limb" and p.shape=="ellipse" and sketch.aspect in ["broad","wide"]:
			p.x = 6
			p.y = 8-root.y-fit
			p.turn = 0
			p.w = 7-fit
			p.h = p.w
			p.z = -1
		if root.shape=="splayed" and d.place in ["upper_pair","side_pair"] and d.role=="limb":
			# Keep the open ends of the prongs clear. A broad joint belongs
			# below the forks or it will close all the intervening gaps.
			p.y = 2 if d.place=="side_pair" else -1
			p.x = 8-fit
			p.w = mini(p.w,9)
			p.h = mini(p.h,6)
			p.z = -1
		if d.direction!="auto" and p.shape in ["arc","splayed","flared"]:
			p.turn = _bearing(d,Vector2(p.x,p.y))
		if root.shape=="ring" and d.place=="center" and d.role=="eye":
			p.w = maxi(p.w,root.h-4)
			p.h = 4 if p.shape=="taper" else 6
			p.z = 4
		if root.shape=="ring" and d.place=="top" and d.role in ["edge","ornament"]:
			p.y = -root.h/2
			p.w = mini(p.w,root.w)
			p.h = mini(p.h,7)
		if d.place=="top" and d.direction in ["up","rising","falling"] and d.role=="effect" and d.shape not in ["splayed","flared"]:
			p.turn = _bearing(d,Vector2.UP)

# A structural inlay belongs inside its authored contour. Keep room
# for a rim and put smaller, identifying marks above the larger pattern.
static func _finish(art: Dictionary, sketch: Dictionary, key: String) -> void:
	var root: Dictionary = art.parts[0]
	if key==root.shape or key not in ["courses","open_bars","rimmed"]: return
	for i in sketch.details.size():
		var d: Dictionary = sketch.details[i]
		if d.shape!=key or d.role not in ["edge","shell"] or d.direction not in ["auto","up","right","left","down"]: continue
		if d.place not in INSET and d.place not in ["center","face"]: continue
		var p: Dictionary = art.parts[i+1]
		if p.parent!=1 or mini(root.w,root.h)<12: continue
		var offset: Vector2i = INSET.get(d.place,Vector2i.ZERO)
		p.x = offset.x
		p.y = offset.y
		if d.direction=="auto": p.turn = 0
		var swap: bool = d.direction in ["up","down"]
		var w: int = root.w-4
		var h: int = root.h-4
		if d.size not in PROPORTIONS:
			p.w = h if swap else w
			p.h = w if swap else h
		p.z = 1
		for mark in art.parts:
			if mark.role in ["ornament","eye"] and mark.z>=1: mark.z = maxi(2,mark.z)
		return

# Layout hints can move a joint. Restore the requested body axis and
# recompute explicit bearings at the final sockets before every pose test.
# Linked pieces are already expressed in their carrier's local coordinates.
static func _respect_axes(art: Dictionary, sketch: Dictionary) -> void:
	var root: Dictionary = art.parts[0]
	var across: bool = sketch.aspect in ["wide","slender","broad"]
	var upright: bool = sketch.aspect in ["tall","upright"]
	if across or upright:
		var sideways: bool = root.turn in [4,12]
		if across!=sideways:
			if root.w<=root.h: root.h = maxi(3,root.w-2)
		elif root.h<=root.w: root.w = maxi(3,root.h-2)
	for i in sketch.details.size():
		var d: Dictionary = sketch.details[i]
		var p: Dictionary = art.parts[i+1]
		if d.direction=="auto" or d.place in LINKED or p.parent!=1 or p.shape!=d.shape: continue
		var turn := _bearing(d,Vector2(p.x,p.y))
		p.turn = turn if d.direction in ["in","out"] else posmod(turn-root.turn,16)

# If just one limb clips during its gait, try adjusting that joint before
# shrinking every authored detail. Recheck every frame under the same limits.
static func _fit_pose(art: Dictionary, image: Dictionary) -> Dictionary:
	for step in 2:
		if image.get("code")!="CLIPPED" or image.part<2: break
		var p: Dictionary = art.parts[image.part-1]
		if p.parent!=1: break
		var nudge := Vector2i(roundi(p.x*0.75),roundi(p.y*0.75))
		p.x = nudge.x
		p.y = nudge.y
		if step:
			p.w = maxi(4,p.w-2)
			p.h = maxi(3,p.h-1)
			p.travel = mini(1,p.travel)
			p.swing = mini(1,p.swing)
		image = Raster.raster(art)
	return image

static func layout(sketch: Dictionary, emphasis := "free") -> Dictionary:
	# Input has passed DesignTools.check. Host-generated joints still pass
	# the same per-pose visibility, world size and attachment validation.
	# An eye can be supplied before the head in the semantic sketch. Move
	# the head first in the physical hierarchy so the eye can follow it.
	var eye: int = sketch.details.find_custom(func(d):return d.role=="eye" and d.place in ["face","eye_pair"])
	var head: int = sketch.details.find_custom(func(d):return d.role=="head" and not d.place.ends_with("_pair"))
	if eye>=0 and head>eye and sketch.details[head].place not in LINKED:
		sketch = sketch.duplicate(true)
		var end := head+1
		while end<sketch.details.size() and sketch.details[end].place in LINKED: end+=1
		# Carry attached details along when a head must precede the eyes.
		for j in range(head,end): sketch.details.insert(eye+j-head,sketch.details.pop_at(j))
	var slots := _positions(sketch.details)
	if slots.size()!=sketch.details.size(): return {"code":"LAYOUT"}
	var tries := 5 if emphasis=="free" else 8
	for trial in tries:
		var preferred := emphasis!="free" and trial<3
		var fit := trial if preferred or emphasis=="free" else trial-3
		var art := _figure(sketch,slots,mini(fit,3))
		if fit==4: _spread(art,slots)
		if preferred and not preload("res://scripts/spells/SpriteEmphasis.gd").fit(art,sketch,emphasis,fit): continue
		if not preferred and fit<2: _inlay(art,sketch)
		if fit<2: _articulate(art,sketch,emphasis if preferred else "free",fit)
		_place_details(art,sketch,fit)
		_join(art,sketch,fit)
		if fit<2: _seat(art)
		var ordinary := art.duplicate(true) if fit<2 else {}
		if fit<2: _landmarks(art,sketch,emphasis if preferred else "free",fit)
		if preferred and fit==0: _finish(art,sketch,emphasis)
		_respect_axes(art,sketch)
		var image := Raster.raster(art)
		if fit==0: image = _fit_pose(art,image)
		if image.has("code") and fit<2 and ordinary!=art:
			art = ordinary
			_respect_axes(art,sketch)
			image = Raster.raster(art)
		if image.get("code")=="JOINT_DEPTH":
			return {"code":"LAYOUT","hint":"Use at most four linked details in a row. Start the next piece on the body."}
		if image.has("code"): continue
		var positions := []
		for i in slots.size():
			var p: Dictionary = art.parts[i+1]
			positions.append([p.x,p.y])
		if emphasis!="free": image.metrics.profile = emphasis if preferred else "standard_fit"
		return {"drawing":art,"silhouette":image.metrics,"positions":positions,"compact":fit>=2,"fit":fit}
	return {"code":"LAYOUT","hint":"Use fewer moving accents or a wider silhouette. No drawing was saved."}

static func accent(shape: String, palette: String) -> Dictionary:
	# Secondary forms use a small independent image. No creature lookups.
	return {"size":16,"scale":100,"palette":palette,"motion":"still","period":24,"stride":16,
		"parts":[_part("body",shape,12,10,Vector2i.ZERO,2),
			_part("ornament",shape,5,4,Vector2i.ZERO,3)],"sockets":[]}
