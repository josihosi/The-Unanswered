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
	var end := _index(sketch,["edge","jaw","head","appendage","crest"])
	var stem := _index(sketch,["shaft"])
	var grip := _index(sketch,["grip"])
	if end<0 and key!="narrow_shaft": return false
	_stroke(root)
	_box(root,-2,0,20-step,3 if stem<0 else 4)
	if root.shape in ["ellipse","diamond","star","ring","triangle","arc","crescent","fork"]: root.shape = "capsule"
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
		var n := 2 if sketch.details[end-1].size in ["large","huge"] else 0
		_stroke(tip)
		if key=="fringed_end": tip.shape = "fringe"
		elif tip.shape=="wedge" and wide: tip.turn = 8
		elif tip.shape=="triangle": tip.turn = 12 if wide else 4
		var height := (11 if wide else 9)+n-step
		_box(tip,(10 if wide else 11)-step,0,10-step,height)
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

static func fit(art: Dictionary,sketch: Dictionary,key: String,step: int) -> bool:
	var root: Dictionary = art.parts[0]
	match key:
		"narrow_shaft","broad_head","fringed_end": return _implement(art,sketch,key,step)
		"beak","long_neck": return _animal(art,sketch,key,step)
		"upright": _box(root,0,0,7,20-step)
		"ring","curved_strip","round_core":
			var span := 17-step
			_box(root,0,0,span,span)
			if key=="ring": root.shape = "ring"
			if key=="curved_strip" and root.shape not in ["arc","crescent"]: root.shape = "crescent"
			if key=="round_core": root.shape = "ellipse"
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
