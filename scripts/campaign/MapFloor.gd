extends Node2D
## Map art drawn once, using authored shapes and a deterministic decorative seed.
var map: Dictionary
func setup(data: Dictionary) -> void:
	map = data
	queue_redraw()

func _draw() -> void:
	if map.is_empty(): return
	var dark := Color(map.palette[0])
	var tile := Color(map.palette[1])
	var accent := Color(map.palette[2])
	var gold := Color(map.palette[3])
	draw_rect(Rect2(-650,-650,1300,1300),dark)
	if map.id=="cloister":
		_cloister(dark,tile,accent,gold)
	elif map.id=="foundry":
		for x in range(-610,611,76):
			draw_line(Vector2(x,-620),Vector2(x,620),tile,3)
		for y in range(-600,601,100):
			draw_line(Vector2(-620,y),Vector2(620,y),tile,2)
		# Authored quiet gallery crossings stop at the live copper strip.
		# Hazard lane positions and art remain unchanged.
		for route in map.get("layout_paths",[]):
			var y:float=route[0].y
			for span in [Vector2(-610,-285),Vector2(-185,185),Vector2(285,610)]:
				draw_rect(Rect2(Vector2(span.x,y-28.0),Vector2(span.y-span.x,56.0)),tile.darkened(0.10))
				draw_line(Vector2(span.x,y),Vector2(span.y,y),accent.darkened(0.48),2,true)
		for x in [-235,235]:
			draw_rect(Rect2(x-49,-620,98,1240),tile)
			for y in range(-600,601,48):
				draw_rect(Rect2(x-36,y,72,8),accent.darkened(0.4))
			draw_line(Vector2(x-43,-620),Vector2(x-43,620),accent,2)
			draw_line(Vector2(x+43,-620),Vector2(x+43,620),accent,2)
		for x in [-485,465]:
			for y in [-240,190]:
				draw_rect(Rect2(x-70,y-55,140,110),tile)
				draw_arc(Vector2(x,y),40,0,TAU,48,accent,4)
	else:
		for radius in [96,200,348,525]:
			draw_arc(Vector2.ZERO,radius,0,TAU,128,tile,4,true)
		for i in 12:
			var a := Vector2.from_angle(i*TAU/12)*525
			draw_line(Vector2.ZERO,a,tile,1,true)
			draw_circle(a,5,accent)
		for i in map.shrines.size():
			draw_line(map.shrines[i],map.shrines[(i+1)%map.shrines.size()],accent.darkened(0.5),2,true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 72613
	for i in 220:
		var p := Vector2(rng.randi_range(-600,600),rng.randi_range(-600,600))
		if map.id=="cloister": continue # the authored garden has its own restrained texture
		var c := accent.darkened(rng.randf_range(0.25,0.65))
		draw_rect(Rect2(p,Vector2(2,2) if i%5!=0 else Vector2(4,4)),c)
	draw_rect(Rect2(-642,-642,1284,1284),accent.darkened(0.25),false,3)
	draw_rect(Rect2(-629,-629,1258,1258),tile.lightened(0.13),false,2)
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var p: Vector2=corner*605
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*17,p+Vector2.RIGHT*17,p+Vector2.DOWN*17,p+Vector2.LEFT*17]),gold.darkened(0.38))

func _on_route(at:Vector2,radius:float)->bool:
	var routes:Array=map.get("layout_paths",[])
	if routes.is_empty():return absf(at.x)<95 or absf(at.y)<75 or absf(absf(at.x)-330)<50
	for route in routes:
		for i in range(1,route.size()):
			var nearest:=Geometry2D.get_closest_point_to_segment(at,route[i-1],route[i])
			if at.distance_to(nearest)<=radius:return true
	return false

## A ruined cloister, not a maze: all architecture is flat floor art below
## actors, with no collision or changes to marked shrine/altar radii.
func _cloister(dark:Color,tile:Color,accent:Color,gold:Color) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=341907
	var mortar:=dark.darkened(0.13)
	var rim:=accent.lerp(tile,0.70)
	var shadow:=dark.darkened(0.22)
	var moss:=accent.lerp(dark,0.68)
	var patina:=gold.lerp(tile,0.85)
	# Broad quiet garden beds separated by worn, bevelled stone routes.
	for bed in [Rect2(-605,-605,250,460),Rect2(355,-605,250,460),Rect2(-605,145,250,460),Rect2(355,145,250,460)]:
		draw_rect(bed,dark.lightened(0.022))
		draw_rect(bed.grow(-6),moss.darkened(0.2),false,2)
	for x in range(-600,601,60):
		for y in range(-600,601,60):
			var at:=Vector2(x,y)
			if not _on_route(at,78.0):continue
			var slab:=Rect2(at-Vector2(28,28),Vector2(56,56))
			var c:=tile.darkened(rng.randf_range(0.0,0.16))
			draw_rect(slab,mortar)
			draw_rect(slab.grow(-2),c)
			draw_line(at+Vector2(-25,-25),at+Vector2(25,-25),rim.darkened(0.14),1)
			draw_line(at+Vector2(-25,-24),at+Vector2(-25,22),rim.darkened(0.23),1)
			draw_line(at+Vector2(-24,25),at+Vector2(25,25),shadow,2)
			# Sparse asymmetric chips and cracks rather than a noisy texture.
			var chip:=Vector2(rng.randi_range(-20,17),rng.randi_range(-18,17))
			if rng.randf()<0.42:
				var edge:=PackedVector2Array([at+chip,at+chip+Vector2(6,0),at+chip+Vector2(10,6)])
				draw_polyline(edge,c.darkened(0.23),1.0)
				draw_line(at+chip+Vector2(0,1),at+chip+Vector2(5,1),c.lightened(0.055),1)
			if rng.randf()<0.21:
				draw_rect(Rect2(at+Vector2(-26,18),Vector2(4,7)),moss)
			if rng.randf()<0.14:
				draw_rect(Rect2(at+Vector2(13,-26),Vector2(6,4)),mortar)
	# Foundation stones along the outer wall, broken open in four cardinal
	# directions. Restrict shadowed masonry to the edge of the walkable field.
	for side in [-1,1]:
		for i in range(-570,571,76):
			if absi(i)<96: continue
			var a:=Vector2(float(i),float(side)*616)
			var b:=Vector2(float(side)*616,float(i))
			for stone in [Rect2(a-Vector2(32,13),Vector2(64,26)),Rect2(b-Vector2(13,32),Vector2(26,64))]:
				draw_rect(stone.grow(4),shadow)
				draw_rect(stone,tile.darkened(0.08))
				draw_rect(stone.grow(-3),rim.darkened(0.22),false,1)
				draw_line(stone.position+Vector2(4,4),stone.position+Vector2(stone.size.x-4,4),rim,1)
	# Flat engraved lunar pavement, with no emissive ring or action icon.
	# Its stone border intentionally differs from the bright interactable cues.
	for at in [Vector2(-300,0),Vector2(300,0),Vector2(0,-300),Vector2(0,300)]:
		if not _on_route(at,48.0):continue
		var diamond:=PackedVector2Array([at+Vector2.UP*29,at+Vector2.RIGHT*29,at+Vector2.DOWN*29,at+Vector2.LEFT*29,at+Vector2.UP*29])
		draw_polyline(diamond,rim,1)
		draw_circle(at,17,patina)
		draw_circle(at+Vector2(7,-4),17,tile.darkened(0.09))
		draw_line(at+Vector2(-5,22),at+Vector2(5,22),rim,1)
	# Quiet garden ivy clusters and broken capitals. No bright dots at enemy
	# scale; no rigid interior walls that imply unimplemented collision.
	for at in [Vector2(-520,-410),Vector2(500,-470),Vector2(-505,455),Vector2(510,450),Vector2(-215,-480),Vector2(210,495)]:
		if _on_route(at,110.0):continue
		for j in 3:
			var root:Vector2=at+Vector2(rng.randi_range(-28,28),rng.randi_range(-24,24))
			var tip:=root+Vector2(rng.randi_range(-14,14),-18)
			draw_line(root,tip,moss,2)
			for k in 3:
				var leaf:=root.lerp(tip,float(k)/3.0)+Vector2(4 if k%2==0 else -4,0)
				draw_colored_polygon(PackedVector2Array([leaf+Vector2(-5,0),leaf+Vector2(0,-3),leaf+Vector2(5,0),leaf+Vector2(0,3)]),moss.lightened(0.055))
		draw_rect(Rect2(at-Vector2(23,9),Vector2(46,18)),shadow)
		draw_rect(Rect2(at-Vector2(19,7),Vector2(38,14)),tile.darkened(0.05))
		draw_line(at+Vector2(-17,-5),at+Vector2(17,-5),rim,1)
	# Carved moonwell plinths with spoke-shaped stone trim. Live shrine
	# progress and activity rings are still exclusively drawn by MapDirector.
	for pos in map.shrines:
		var center:Vector2=pos
		draw_circle(center,94,tile.darkened(0.09))
		draw_arc(center,95,0,TAU,80,rim,2,true)
		draw_arc(center,87,0,TAU,80,mortar,2,true)
		for i in 12:
			var axis:=Vector2.from_angle(i*TAU/12)
			var stone:=center+axis*84
			var tangent:=axis.orthogonal()
			draw_colored_polygon(PackedVector2Array([stone-axis*5-tangent*9,stone+axis*5-tangent*9,stone+axis*5+tangent*9,stone-axis*5+tangent*9]),rim.darkened(0.12))
	# Deliberate, low-contrast surface flecks outside the walkways and wells.
	for i in 100:
		var at:=Vector2(rng.randi_range(-570,570),rng.randi_range(-570,570))
		if _on_route(at,85.0):continue
		draw_rect(Rect2(at,Vector2(2,2)),moss.darkened(0.18))
