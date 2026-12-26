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

func run(t):
	var contours := {}
	var art := figures().merged(surfaces())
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
