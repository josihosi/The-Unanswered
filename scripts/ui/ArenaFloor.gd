extends Node2D
## Static inlay on the existing tile. No combat randomness or per-frame redrawing.
const LINE := Color("7486b239")
const BRASS := Color("c8aa703d")
const INK := Color("0d1223")
const EDGE := Color("c8aa7073")

func _draw() -> void:
	draw_rect(Rect2(-650,-650,1300,1300),Color("111a32a0"))
	for side in 4:
		draw_set_transform(Vector2.ZERO, side * PI / 2.0)
		_border()
	draw_set_transform(Vector2.ZERO)
	for radius in [110,120,355,360,588]:
		draw_arc(Vector2.ZERO,radius,0,TAU,192,LINE,1,true)
	for i in 32:
		var v := Vector2.from_angle(TAU*i/32)
		var major := i%4 == 0
		draw_line(v*(302 if major else 343),v*356,BRASS if major else LINE,1.5 if major else 1,true)
		if major:
			_star(v*330,7.0,BRASS)
			draw_line(v*120,v*153,BRASS,1,true)
	for i in 8:
		draw_line(Vector2.from_angle(i*PI/4)*301,Vector2.from_angle((i+3)*PI/4)*301,LINE,1,true)
	# Two concentric arcs meet to form the crescent in the front door emblem.
	draw_arc(Vector2.ZERO,66,0.52,4.65,80,BRASS,2,true)
	draw_arc(Vector2(29,-26),50,0.91,4.02,80,BRASS,2,true)
	_star(Vector2(36,-35),11,BRASS)
	_star(Vector2(69,-9),5,BRASS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 53627
	for i in 110:
		var center := Vector2(rng.randi_range(-610,610),rng.randi_range(-610,610))
		if center.length() < 120: continue
		_star(center,3 if i%4 == 0 else 1.3,LINE)

func _star(at: Vector2, r: float, ink: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r*1.55,at+Vector2.RIGHT*r,
		at+Vector2.DOWN*r*1.55,at+Vector2.LEFT*r]),ink)

func _border() -> void:
	draw_rect(Rect2(-650,-650,1300,10),INK)
	draw_line(Vector2(-640,-639),Vector2(640,-639),EDGE,2)
	draw_line(Vector2(-627,-627),Vector2(627,-627),LINE,1)
	for i in range(-4,5):
		_star(Vector2(i*144,-634),3.9,EDGE)
	draw_polyline(PackedVector2Array([Vector2(-619,-590),Vector2(-590,-619),Vector2(-530,-619)]),EDGE,1.5,true)
	_star(Vector2(-611,-611),5.8,EDGE)
