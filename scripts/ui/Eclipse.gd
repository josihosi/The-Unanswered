extends Control
## Small static menu mark, also used when there is no equipped drawing.
const Ui := preload("res://scripts/ui/Ui.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var radius := minf(size.x,size.y)*0.43
	var at := size/2
	draw_circle(at,radius,Color("222f4c"))
	draw_arc(at,radius,0,TAU,96,Ui.EDGE,1,true)
	for i in 16:
		var v := Vector2.from_angle(TAU*i/16)
		draw_line(at+v*radius*0.78,at+v*radius*(1.1 if i%4==0 else 0.93),Ui.GOLD if i%4==0 else Ui.EDGE,1.5,true)
	draw_circle(at,radius*0.61,Ui.GOLD,true,-1,true)
	draw_circle(at+Vector2(radius*0.23,-radius*0.18),radius*0.5,Color("222f4c"),true,-1,true)
	for point in [at+Vector2(0.29,-0.23)*radius,at+Vector2(0.60,0.16)*radius]:
		var small := radius*0.12
		draw_colored_polygon(PackedVector2Array([point+Vector2.UP*small*1.6,point+Vector2.RIGHT*small,
			point+Vector2.DOWN*small*1.6,point+Vector2.LEFT*small]),Ui.MINT)
