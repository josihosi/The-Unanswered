extends Control
## Original small indeterminate ritual glyph while the real PrayerSession
## is composing, checking, or preparing earned upgrades. Phase text and
## requests are owned by the prayer UI; no simulated progress/delivery.
const Ui:=preload("res://scripts/ui/Ui.gd")
const DESIGN:=Vector2(180,120)
const ACTIVE:=["composing","checking","upgrading"]
const RIM:=Color("887691")
const MUTED_GOLD:=Color("b38b63")
var ritual_phase:=""
var motion_reduced:=false
var _time:=0.0
var _since_redraw:=0.0

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(180,120) if Ui.large else Vector2(144,96)
	resized.connect(queue_redraw)
	visibility_changed.connect(_sync_animation)
	visible=is_ritual_active()
	_sync_animation()

func is_ritual_active()->bool:
	return ritual_phase in ACTIVE

func set_phase(phase:String)->void:
	var actual:=phase if phase in ACTIVE else ""
	if actual==ritual_phase:return
	ritual_phase=actual
	_time=0.0
	visible=is_ritual_active()
	_sync_animation()
	queue_redraw()

func set_reduced_motion(value:bool)->void:
	motion_reduced=value
	if value:_time=0.0
	_sync_animation()
	queue_redraw()

func refresh_size()->void:
	custom_minimum_size=Vector2(180,120) if Ui.large else Vector2(144,96)
	queue_redraw()

func _sync_animation()->void:
	set_process(is_ritual_active() and not motion_reduced and is_visible_in_tree())

func _process(delta:float)->void:
	if not is_ritual_active() or motion_reduced or not is_visible_in_tree():
		set_process(false)
		return
	_time=fmod(_time+delta,4096.0)
	_since_redraw+=delta
	if _since_redraw<1.0/20.0:return
	_since_redraw=fmod(_since_redraw,1.0/20.0)
	queue_redraw()

func _polygon(points:Array,col:Color)->void:
	draw_colored_polygon(PackedVector2Array(points),col)

func _diamond(at:Vector2,r:float,col:Color)->void:
	_polygon([at+Vector2.UP*r,at+Vector2.RIGHT*r*0.66,at+Vector2.DOWN*r,at+Vector2.LEFT*r*0.66],col)

func _draw()->void:
	if not is_ritual_active() or size.x<=0 or size.y<=0:return
	var factor:=minf(size.x/DESIGN.x,size.y/DESIGN.y)
	draw_set_transform((size-DESIGN*factor)*0.5,0,Vector2.ONE*factor)
	var at:=Vector2(90,60)
	var t:=0.0 if motion_reduced else _time
	# Closed ornamental frame is not a completion meter. Its four fixed
	# cardinal accents and very slow glow are constant in every phase.
	draw_circle(at,41,Color(Ui.RAISED,0.67))
	draw_arc(at,40,0,TAU,64,Color(RIM,0.60),1.2,true)
	for j in 4:
		var axis:=Vector2.from_angle(PI/4+TAU*j/4)
		_diamond(at+axis*46,3.8,Color(Ui.GOLD,0.70))
		var a:=at+axis*53
		draw_line(a,a+axis*3,Color(Ui.LAVENDER,0.42),1,true)
	match ritual_phase:
		"composing":_compose(at,t)
		"checking":_check(at,t)
		"upgrading":_upgrade(at,t)
	# Slow floating motes, continuous and never keyed to elapsed completion.
	for i in 5:
		var a:=float(i)*TAU/5.0+t*0.13
		var point:=at+Vector2.from_angle(a)*Vector2(64,28)
		_diamond(point,1.5+float(i%2),Color(Ui.GOLD,0.34+0.12*sin(t*0.9+float(i))))
	draw_set_transform(Vector2.ZERO)

func _compose(at:Vector2,t:float)->void:
	# Open parchment and orbiting ink feather; no semantic spell depicted.
	_polygon([at+Vector2(-24,-8),at+Vector2(-7,-12),at+Vector2(0,-6),at+Vector2(7,-12),at+Vector2(24,-8),at+Vector2(24,16),at+Vector2(8,13),at+Vector2(0,20),at+Vector2(-8,13),at+Vector2(-24,16)],Color("101423"))
	_polygon([at+Vector2(-22,-7),at+Vector2(-7,-10),at+Vector2(-1,-5),at+Vector2(-1,15),at+Vector2(-8,10),at+Vector2(-22,13)],Color("bba488"))
	_polygon([at+Vector2(1,-5),at+Vector2(7,-10),at+Vector2(22,-7),at+Vector2(22,13),at+Vector2(8,10),at+Vector2(1,15)],Ui.PALE)
	for i in 3:
		draw_line(at+Vector2(-18,-3+i*5),at+Vector2(-7,-5+i*5),Color("765d59"),1)
		draw_line(at+Vector2(7,-5+i*5),at+Vector2(18,-3+i*5),Color("765d59"),1)
	var f:=at+Vector2(10.0+sin(t*0.6)*6.0,-20.0+sin(t*0.8)*3.0)
	_polygon([f+Vector2(-4,8),f+Vector2(-9,-1),f+Vector2(-3,-8),f+Vector2(13,-15),f+Vector2(8,-5),f+Vector2(1,3)],Ui.LAVENDER)
	draw_line(f+Vector2(-9,12),f+Vector2(8,-9),Ui.GOLD,1.5,true)

func _check(at:Vector2,t:float)->void:
	# Balanced scales = measured verification, not a fabricated checkmark.
	draw_line(at+Vector2(0,-25),at+Vector2(0,23),MUTED_GOLD,3,true)
	draw_line(at+Vector2(-12,23),at+Vector2(12,23),Ui.GOLD,2,true)
	var tilt:=0.0 if motion_reduced else sin(t*0.75)*2.5
	var a:=at+Vector2(-23,-10+tilt)
	var b:=at+Vector2(23,-10-tilt)
	draw_line(a,b,Ui.PALE,3,true)
	for p in [a,b]:
		draw_line(p,p+Vector2(-10,18),RIM,1.4,true)
		draw_line(p,p+Vector2(10,18),RIM,1.4,true)
		_polygon([p+Vector2(-12,17),p+Vector2(12,17),p+Vector2(7,23),p+Vector2(-7,23)],Ui.GOLD)
	_diamond(at+Vector2(0,-24),5.0,Ui.LAVENDER)

func _upgrade(at:Vector2,t:float)->void:
	# Three abstract prisms indicate a prepared choice of blessings. They
	# are all equal and never fill/select prematurely.
	for i in 3:
		var p:=at+Vector2((i-1)*23.0,3.0)
		draw_arc(p,10,0,TAU,24,Color(RIM,0.75),1.3,true)
		_diamond(p,9,Ui.LAVENDER if i!=1 else Ui.GOLD)
		_diamond(p+Vector2(-2,-3),4,Ui.PALE)
	var glow:=0.5+0.1*sin(t*0.65)
	draw_arc(at,30,-PI*0.85,-PI*0.15,32,Color(Ui.GOLD,glow),1.6,true)
