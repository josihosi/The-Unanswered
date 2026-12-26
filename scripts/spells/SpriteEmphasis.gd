extends RefCounted
## Geometry for a small number of contour relationships. Preserve the
## author's palette, part choices and animation. The same family of joints
## can express unrelated tools, creatures or objects. No combat input here.

static func _index(sketch: Dictionary, roles: Array) -> int:
	for role in roles:
		for i in sketch.details.size():
			if sketch.details[i].role==role: return i+1
	return -1

static func _box(p: Dictionary,x: int,y: int,w: int,h: int) -> void:
	p.x = x
	p.y = y
	p.w = w
	p.h = h

static func _stroke(p: Dictionary) -> void:
	# A narrow pivot should allow motion at the end without disconnecting.
	p.swing = mini(p.swing,1)
	p.travel = mini(p.travel,1)
	p.mirror = "none"
	p.turn = 0

static func _implement(art: Dictionary,sketch: Dictionary,key: String,step: int) -> bool:
	var root: Dictionary = art.parts[0]
	var end := _index(sketch,["edge","jaw","head","appendage","crest","tail","ornament","effect"])
	var stem := _index(sketch,["shaft"])
	var grip := _index(sketch,["grip"])
	# A face or other broad core with a separate top piece is
	# not itself a handle. Let the end widen without erasing the body,
	# converting a head into fringe, or splitting an authored pair.
	if stem<0 and grip<0 and (sketch.details.any(func(d):return d.role=="head") or
			(end>0 and sketch.details[end-1].place.ends_with("_pair"))):
		if sketch.aspect in ["round","broad","wide"]:
			_box(root,0,2,18-step,14-step)
		for i in sketch.details.size():
			var d: Dictionary = sketch.details[i]
			var p: Dictionary = art.parts[i+1]
			if d.role=="shell" and d.place=="top":
				_box(p,0,-7,21-step,5)
				p.turn = 0
		return true
	# A hanging accent has a different axis from a grip and working end.
	# Retain the broad core instead of flattening it to a handle.
	if end>0 and stem<0 and grip<0 and sketch.details[end-1].place in ["top","bottom"]:
		var side := 1 if sketch.details[end-1].place=="bottom" else -1
		var fringe: Dictionary = art.parts[end]
		var upright: bool = sketch.aspect in ["tall","upright"]
		_box(root,0,-3*side,19-step if upright else 23-step,11-step if upright else 13-step)
		if upright: root.turn = 4 if side>0 else 12
		_stroke(fringe)
		if key=="fringed_end": fringe.shape = "fringe"
		fringe.z = -1
		fringe.turn = 4 if side>0 else 12
		_box(fringe,0,10*side,11-step,7 if upright else 16-step)
		for i in sketch.details.size():
			if i+1==end or sketch.details[i].place!=sketch.details[end-1].place: continue
			var mark: Dictionary = art.parts[i+1]
			_box(mark,0,10*side,9-step,3)
			mark.turn = fringe.turn
		if upright:
			for p in art.parts.slice(1):
				var offset := Vector2(p.x,p.y).rotated(-root.turn*PI/8.0)
				p.x = roundi(offset.x)
				p.y = roundi(offset.y)
				p.turn = posmod(p.turn-root.turn,16)
		return true
	if end<0 and key!="narrow_shaft":
		var tip: Dictionary = root.duplicate()
		tip.role = "appendage"
		tip.parent = 1
		tip.shape = "rectangle"
		tip.ink = 2
		tip.pose = "extend"
		art.parts.append(tip)
		end = art.parts.size()-1
	# A thin horizontal core cannot express an upright implement or
	# preserve the opening of a curved one. Let the ordinary fit place
	# the authored shaft instead of converting the body into a handle.
	if sketch.aspect in ["tall","upright"] or root.shape in ["star","ring","arc","crescent","fork"]:
		return false
	_stroke(root)
	_box(root,-2,0,20-step,3 if stem<0 else 4)
	if stem>0:
		var s: Dictionary = art.parts[stem]
		_stroke(s)
		_box(s,1,0,20-step,3)
		s.z = 1
	if grip>0:
		var g: Dictionary = art.parts[grip]
		_stroke(g)
		_box(g,-8+step,0,6,6)
		g.z = 2
	if end>0:
		var tip: Dictionary = art.parts[end]
		var wide := key!="narrow_shaft"
		var n := 2 if end<=sketch.details.size() and sketch.details[end-1].size in ["large","huge"] else 0
		_stroke(tip)
		if key=="fringed_end": tip.shape = "fringe"
		elif tip.shape=="wedge" and wide: tip.turn = 8
		elif tip.shape=="triangle": tip.turn = 12 if wide else 4
		var height := (13 if wide else 9)+n-step
		var reach := 9 if tip.pose=="extend" else (10 if wide else 11)
		_box(tip,reach-step,0,10-step,height)
		if tip.pose=="extend":
			tip.phase = 0
			tip.travel = 2 if step==0 else 1
		tip.z = 2
		for socket in art.sockets:
			if socket.name=="emit": socket.part = end+1
	return true

static func _animal(art: Dictionary,sketch: Dictionary,key: String,step: int) -> bool:
	var root: Dictionary = art.parts[0]
	var face := _index(sketch,["head"])
	var feature := _index(sketch,["jaw","appendage"])
	var high := key=="long_neck"
	if face<0 or (feature<0 and not high): return false
	_stroke(root)
	_box(root,-2,2,13-step,10-step)
	var head: Dictionary = art.parts[face]
	_stroke(head)
	_box(head,6,-9 if high else -5,8,8)
	head.z = 2
	if feature>0:
		var jaw: Dictionary = art.parts[feature]
		_stroke(jaw)
		# Attach to the face whenever causally possible. Earlier layers
		# remain relative to the root, at the same physical end.
		var joint := feature>face
		jaw.parent = face+1 if joint else 1
		_box(jaw,6 if joint else 12,1 if joint else head.y+1,6,4)
		if key=="beak" and jaw.shape in ["ellipse","rectangle","diamond"]: jaw.shape = "wedge"
		if jaw.shape=="triangle": jaw.turn = 4
		jaw.pose = "still" if step>0 else jaw.pose
		jaw.z = 1
	for i in sketch.details.size():
		var p: Dictionary = art.parts[i+1]
		match sketch.details[i].role:
			"eye":
				if i+1>face:
					p.parent = face+1
					p.mirror = "none"
					_box(p,1,-1,3,3)
			"wing":
				p.w = 10-step
				p.h = 5
				p.x = 5
				p.y = 0
				p.swing = 1
				p.travel = 1
			"limb":
				_box(p,4,6,7,4)
				p.turn = 4
				p.swing = 1
				p.travel = 1
	if high:
		# A connective segment for two separated masses, below both.
		var span: Dictionary = root.duplicate()
		span.parent = 1
		span.role = "appendage"
		span.shape = "capsule"
		_box(span,4,-5,5,10)
		span.turn = 1
		span.z = -1
		span.pose = "still"
		art.parts.append(span)
	return true

# The contour is a structural property of a single joint. Accent joints
# remain authored independently. Several silhouettes have intentional voids
# or bars. Reserve that negative space instead of filling it with a generic
# solid body under an ornament.
const SPANS := {"open_bars":Vector2i(21,19),"courses":Vector2i(24,17),"facets":Vector2i(18,23),
	"lobes":Vector2i(23,21),"segments":Vector2i(23,13),"splayed":Vector2i(24,23),
	"flared":Vector2i(22,20),"crossbar":Vector2i(24,20),"rimmed":Vector2i(22,16)}

static func _panel(art: Dictionary, sketch: Dictionary, key: String, step: int) -> bool:
	var base: Dictionary = art.parts[0]
	_stroke(base)
	# Facets can describe the finish on a solid. Preserve the requested
	# outer cut and aspect. The explicit facets primitive remains a panel.
	if key=="facets" and base.shape in ["diamond","rectangle","trapezoid","wedge","taper","triangle","drop"]:
		var dims := Vector2i(22,22)
		if sketch.aspect in ["wide","slender","broad"]: dims = Vector2i(26,17)
		if sketch.aspect in ["tall","upright"]: dims = Vector2i(17,26)
		_box(base,0,0,dims.x-2*step,dims.y-2*step)
		for i in sketch.details.size():
			var p: Dictionary = art.parts[i+1]
			if p.shape!="facets": continue
			if sketch.details[i].place=="center":
				_box(p,0,0,7,6)
				if base.shape=="diamond": p.shape = "diamond"
			elif sketch.details[i].place in ["front","back"]:
				_box(p,(7 if p.x>=0 else -7),0,6,9)
		return true
	if key=="flared" and sketch.aspect in ["wide","slender","broad"] and _index(sketch,["grip","shaft"])>0:
		var end := _index(sketch,["edge","effect","appendage"])
		if end>0 and sketch.details[end-1].shape=="flared":
			# Keep an end-mounted flare facing out along the chosen axis.
			_box(base,-1,0,16-step,8)
			base.turn = 8
			var flare: Dictionary = art.parts[end]
			_stroke(flare)
			flare.turn = 4
			_box(flare,-8,0,15-step,14-step)
			for i in sketch.details.size():
				if i+1==end: continue
				var p: Dictionary = art.parts[i+1]
				p.x *= -1
				p.y *= -1
				p.turn = (p.turn+8)%16
			return true
	var dims: Vector2i = SPANS[key]
	# Emphasis is a contour constraint, not a fixed-size stamp. Leave
	# space for the chosen outer features, especially negative space.
	if sketch.aspect in ["tall","upright"]:
		dims = Vector2i(14 if sketch.aspect=="upright" else 17,24)
	elif sketch.aspect in ["wide","broad","slender"]:
		dims.y = mini(dims.y,{"broad":18,"wide":15,"slender":10}[sketch.aspect])
		if key=="splayed": dims.y = maxi(19,dims.y)
		if key=="open_bars": dims.y = maxi(17,dims.y)
	elif sketch.aspect=="compact":
		dims = Vector2i(16,16)
	if key=="lobes":
		if sketch.details.any(func(d):return d.place=="bottom"): dims.y = mini(15,dims.y)
		if sketch.details.any(func(d):return d.place=="side_pair"): dims.x = mini(17,dims.x)
	# A finish can live on an inset or an edge. Never stamp its mask
	# over the outer body simply because the author emphasized it.
	if base.shape!=key and not sketch.details.any(func(d):return d.shape==key):
		if key!="flared" or base.shape not in ["wedge","taper","plume","fringe"]: return false
	var shift := 2 if key in ["open_bars","flared"] and _index(sketch,["crest","head"])>0 else 0
	if key=="lobes" and sketch.details.any(func(d):return d.place=="bottom"): shift = -3
	_box(base,0,shift,dims.x-2*step,dims.y-2*step)
	var head := _index(sketch,["head"])
	for id in sketch.details.size():
		var input: Dictionary = sketch.details[id]
		var p: Dictionary = art.parts[id+1]
		p.travel = mini(1,p.travel)
		p.swing = mini(1,p.swing)
		if input.role=="eye" and head>0 and id+1>head:
			p.parent = head+1
			_box(p,2 if p.mirror=="part" else 1,0,2,2)
			continue
		p.parent = 1
		if key=="lobes" and input.place=="bottom":
			_box(p,3 if input.role=="effect" and input.shape=="drop" else 0,12-step,
				mini(p.w,10),mini(p.h,7))
			p.z = -1
		elif key=="lobes" and input.place=="side_pair":
			_box(p,10,0,9-step,mini(p.h,7))
			p.z = -1
		elif key=="crossbar" and input.role=="head":
			_stroke(p)
			_box(p,0,-8,8,7)
			p.z = 2
		elif key=="crossbar" and input.role in ["crest","shell"] and head>0:
			_stroke(p)
			_box(p,0,-12,12,3)
			p.z = 3
		elif key=="crossbar" and input.role=="limb" and p.mirror!="none":
			_box(p,9,-4,8,3)
			p.turn = 0
			p.z = 1
		elif key=="segments" and input.role=="head":
			_stroke(p)
			_box(p,10,-2,9,10)
		elif key=="segments" and p.mirror!="none" and p.role=="limb":
			_box(p,5,6,7,3)
			p.turn = 4
		elif input.place in ["top","bottom"] and input.role not in ["shaft","grip"]:
			p.turn = 0
			var above: bool = input.place=="top"
			var y := 9 if key=="segments" else 10
			_box(p,0,-y if above else y-shift,mini(10,p.w),mini(6,p.h))
			p.z = 1
		elif input.place=="center" and input.role in ["ornament","shell","effect"]:
			_box(p,0,0,mini(p.w,6),mini(p.h,6))
		elif input.place in ["front","back","side_pair"]:
			var reach := mini(10,base.w/2-(2 if p.pose=="extend" else 0))
			p.x = -reach if input.place=="back" else reach
			p.w = mini(7,p.w)
			p.h = mini(7,p.h)
			p.z = 1
	return true

static func fit(art: Dictionary,sketch: Dictionary,key: String,step: int) -> bool:
	if key in SPANS: return _panel(art,sketch,key,step)
	var root: Dictionary = art.parts[0]
	match key:
		"narrow_shaft","broad_head","fringed_end": return _implement(art,sketch,key,step)
		"beak","long_neck": return _animal(art,sketch,key,step)
		"upright":
			if sketch.aspect in ["wide","slender","broad"]: return false
			_box(root,0,0,7,20-step)
		"ring","curved_strip","round_core":
			var span := 17-step
			_box(root,0,0,span,span)
			if key=="ring" and root.shape!="ring": return false
			if key=="curved_strip" and root.shape not in ["arc","crescent","wave","curl"]: return false
			if key=="round_core" and root.shape not in ["lobes","ellipse"]: return false
			if key=="curved_strip" and sketch.aspect in ["slender","wide"]:
				_box(root,0,0,23-step,10 if sketch.aspect=="slender" else 15)
			if key=="ring":
				var rim := _index(sketch,["edge"])
				if rim>0 and sketch.details[rim-1].place in ["front","back"]:
					_box(root,-1 if art.parts[rim].x>0 else 1,0,20-step,20-step)
				elif _index(sketch,["ornament"])>0:
					_box(root,0,0,15-step,15-step)
		"radiating":
			var edge := _index(sketch,["effect","tail","crest"])
			if edge<0: return false
			_stroke(root)
			_box(root,4,0,14-step,14-step)
			var flare: Dictionary = art.parts[edge]
			_stroke(flare)
			_box(flare,-11+step,0,13-step,14-step)
			flare.shape = "plume"
			flare.turn = 8
			flare.pose = "sway"
			flare.swing = 1
			flare.z = -1
			# A specular mark on a radiating core does not blink.
			for i in sketch.details.size():
				var mark: Dictionary = art.parts[i+1]
				if mark.role=="eye" and _index(sketch,["head"])==-1:
					mark.role = "ornament"
					mark.pose = "still"
					_box(mark,0,-1,6,6)
					mark.ink = 3
		"paired_wings","legs","long_tail":
			var slot := _index(sketch,[{"paired_wings":"wing","legs":"limb","long_tail":"tail"}[key]])
			if slot<0: return false
			_stroke(root)
			var p: Dictionary = art.parts[slot]
			p.swing = 1
			p.travel = 1
			match key:
				"paired_wings":
					_box(root,0,1,10,13)
					_box(p,9-step,-3,11,7)
					p.mirror = "part"
					p.turn = 15
					p.pose = "flap"
				"legs":
					_box(root,0,-2,14,10)
					_box(p,5,9-step,11,4)
					p.mirror = "part"
					p.turn = 4
					p.pose = "stride"
				"long_tail":
					_box(root,3,0,12,10)
					_box(p,-10+step,1,13,5)
					p.turn = 8
					p.pose = "sway"
		_: return false
	return true
