extends RefCounted
## All shapes enter the same compiler. Changing anatomy or paint never
## changes gameplay identity or price.
const A := preload("res://tests/ArenaCase.gd")
const D := preload("res://tests/Drawings.gd")
const F := preload("res://tests/Fixtures.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Layout := preload("res://scripts/spells/SpriteLayout.gd")
const V := preload("res://tests/CompositionSamples.gd")

func _silhouettes(t) -> void:
	for aspect in ["wide","round","tall"]:
		var seen := {}
		for shape in Layout.SHAPES:
			var motif: Dictionary = V.sketch("auto",shape,"fly").figure
			motif.aspect = aspect
			var fitted := Layout.layout(motif)
			if not fitted.has("drawing"):
				t.check(false,"render "+aspect+" "+shape)
				continue
			var drawing: Dictionary = fitted.drawing
			var tracks: Dictionary = Art.raster(drawing).tracks
			var signature := PackedByteArray()
			for track in ["idle","action","impact","fly"]:
				for frame in tracks[track]:
					signature.append_array(Art.image(drawing,frame.pixels).get_data())
			var hash_bytes := signature.hex_encode().sha256_text()
			t.check(signature.size()==16*4*24*24 and not seen.has(hash_bytes),
				"distinct RGBA atlas "+aspect+" "+shape+" vs "+seen.get(hash_bytes,""))
			seen[hash_bytes] = shape

func run(t):
	_silhouettes(t)
	var mesh := D.silk()
	var result := Art.raster(mesh)
	t.check(not result.has("code") and result.metrics.parts==23,"jointed subtree expansion")
	if result.has("code"): return false
	t.check(result.tracks.idle[0].sockets.emit!=result.tracks.action[1].sockets.emit,"animated attachment")
	t.check(result.tracks.crawl[0].pixels!=result.tracks.crawl[1].pixels,"phase driven feet")
	t.check(result.tracks.idle[0].pixels!=result.tracks.impact[1].pixels,"recoil uses inherited transforms")
	# Reassemble a known actor with a new asymmetric head and unrelated wings.
	var a := D.wool()
	var b := D.wings()
	var base := A.compile(F.carrier())
	var spec := F.carrier()
	a.parts.append(D.p(1,"wing","taper",10,8,-4,-8,1,
		{"pose":"flap","travel":1,"swing":1,"z":-2,"mirror":"part","turn":10}))
	a.motion = b.motion
	a.sockets.append({"name":"gaze","part":11,"x":0,"y":0})
	a.sockets.append({"name":"trail","part":4,"x":-2,"y":0})
	spec.drawings[0] = a
	var mixed := A.compile(spec)
	t.check(mixed.ok,"append moving wings to unrelated body "+str(mixed.get("feedback",{}).get("code","")))
	if not mixed.ok: return false
	t.check(mixed.spell.data.mechanics==base.spell.data.mechanics and mixed.bounds==base.bounds
		and mixed.spell.data.id!=base.spell.data.id,"paint cannot change price or mechanics")
	var different := Art.raster(a)
	t.check(different.metrics.coverage>Art.raster(D.wool()).metrics.coverage and different.tracks.fly[0].pixels!=different.tracks.fly[1].pixels,
		"new limb attachment changes silhouette and action")
	t.check(Art.raster(a)==different and Art.atlas(a).idle[0].texture==Art.atlas(a).idle[0].texture,
		"stable raster and texture cache")
	var broken := mesh.duplicate(true)
	broken.parts[7].mirror = "part"
	_reject(t,broken,"DOUBLE_MIRROR")
	broken = mesh.duplicate(true)
	broken.parts.append(D.p(1,"effect","ellipse",2,2,6,-1,0,{"mirror":"part"}))
	_reject(t,broken,"PART_LIMIT")
	broken = mesh.duplicate(true)
	broken.parts[1].parent = 3
	_reject(t,broken,"FORWARD_PARENT")
	for bad in [[0,"parent",1,"ROOT_PARENT"],[0,"role","head","ROOT_ROLE"],[0,"mirror","part","ROOT_MIRROR"],
			[1,"parent",0,"EXTRA_ROOT"],[1,"parent",2,"SELF_PARENT"],[1,"parent",4,"FORWARD_PARENT"]]:
		broken = mesh.duplicate(true)
		broken.parts[bad[0]][bad[1]] = bad[2]
		var error := Art.raster(broken)
		t.check(error.get("code")==bad[3] and error.get("part")==bad[0]+1 and error.get("actual")==bad[2]
			and error.field=="parts[%d].%s"%[bad[0],bad[1]] and error.has("allowed") and not error.hint.is_empty(),
			"typed rig repair "+bad[3])
	broken = D.wool()
	broken.parts[0].x = 12
	_reject(t,broken,"CLIPPED")
	broken = D.wool()
	broken.scale = 200
	_reject(t,broken,"WORLD_SIZE")
	broken = D.wool()
	broken.sockets.append(broken.sockets[0])
	_reject(t,broken,"SOCKET")
	broken = D.wool()
	broken.parts.append(D.p(1,"eye","ellipse",2,2,0,0,2,{"z":-6}))
	_reject(t,broken,"HIDDEN_PART")
	broken = D.wool()
	broken.parts[1]["texture"] = "not an input"
	t.check(Art.raster(broken).has("code"),"no image paths")
	return true

func _reject(t,art: Dictionary,reason: String) -> void:
	var out := Art.raster(art)
	t.check(out.get("code","")==reason,"expected "+reason+" got "+out.get("code","accepted"))
