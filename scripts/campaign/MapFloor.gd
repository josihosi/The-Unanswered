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
		for x in range(-600,601,60):
			for y in range(-600,601,60):
				if absi(x)<95 or absi(y)<75 or absi(absi(x)-330)<50:
					draw_rect(Rect2(x-28,y-28,56,56),tile.darkened(float(posmod(x+y,180))/1000))
		for pos in map.shrines:
			draw_circle(pos,94,tile)
			draw_arc(pos,96,0,TAU,80,accent,2,true)
			for i in 12:
				var p: Vector2 = pos+Vector2.from_angle(i*TAU/12)*84
				draw_rect(Rect2(p-Vector2(7,4),Vector2(14,8)),accent.darkened(0.35))
	elif map.id=="foundry":
		for x in range(-610,611,76):
			draw_line(Vector2(x,-620),Vector2(x,620),tile,3)
		for y in range(-600,601,100):
			draw_line(Vector2(-620,y),Vector2(620,y),tile,2)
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
		if map.id=="cloister" and (absf(p.x)<100 or absf(p.y)<80): continue
		var c := accent.darkened(rng.randf_range(0.25,0.65))
		draw_rect(Rect2(p,Vector2(2,2) if i%5!=0 else Vector2(4,4)),c)
	draw_rect(Rect2(-642,-642,1284,1284),accent.darkened(0.25),false,3)
	draw_rect(Rect2(-629,-629,1258,1258),tile.lightened(0.13),false,2)
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var p: Vector2=corner*605
		draw_colored_polygon(PackedVector2Array([p+Vector2.UP*17,p+Vector2.RIGHT*17,p+Vector2.DOWN*17,p+Vector2.LEFT*17]),gold.darkened(0.38))
