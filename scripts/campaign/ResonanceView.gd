extends Node2D
## Original silver world geometry following actual physical consequences.
## This view has no gameplay, target choice, recipe or synthetic hit data.
var ferry:Dictionary={}
var address:Dictionary={}
var quiet:=false
func _ready()->void:z_index=2
func show_ferry(origin:Vector2,point:Vector2,destination:Vector2,reduced:bool)->void:
	ferry={"origin":origin,"point":point,"destination":destination}
	quiet=reduced
	queue_redraw()
func clear_ferry()->void:
	if not ferry.is_empty():
		ferry.clear()
		queue_redraw()
func show_address(site:Vector2,foe:Vector2,reduced:bool)->void:
	address={"site":site,"foe":foe}
	quiet=reduced
	queue_redraw()
func clear_address()->void:
	if not address.is_empty():
		address.clear()
		queue_redraw()
func _draw()->void:
	if not ferry.is_empty():_draw_ferry()
	if not address.is_empty():_draw_address()
func _draw_ferry()->void:
	var start:Vector2=to_local(ferry.origin)
	var at:Vector2=to_local(ferry.point)
	var goal:Vector2=to_local(ferry.destination)
	var silver:=Color("d4e6f4")
	var shade:=Color("717ea5b0")
	# A thin tether and distinct open lunar cradle, not a damage circle.
	draw_line(start,at,shade,2,true)
	draw_dashed_line(at,goal,Color("c3d6e885"),1.5,8,true)
	var cradle:=PackedVector2Array([at+Vector2(-13,-3),at+Vector2(-10,6),at+Vector2(0,13),at+Vector2(10,6),at+Vector2(13,-3)])
	draw_polyline(cradle,Color("1b1b31"),5,true)
	draw_polyline(cradle,silver,2,true)
	var diamond:=PackedVector2Array([goal+Vector2(0,-8),goal+Vector2(8,0),goal+Vector2(0,8),goal+Vector2(-8,0),goal+Vector2(0,-8)])
	draw_polyline(diamond,silver,1.5,true)
	if not quiet:
		draw_line(at+Vector2(-10,-8),at+Vector2(-16,-11),silver,2,true)
		draw_line(at+Vector2(10,-8),at+Vector2(16,-11),silver,2,true)

func _draw_address()->void:
	var site:Vector2=to_local(address.site)
	var foe:Vector2=to_local(address.foe)
	var silver:=Color("d4e6f4")
	draw_dashed_line(site,foe,Color("c3d6e885"),1.5,8,true)
	# Small kneeling reflection: an original translucent mantle, bowed
	# head and a grounded line, no misleading damage radius.
	var mantle:=PackedVector2Array([site+Vector2(-7,-12),site+Vector2(1,-13),site+Vector2(8,-5),site+Vector2(12,4),site+Vector2(-11,4)])
	draw_colored_polygon(mantle,Color("92a8c788"))
	draw_polyline(PackedVector2Array([site+Vector2(-7,-12),site+Vector2(1,-13),site+Vector2(8,-5),site+Vector2(12,4),site+Vector2(-11,4),site+Vector2(-7,-12)]),silver,1.5,true)
	draw_circle(site+Vector2(-9,-16),4.0,Color("d8e6eab0"))
	draw_line(site+Vector2(-16,7),site+Vector2(16,7),silver,1.5,true)
