extends RefCounted
## Shape checks on the actual ink masks, without labels or palette IDs.
## An outline test cannot certify recognition by a player.
const V := preload("res://tests/CompositionSamples.gd")
const Raster := preload("res://scripts/spells/SpriteCompiler.gd")
const Layout := preload("res://scripts/spells/SpriteLayout.gd")

static func figures() -> Dictionary:
	var ridge := [V.detail("shaft","line","center","still","dark","large"),
		V.detail("grip","capsule","back","still","dark"),V.detail("edge","wedge","front_bottom","sway","accent","huge")]
	var mobile := [V.detail("head","ellipse","front_top","breathe","accent","large"),
		V.detail("jaw","wedge","front_bottom","extend"),V.detail("eye","ellipse","face","blink","dark","small")]
	var icon: Dictionary = V.sketch("auto","diamond","bank","jade",ridge).figure
	var creature: Dictionary = V.sketch("auto","ellipse","walk","gold",mobile).figure
	return {"narrow_shaft":icon,"fringed_end":icon,"broad_head":icon,
		"radiating":V.sketch("auto","ellipse","bank","rose",[V.detail("effect","taper","back","sway","accent","large"),
			V.detail("ornament","ellipse","center","breathe","glow")]).figure,
		"beak":creature,"long_neck":creature,
		"paired_wings":V.sketch("auto","drop","fly","ice",[V.detail("wing","taper","side_pair","still","glow","large")]).figure,
		"legs":V.sketch("auto","ellipse","walk","violet",[V.detail("limb","rectangle","bottom","still")]).figure,
		"long_tail":V.sketch("auto","ellipse","crawl","jade",[V.detail("tail","fork","back","still")]).figure,
		"upright":V.sketch("auto","rectangle","still","gold").figure,
		"ring":V.sketch("auto","ellipse","still","violet").figure,
		"round_core":V.sketch("auto","diamond","still","ice").figure,
		"curved_strip":V.sketch("auto","ellipse","still","rose").figure}

static func surfaces() -> Dictionary:
	var ends := [V.detail("crest","ring","top","sway","glow"),V.detail("ornament","diamond","bottom","extend","accent")]
	var raised := [V.detail("head","ellipse","top","breathe","glow"),V.detail("limb","taper","side_pair","sway","accent"),
		V.detail("crest","trapezoid","top","still","dark"),V.detail("eye","ellipse","eye_pair","blink","dark","small")]
	var jointed := [V.detail("head","ellipse","front","breathe","accent"),V.detail("limb","capsule","feet_pair","stride","dark"),
		V.detail("eye","ellipse","face","blink","dark","small")]
	return {"open_bars":V.sketch("auto","ring","still","gold",ends.slice(0,1)).figure,
		"courses":V.sketch("auto","rectangle","still","ash").figure,
		"facets":V.sketch("auto","diamond","bank","prism").figure,
		"lobes":V.sketch("auto","ellipse","bank","linen").figure,
		"segments":V.sketch("auto","capsule","crawl","jade",jointed).figure,
		"splayed":V.sketch("auto","ellipse","still","rose",[V.detail("grip","capsule","bottom","extend","glow")]).figure,
		"flared":V.sketch("auto","trapezoid","still","gold",ends).figure,
		"crossbar":V.sketch("auto","rectangle","walk","copper",raised).figure,
		"rimmed":V.sketch("auto","trapezoid","still","copper",[V.detail("ornament","diamond","center","blink","glow")]).figure}

static func islands(pixels: PackedByteArray, y: int) -> int:
	var total := 0
	for x in 32:
		if pixels[32*y+x]>1 and (x==0 or pixels[32*y+x-1]<=1): total += 1
	return total

static func column(pixels: PackedByteArray, x: int) -> int:
	var total := 0
	for y in 32:
		if pixels[32*y+x]: total += 1
	return total

func _landmarks(t) -> void:
	var feature := [V.detail("ornament","facets","center","still","glow","large")]
	var silhouettes := {}
	for shape in ["diamond","rectangle"]:
		var base: Dictionary = V.sketch("invoke",shape,"fly","prism",feature).figure
		var proposal := Layout.layout(base,"facets")
		var atlas := Raster.raster(proposal.drawing)
		var pixels: PackedByteArray = atlas.tracks.idle[0].pixels
		silhouettes[shape] = pixels
		t.check(proposal.drawing.parts[0].shape==shape and atlas.metrics.bounds[2]-atlas.metrics.bounds[0]>=20,
			"keep the structural outline under a finish "+shape)
		t.check(atlas.tracks.impact[1].pixels!=pixels,"real hit track keeps a separate key pose "+shape)
	t.check(column(silhouettes.diamond,6)<column(silhouettes.diamond,16)/2 and
		column(silhouettes.rectangle,6)==column(silhouettes.rectangle,16),"sloping shoulders versus squared shoulders")
	var components := [V.detail("eye","ellipse","eye_pair","blink","dark","small"),
		V.detail("head","ellipse","top","breathe","accent"),V.detail("wing","plume","upper_pair","flap","glow","large"),
		V.detail("limb","capsule","feet_pair","stride","dark")]
	var sketch: Dictionary = V.sketch("auto","capsule","fly","amber",components).figure
	var prior := sketch.duplicate(true)
	var outcome := Layout.layout(sketch,"paired_wings")
	var art: Dictionary = outcome.drawing
	var atlas := Raster.raster(art)
	t.check(sketch==prior and art.parts[1].role=="head" and art.parts[2].role=="eye" and
		art.parts[2].parent==2 and art.parts[2].mirror=="part","link eyes supplied before the face without editing the input")
	t.check(art.parts[1].y<=-6 and art.parts[4].y>=6 and art.parts[3].x>=7 and art.parts[3].mirror=="part",
		"room above head, behind wings and below feet")
	t.check(atlas.tracks.fly[1].pixels!=atlas.tracks.fly[3].pixels and
		atlas.tracks.idle[0].pixels!=atlas.tracks.idle[2].pixels,"wing stroke and blink survive placement")
	var decal: Dictionary = V.sketch("auto","rectangle","fly","linen",[V.detail("ornament","star","center","still","glow","huge")]).figure
	var stamp := Layout.layout(decal)
	t.check(stamp.drawing.parts[1].h<=stamp.drawing.parts[0].h-4,"an oversized emblem leaves bare edges")
	var shaft := [V.detail("grip","capsule","back","still","dark"),V.detail("edge","fork","front","extend","accent","large")]
	var implement: Dictionary = V.sketch("auto","taper","bank","scarlet",shaft).figure
	var tool := Raster.raster(Layout.layout(implement,"broad_head").drawing)
	t.check(tool.tracks.action[1].sockets.emit[0]>tool.tracks.action[0].sockets.emit[0] and
		tool.tracks.action[1].sockets.grip==tool.tracks.action[0].sockets.grip,"extend the active end on the action frame without moving the grip")

func _assembly(t):
	var panels := {}
	for aspect in ["upright","slender","round"]:
		var face: Dictionary = V.sketch("invoke","lobes","still","copper").figure
		face.aspect = aspect
		var fit := Layout.layout(face,"lobes")
		var limits: Array = fit.silhouette.bounds
		panels[aspect] = Vector2i(limits[2]-limits[0],limits[3]-limits[1])
	t.check(panels.upright.y>panels.upright.x and panels.slender.x>panels.slender.y and
		absi(panels.round.x-panels.round.y)<4,"one contour respects three requested proportions")
	var roles := [V.detail("head","ellipse","top","breathe"),V.detail("eye","rectangle","eye_pair","blink","dark"),
		V.detail("crest","taper","horn_pair","sway","glow","normal","up"),V.detail("limb","capsule","feet_pair","stride")]
	var sketch: Dictionary = V.sketch("invoke","ellipse","walk","amber",roles).figure
	var before := sketch.duplicate(true)
	var rig := Layout.layout(sketch,"legs")
	var p: Array = rig.drawing.parts
	t.check(p[2].parent==2 and p[3].parent==2 and p[4].parent==1 and p[3].mirror=="part",
		"eyes and paired crown follow their head while feet follow the torso")
	t.check(p[3].y<0 and p[4].y>0 and not rig.compact and before==sketch,"preserve relative height and input data")
	var cut: Dictionary = V.sketch("invoke","wedge","bank","jade",[V.detail("shell","facets","center","still")]).figure
	var face := Layout.layout(cut,"facets")
	t.check(face.drawing.parts[0].shape=="wedge","do not replace a directional cut by a rectangular panel")
	var bar: Dictionary = V.sketch("invoke","capsule","still","gold",[V.detail("head","ellipse","top","breathe"),
		V.detail("crest","fringe","top","sway"),V.detail("appendage","line","side_pair","extend")]).figure
	var cap := Layout.layout(bar,"fringed_end")
	t.check(cap.drawing.parts[1].shape=="ellipse" and cap.drawing.parts[2].shape=="fringe" and
		cap.drawing.parts[3].mirror=="part","accent around a face must not reshape the head or erase reflected limbs")

func _performance(t):
	for side in ["bottom","back","front","top"]:
		var hand := [V.detail("appendage","taper",side,"extend","accent","normal","out")]
		var sketch: Dictionary = V.sketch("invoke","capsule","walk","linen",hand).figure
		var rig := Layout.layout(sketch).drawing as Dictionary
		var frames := Raster.raster(rig)
		var idle: Array = frames.tracks.idle[0].sockets.emit
		var action: Array = frames.tracks.action[1].sockets.emit
		var axis: Vector2i = {"front":Vector2i.RIGHT,"bottom":Vector2i.DOWN,"back":Vector2i.LEFT,"top":Vector2i.UP}[side]
		t.check(Vector2i(action[0]-idle[0],action[1]-idle[1]).sign()==axis and
			frames.tracks.action[3].sockets.emit==idle,"extend on the requested side, then settle "+side)
		# Original drawings saved before coordinated action retain
		# their original rightward motion, including vertical sockets.
		rig.parts[0].pose = "breathe"
		var previous := Raster.raster(rig)
		if previous.has("tracks"):
			var prior: Array = previous.tracks.action[1].sockets.emit
			t.check(prior[0]>idle[0] and prior[1]==idle[1],"original saved pose still plays")
		rig.parts[1].pose = "perform"
		t.check(Raster.raster(rig).get("code")=="JOINT_POSE","opt-in belongs to the root")
	var decals := []
	for shape in ["ring","star"]:
		var badge := [V.detail("ornament",shape,"center","still","glow","large")]
		var inner: Dictionary = V.sketch("invoke","rectangle","still","prism",badge).figure
		var drawn := Raster.raster(Layout.layout(inner).drawing)
		decals.append(drawn.tracks.idle[0].pixels)
	var changed := 0
	for i in decals[0].size():
		if decals[0][i]!=decals[1][i]: changed+=1
	t.check(changed>=10,"a multicolor surface cannot wash out the emblem")

func _linked_details(t):
	var shared := V.detail("limb","capsule","side_pair","extend","accent","normal","out")
	var claws := V.detail("appendage","fork","previous_tip","still","glow","small","right")
	var icon: Dictionary = V.sketch("invoke","rectangle","walk","amber",[shared,claws]).figure
	var source := icon.duplicate(true)
	var assembled := Layout.layout(icon)
	var p: Array = assembled.drawing.parts
	var atlas := Raster.raster(assembled.drawing)
	t.check(icon==source and p[1].mirror=="tree" and p[2].mirror=="none" and p[2].parent==2 and p[2].socket==5 and
		atlas.metrics.parts==5,"a single authored tip follows both reflected limbs")
	var open: Array = atlas.tracks.action[1].sockets.emit
	var shut: Array = atlas.tracks.action[0].sockets.emit
	t.check(open[0]>shut[0] and open[1]==shut[1] and assembled.drawing.sockets[1].part==3,
		"the emitter and its attached detail travel together")
	icon.details[1].place = "previous_center"
	var center := Layout.layout(icon)
	var badge := Raster.raster(center.drawing)
	t.check(center.drawing.parts[2].socket==4 and badge.metrics.sockets.emit[0]<shut[0],
		"a marking crosses the middle of its carrier, not the tip")
	# Rotate the same mother joint upward. Its local x tip is now above it.
	icon.details = [V.detail("shaft","rectangle","top","extend","dark","small","up"),claws.duplicate(true)]
	icon.details[1].place = "previous_tip"
	var raised := Layout.layout(icon)
	var top := Raster.raster(raised.drawing)
	t.check(top.metrics.sockets.emit[1]<16 and top.tracks.action[1].sockets.emit[1]<top.metrics.sockets.emit[1],
		"a change of parent orientation carries the end around the joint")
	t.check(Layout.PLACES.size()==Layout.SLOTS.size(),"each absolute location has a physical socket")
	for link in Layout.LINKED:
		t.check(link in Layout.ATTACHMENTS and link not in Layout.PLACES,"relative joints are not body sockets")
		var chain: Array = []
		for i in 5: chain.append(V.detail("ornament","ellipse",link,"still","glow","small"))
		var deep := Layout.layout(V.sketch("invoke","ellipse","still","amber",chain).figure)
		t.check(deep.get("code")=="LAYOUT" and deep.get("hint","").contains("four"),"do not flatten or discard an illegal chain")
		chain[3].place = "top"
		var pair := Layout.layout(V.sketch("invoke","ellipse","still","amber",chain).figure)
		t.check(pair.has("drawing") and pair.drawing.parts.size()==6 and pair.drawing.parts[4].parent==1 and
			pair.drawing.parts[5].parent==5,"a new body anchor resets the chain without dropping parts")

func _seating(t):
	var marks := [V.detail("edge","rectangle","center","still","dark","large"),
		V.detail("shaft","taper","center","rotate","glow","large","up"),
		V.detail("ornament","diamond","top","still","accent","small","up")]
	var sketch: Dictionary = V.sketch("invoke","ring","bank","ice",marks).figure
	var mounted := Layout.layout(sketch,"ring")
	var parts: Array = mounted.drawing.parts
	t.check(parts[1].x==0 and parts[2].x==0 and parts[1].y==0 and parts[2].y==0 and
		parts[2].z>parts[1].z and parts[3].y<=-8,"mount layers concentrically with the pointer in front")
	var tracks: Dictionary = Raster.raster(mounted.drawing).tracks
	t.check(tracks.bank[1].pixels!=tracks.bank[2].pixels and tracks.bank[1].pixels!=tracks.bank[3].pixels,
		"centered pointer still turns across real movement frames")
	var wheels := [V.detail("shell","rectangle","center","still","dark"),
		V.detail("limb","ellipse","lower_pair","stride"),V.detail("ornament","diamond","center","still","glow","small")]
	var vehicle := Layout.layout(V.sketch("auto","rectangle","walk","copper",wheels).figure)
	var pad: Dictionary = vehicle.drawing.parts[2]
	t.check(pad.w==pad.h and pad.x>pad.w/2 and pad.y>=7 and pad.mirror=="part",
		"separate paired round feet beneath a horizontal body")
	var stroke := [V.detail("shaft","line","center","extend","accent","large","right"),
		V.detail("ornament","ring","front","still","glow","small","right")]
	var shape := Layout.layout(V.sketch("auto","wedge","fly","ash",stroke).figure,"flared")
	var base: Dictionary = shape.drawing.parts[0]
	t.check(base.shape=="wedge" and base.w>base.h and shape.drawing.parts[1].z>base.z,
		"preserve horizontal tapered contours even when emphasizing a flare")
	var winged := [V.detail("head","ellipse","front","still"),V.detail("wing","triangle","upper_pair","flap","glow","large","up"),
		V.detail("tail","flared","back","extend","accent","huge","left")]
	var mobile := Layout.layout(V.sketch("auto","capsule","fly","copper",winged).figure)
	var atlas := Raster.raster(mobile.drawing)
	t.check(mobile.drawing.parts[2].mirror=="part" and atlas.tracks.fly[1].pixels!=atlas.tracks.fly[3].pixels and
		atlas.tracks.action[1].sockets.emit[0]<atlas.tracks.idle[0].sockets.emit[0],
		"left extension emits from the acting end and leaves independently moving wings")

func _open_poses(t):
	var painter := preload("res://scripts/prayer/Weave.gd")
	var tools := preload("res://scripts/prayer/DesignTools.gd")
	var wire: Dictionary = painter.schema("illustrate",{"handle":1,"profiles":["fast"],"parts":1},true)
	var primary: Dictionary = wire.properties.first_actor_art.properties
	var detail: Dictionary = primary.details.items.properties
	t.check("unfold" in detail.pose.enum and "inside_top" in detail.place.enum and "wide_panel" in detail.size.enum,
		"expose offsets, proportions and opening pose in the strict drawing tool")
	for shape in Raster.Tiles.OUTLINES:
		var figure: Dictionary = V.sketch("invoke",shape,"bank","ice").figure
		var fitted := Layout.layout(figure)
		t.check(shape in primary.silhouette.enum and shape in detail.shape.enum and
			tools.check("draw_figure",0,figure).is_empty() and fitted.has("drawing") and
			not Raster.raster(Layout.accent(shape,"amber")).has("code"),"bounded contour on primary or secondary "+shape)
	t.check(not Raster._inside("frame",0,0,20,14) and Raster._inside("frame",0.9,0,20,14) and
		Raster._inside("cross",0,0,13,13) and not Raster._inside("cross",0.8,0.8,13,13),
		"open window and filled junction have opposite centers")
	t.check(Raster._inside("wave",0.5,0.62,20,8) and Raster._inside("wave",-0.5,-0.62,20,8) and
		not Raster._inside("wave",-0.5,0.62,20,8) and not Raster._inside("curl",0,-0.51,16,16) and
		Raster._inside("curl",0,-0.84,16,16) and Raster._inside("curl",0,-0.28,16,16),
		"continuous S bend and two separated turns")
	var labels := [V.detail("ornament","cross","inside_front","still","glow","small"),
		V.detail("ornament","diamond","inside_back","still","dark","small")]
	var placed := Layout.layout(V.sketch("invoke","frame","still","jade",labels).figure)
	var parts: Array = placed.drawing.parts
	t.check(parts[1].x==4 and parts[2].x==-4 and parts[1].y==0 and parts[2].y==0,
		"opposing labels stay on the inner surface")
	var action := [V.detail("edge","flared","top","unfold","accent","wide_panel","up"),
		V.detail("ornament","frame","center","still","dark","square"),
		V.detail("ornament","diamond","center","still","glow","small")]
	var armor := Layout.layout(V.sketch("auto","rectangle","still","copper",action).figure)
	var before: Dictionary = armor.drawing.duplicate(true)
	var atlas := Raster.raster(armor.drawing)
	var cuts: Array = atlas.tracks.action
	var blade: Dictionary = armor.drawing.parts[1]
	t.check(blade.w==16 and blade.h==8 and blade.turn==8 and blade.y<=-7 and armor.drawing.sockets[1].part==2,
		"upward spread stays on its socket even with a horizontal aspect")
	# Frame 1 also carries an action highlight. Compare occupied pixels
	# for its hold, then compare full color again after the highlight.
	var count := 0
	var held := true
	for i in cuts[0].pixels.size():
		if cuts[1].pixels[i] and not cuts[0].pixels[i]: count+=1
		if bool(cuts[1].pixels[i])!=bool(cuts[2].pixels[i]): held = false
	t.check(count>=20 and held and cuts[0].pixels==cuts[3].pixels and
		cuts[0].pixels==atlas.tracks.idle[0].pixels and cuts[0].sockets.emit==cuts[1].sockets.emit and
		before==armor.drawing,"open on the action, hold, return exactly and never alter the source")
	action[0].pose = "still"
	var fixed := Raster.raster(Layout.layout(V.sketch("auto","rectangle","still","copper",action).figure).drawing)
	t.check(fixed.tracks.action[0].pixels==fixed.tracks.action[2].pixels and fixed.tracks.action[1].pixels==cuts[1].pixels and
		fixed.tracks.action[2].pixels==cuts[2].pixels,
		"control leaves full width visible at rest")
	action[0].size = "very_long"
	t.check(not tools.check("draw_figure",0,V.sketch("auto","rectangle","still","copper",action).figure).is_empty(),
		"custom proportions still reject unknown values")

func _authored_profiles(t, art: Dictionary) -> void:
	# These earlier fixtures asked a finish to replace a different
	# silhouette or asked for an upright body with a wide aspect.
	# Keep each contradictory input as a negative control, then request
	# the actual shape for the original pixel and animation tests.
	var bodies := {"ring":"ring","curved_strip":"crescent","round_core":"ellipse"}
	for key in Raster.Tiles.PARTS:
		if key!="facets": bodies[key] = key
	for key in ["upright"]+bodies.keys():
		var prior: Dictionary = art[key].duplicate(true)
		var kept := Layout.layout(art[key],key)
		t.check(art[key]==prior and kept.has("drawing") and kept.drawing.parts[0].shape==prior.silhouette
			and kept.silhouette.profile=="standard_fit" and not Raster.raster(kept.drawing).has("code"),
			"conflicting emphasis leaves the actual body intact "+key)
		if key=="upright": art[key].aspect = "upright"
		else:
			art[key].silhouette = bodies[key]
			if key in ["round_core","ring"]: art[key].aspect = "round"
	var handle := [V.detail("shaft","line","center","still","dark","large","up"),
		V.detail("grip","rectangle","bottom","still","accent","normal","down")]
	for shape in ["crescent","arc","ring"]:
		var shaft: Dictionary = V.sketch("invoke",shape,"fly","rose",handle).figure
		shaft.aspect = "tall"
		var evidence := Layout.layout(shaft,"narrow_shaft")
		var parts: Array = evidence.drawing.parts
		t.check(parts[0].shape==shape and parts[0].h>parts[0].w and parts[1].turn==12 and parts[2].turn==4 and
			evidence.silhouette.profile=="standard_fit","vertical grip leaves room for an opening "+shape)
	for key in ["courses","open_bars","rimmed"]:
		var panel: Dictionary = V.sketch("auto","trapezoid","still","ice",[V.detail("shell",key,"face","still","dark")]).figure
		panel.aspect = "broad"
		var assembly := Layout.layout(panel,key)
		var parts: Array = assembly.drawing.parts
		var pixels: PackedByteArray = Raster.raster(assembly.drawing).tracks.idle[0].pixels
		t.check(assembly.silhouette.profile==key and parts[0].shape=="trapezoid" and parts[1].shape==key
			and parts[1].w<parts[0].w and column(pixels,8)<column(pixels,16),key+" inside tapered shoulders")
	var curve: Dictionary = V.sketch("invoke","wave","fly","jade").figure
	var wave := Layout.layout(curve,"curved_strip")
	t.check(wave.drawing.parts[0].shape=="wave" and wave.silhouette.profile=="curved_strip",
		"a wavy stroke is already curved")

func run(t):
	_open_poses(t)
	_seating(t)
	_linked_details(t)
	_performance(t)
	_landmarks(t)
	_assembly(t)
	var contours := {}
	var art := figures().merged(surfaces())
	_authored_profiles(t,art)
	for key in art:
		var result := Layout.layout(art[key],key)
		if not result.has("drawing"):
			t.check(false,key+" failed placement")
			continue
		var image := Raster.raster(result.drawing)
		t.check(result.silhouette.get("profile","")==key and not image.has("code"),key+" emphasis survives every track "+str(result.fit))
		var bounds: Array = image.metrics.bounds
		var first: PackedByteArray = image.tracks.idle.front().pixels
		var mask := PackedByteArray()
		for pixel in first: mask.append(int(pixel>0))
		t.check(mask not in contours.values(),key+" separate unpainted contour")
		contours[key] = mask
		var span: int = bounds[2]-bounds[0]+1
		var height: int = bounds[3]-bounds[1]+1
		match key:
			"open_bars":
				t.check(islands(first,17)>=4 and first[17*32+16]==0,"four separate uprights with visible gaps")
			"facets":
				var sheet := Raster.image(result.drawing,first)
				var true_colors := {}
				for j in 32:
					for i in 32:
						var rgba := sheet.get_pixel(i,j)
						if rgba.a>0: true_colors[rgba.to_html(false)] = true
				t.check(true_colors.size()==4 and true_colors.has("36d9ff") and true_colors.has("f95886"),"lit cells retain distinct hues")
			"segments","crossbar":
				t.check(span>22 and image.tracks[art[key].motion][1].pixels!=image.tracks[art[key].motion][3].pixels,"moving articulated joints on a structural core")
			"splayed": t.check(islands(first,10)>=4,"separate raised tips")
			"flared": t.check(column(first,16)>column(first,7),"flared body over a narrower rim")
			"narrow_shaft","fringed_end","broad_head":
				t.check(span>=24 and column(first,14)<=7 and column(first,24)>column(first,14),key+" narrow middle and wide working end "+str([span, column(first,14), column(first,24)]))
			"long_neck","beak":
				t.check(result.drawing.parts[2].parent==2 and result.drawing.parts[3].parent==2 and image.tracks.idle[2].pixels!=first,"face moves and blinks as one")
			"ring": t.check(first[16*32+16]==0 and column(first,16)>0,"open center")
			"upright": t.check(height>=2*span,"long vertical axis")
			"paired_wings":
				t.check(span>=24 and abs(column(first,6)-column(first,25))<=1 and image.tracks.fly[1].pixels!=image.tracks.fly[3].pixels,"paired moving extremities")
			"legs": t.check(image.tracks.walk[1].pixels!=image.tracks.walk[3].pixels and height>=18,"separated walking legs")
			"radiating": t.check(image.tracks.bank[1].pixels!=image.tracks.bank[3].pixels and span>=24,"taper and flare move around core")
			"round_core": t.check(abs(span-height)<=1 and first[16*32+16]!=0,"filled disk")
			"curved_strip": t.check(first[16*32+20]==0 and first[16*32+10]!=0,"one side cut away")
			"long_tail": t.check(span>=22 and image.tracks.crawl[1].pixels!=image.tracks.crawl[3].pixels,"rear extension swings")
	return true
