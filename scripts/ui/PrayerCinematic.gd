extends Control
## Original non-blocking altar close-up. The owner supplies actual prayer
## session phase and, only when available, the genuine compiled artwork.
## A looping scene does not represent completion; reveal is cosmetic only.
const Ui:=preload("res://scripts/ui/Ui.gd")
const DESIGN:=Vector2(640,360)
const INK:=Color("0d0f1b")
const ROCK:=Color("242236")
const STONE:=Color("353044")
const BRASS:=Color("b38a62")
const AMBER:=Color("e5c17a")
const PAPER:=Color("efe7d8")
const ACTIVE:=["composing","checking","offered","upgrading"]
const FOCAL:=Vector2(320,149)
var ritual_phase:=""
var actual_texture:Texture2D
var reveal_token:=""
var motion_reduced:=false
var animation_active:=true
var _time:=0.0
var _reveal:=0.0
var _since_redraw:=0.0

static func fitted_rect(view:Vector2)->Rect2:
	var factor:=maxf(0.0,minf(view.x/DESIGN.x,view.y/DESIGN.y))
	var extent:=DESIGN*factor
	return Rect2((view-extent)*0.5,extent)

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents=true
	resized.connect(queue_redraw)
	visibility_changed.connect(_sync_animation)
	refresh_size()
	visible=ritual_phase in ACTIVE
	_sync_animation()

func refresh_size()->void:
	custom_minimum_size=Vector2(240,216 if Ui.large else 276)
	queue_redraw()

func set_phase(phase:String, texture:Texture2D=null, token:String="")->void:
	var actual:=phase if phase in ACTIVE else ""
	# A composition must never depict an old or fabricated candidate.
	var preview:Texture2D=texture if actual in ["checking","offered"] else null
	var next_token:=token if actual=="offered" and preview!=null else ""
	if ritual_phase==actual and actual_texture==preview and reveal_token==next_token:return
	var is_new_offer:=actual=="offered" and preview!=null and (ritual_phase!="offered" or next_token!=reveal_token)
	if actual!=ritual_phase:
		_time=0.0
		_reveal=0.0
	if is_new_offer:_reveal=0.0
	ritual_phase=actual
	actual_texture=preview
	reveal_token=next_token
	if motion_reduced:_reveal=1.0
	visible=ritual_phase in ACTIVE
	_sync_animation()
	queue_redraw()

func set_reduced_motion(value:bool)->void:
	motion_reduced=value
	if value:
		_time=0.0
		_reveal=1.0
	_sync_animation()
	queue_redraw()

func is_ritual_active()->bool:
	return ritual_phase in ACTIVE

func finish_reveal()->void:
	_reveal=1.0
	queue_redraw()

func set_animation_active(value:bool)->void:
	animation_active=value
	_sync_animation()

func _sync_animation()->void:
	set_process(animation_active and not motion_reduced and ritual_phase in ACTIVE and is_visible_in_tree())

func _process(delta:float)->void:
	if motion_reduced or not animation_active or not is_visible_in_tree() or ritual_phase not in ACTIVE:
		set_process(false)
		return
	_time=fmod(_time+delta,4096.0)
	if ritual_phase=="offered":_reveal=minf(1.0,_reveal+delta/1.35)
	_since_redraw+=delta
	if _since_redraw>=1.0/20.0:
		_since_redraw=fmod(_since_redraw,1.0/20.0)
		queue_redraw()

func _shape(points:Array,color:Color)->void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _diamond(p:Vector2,r:float,col:Color)->void:
	_shape([p+Vector2.UP*r,p+Vector2.RIGHT*r*0.68,p+Vector2.DOWN*r,p+Vector2.LEFT*r*0.68],col)

func _draw()->void:
	if ritual_phase not in ACTIVE or size.x<=0 or size.y<=0:return
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	var fit:=fitted_rect(size)
	draw_set_transform(fit.position,0,Vector2.ONE*fit.size.x/DESIGN.x)
	var t:=0.0 if motion_reduced else _time
	_chamber(t)
	_architecture(t)
	_altar(t)
	match ritual_phase:
		"composing":_pages(t)
		"checking":_candidate(t,false)
		"offered":_candidate(t,true)
		"upgrading":_blessings(t)
	_foreground(t)
	draw_set_transform(Vector2.ZERO)

func _chamber(t:float)->void:
	for i in 45:
		var y:=float(i)*8.0
		draw_rect(Rect2(0,y,640,8.5),Color("111323").lerp(Color("473347"),float(i)/44.0))
	# Wide, soft planes of eclipse light, with sparse drifting dust.
	for i in range(10,0,-1):
		draw_circle(FOCAL,67.0+float(i)*6.0,Color(BRASS,0.026))
	draw_circle(FOCAL,72,Color("d4a976"))
	draw_circle(FOCAL+Vector2(7,-7),69,Color("171626"))
	draw_arc(FOCAL,78,-PI*0.10,PI*0.90,64,Color(AMBER,0.63),1.5,true)
	var drift:=sin(t*0.15)*8.0
	_shape([Vector2(238+drift,0),Vector2(390+drift,0),Vector2(480,309),Vector2(154,309)],Color(AMBER,0.044))
	_shape([Vector2(282+drift,0),Vector2(361+drift,0),Vector2(400,294),Vector2(240,294)],Color(PAPER,0.052))
	for i in 21:
		var x:=64.0+fmod(float(i)*89.0,512.0)+sin(t*0.31+i)*6.0
		var y:=30.0+fmod(float(i)*47.0-t*3.0+4096.0,238.0)
		_diamond(Vector2(x,y),1.0+float(i%3)*0.45,Color(AMBER,0.20+0.07*sin(t*0.65+i)))

func _architecture(_t:float)->void:
	# Two nested gothic arches. Masonry uses fixed, intentionally large
	# seams and shadow planes; no noise over the actual candidate.
	for layer in 2:
		var inset:=float(layer)*38.0
		var width:=52.0-float(layer)*17.0
		var top:=Vector2(320,-50-inset*0.2)
		var left:=Vector2(110+inset,142)
		var right:=Vector2(530-inset,142)
		var outer:=PackedVector2Array([left+Vector2(-width,190),left+Vector2(-width,0),Vector2(150+inset*0.5,43),top,right+Vector2(-40-inset,-99),right+Vector2(width,0),right+Vector2(width,190)])
		draw_polyline(outer,INK if layer==0 else ROCK,width+12,true)
		draw_polyline(outer,ROCK if layer==0 else STONE,width,true)
		draw_polyline(outer,Color(BRASS,0.36 if layer==0 else 0.21),2,true)
	for x in [57.0,583.0]:
		var sign_x:=1.0 if x<320 else -1.0
		draw_rect(Rect2(x-18,96,36,246),Color("131522"))
		draw_rect(Rect2(x-18,96,11,246),ROCK)
		draw_rect(Rect2(x-25,101,50,12),STONE)
		draw_rect(Rect2(x-27,281,54,10),STONE)
		for y in range(126,280,31):
			draw_line(Vector2(x-17,y),Vector2(x+18,y),Color(BRASS,0.21),1)
		_shape([Vector2(x+sign_x*15,115),Vector2(x+sign_x*24,115),Vector2(x+sign_x*24,277),Vector2(x+sign_x*15,260)],Color("282538"))
	# Perspective floor: converging stone seams place the camera near altar.
	_shape([Vector2(0,268),Vector2(640,268),Vector2(640,360),Vector2(0,360)],INK)
	for x in [-260,-100,60,220,380,540,700,860]:
		draw_line(Vector2(320+(float(x)-320)*0.28,268),Vector2(x,360),STONE,1,true)
	for y in [280.0,302.0,333.0]:
		draw_line(Vector2(0,y),Vector2(640,y),STONE,1)

func _altar(t:float)->void:
	# Stone altar and an open illuminated vellum folio seen close-up.
	_shape([Vector2(173,303),Vector2(467,303),Vector2(517,350),Vector2(123,350)],ROCK)
	_shape([Vector2(185,270),Vector2(455,270),Vector2(481,311),Vector2(159,311)],STONE)
	_shape([Vector2(205,239),Vector2(435,239),Vector2(459,273),Vector2(181,273)],Color("62515b"))
	draw_rect(Rect2(194,272,252,31),Color("282436"))
	draw_line(Vector2(181,273),Vector2(459,273),BRASS,2)
	draw_line(Vector2(159,311),Vector2(481,311),Color(BRASS,0.56),2)
	_diamond(Vector2(320,287),11,Color(BRASS,0.85))
	_diamond(Vector2(320,287),5,ROCK)
	for side in [-1,1]:
		var x:=320.0+float(side)*103.0
		draw_rect(Rect2(x-6,205,12,43),Color("cab596"))
		draw_rect(Rect2(x-6,205,4,43),Color("806353"))
		draw_rect(Rect2(x-9,247,18,4),BRASS)
		var tip:=Vector2(x+sin(t*1.35+side)*2,194)
		for i in range(7,0,-1):
			draw_circle(tip,6.0+float(i)*3.0,Color(AMBER,0.025))
		_shape([tip+Vector2(0,-10),tip+Vector2(5,2),tip+Vector2(0,9),tip+Vector2(-5,2)],AMBER)
		_diamond(tip+Vector2(0,3),3,PAPER)
	_shape([Vector2(272,239),Vector2(300,229),Vector2(320,235),Vector2(340,229),Vector2(368,239),Vector2(372,255),Vector2(321,260),Vector2(268,255)],Color("201b24"))
	_shape([Vector2(273,238),Vector2(299,232),Vector2(318,237),Vector2(318,255),Vector2(299,250),Vector2(270,253)],Color("bba488"))
	_shape([Vector2(322,237),Vector2(341,232),Vector2(367,238),Vector2(370,253),Vector2(341,250),Vector2(322,255)],PAPER)
	for i in 3:
		draw_line(Vector2(278,240+i*4),Vector2(310,239+i*4),Color("745754"),1)
		draw_line(Vector2(330,239+i*4),Vector2(362,240+i*4),Color("745754"),1)

func _pages(t:float)->void:
	# Loose vellum floats in a sustained loop, not a series of completion steps.
	for i in 7:
		var phase:=float(i)*TAU/7.0+t*0.22
		var p:=FOCAL+Vector2(cos(phase)*102.0,sin(phase)*56.0+22.0)
		var lean:=sin(phase*1.4)*0.30
		var u:=Vector2.from_angle(lean)*9.0
		var v:=u.orthogonal()*1.5
		_shape([p-u-v,p+u-v,p+u+v,p-u+v],Color(PAPER,0.29+0.20*(sin(phase)+1.0)*0.5))
		draw_line(p-u*0.6,p+u*0.6,Color(BRASS,0.69),1,true)
	draw_arc(FOCAL,91,t*0.09,t*0.09+PI*0.61,38,Color(AMBER,0.49),1.7,true)
	draw_arc(FOCAL,98,-t*0.13+PI,-t*0.13+PI*1.55,38,Color(BRASS,0.54),1.4,true)

func _candidate(t:float,offered:bool)->void:
	# Checking may not expose artwork yet. In that case the altar stays
	# empty; the symmetric light geometry is not a silhouette or outcome.
	var halo:=92.0 if offered else 88.0
	draw_arc(FOCAL,halo,0,TAU,64,Color(AMBER,0.42),1.5,true)
	for i in 4:
		var v:=Vector2.from_angle(PI*0.25+float(i)*TAU/4)
		_diamond(FOCAL+v*(halo+5),4,AMBER)
	if actual_texture==null:return
	for i in 12:
		var angle:=float(i)*TAU/12.0
		var cycle:=0.55 if motion_reduced else fmod(t*0.52+float(i)/12.0,1.0)
		var distance:=lerpf(105.0,64.0,cycle)
		var point:=FOCAL+Vector2.from_angle(angle+sin(t*0.25)*0.08)*distance
		_diamond(point,2.0+1.5*sin(cycle*PI),Color(AMBER,0.12+0.38*sin(cycle*PI)))
	var extent:=actual_texture.get_size()
	if extent.x<=0 or extent.y<=0:return
	# Nearest art, centred at its real aspect. The cosmetic sweep never
	# obscures the result or changes when the offer can be accepted.
	var scale_factor:=minf(120.0/extent.x,120.0/extent.y)
	var entrance:=1.0 if motion_reduced or not offered else lerpf(0.86,1.0,smoothstep(0.0,0.5,_reveal))
	var dims:=(extent*scale_factor*entrance).floor()
	var drift:=0.0 if motion_reduced else sin(t*0.72)*2.0
	var center:=FOCAL+Vector2(0,drift)
	draw_circle(center,66,Color(INK,0.76))
	draw_texture_rect(actual_texture,Rect2((center-dims*0.5).floor(),dims),false)
	if offered and not motion_reduced and _reveal<1.0:
		var bloom:=smoothstep(0.0,0.45,_reveal)
		draw_arc(center,lerpf(68.0,112.0,bloom),0,TAU,64,Color(AMBER,0.40*(1.0-bloom)),2,true)
		var x:=center.x-93.0+186.0*_reveal
		var opacity:=0.15*sin(_reveal*PI)
		_shape([Vector2(x-22,69),Vector2(x+3,69),Vector2(x+35,229),Vector2(x+10,229)],Color(PAPER,opacity))

func _blessings(t:float)->void:
	# Three equal paper scrolls, not an alleged preview of the actual cards.
	for i in 3:
		var p:=FOCAL+Vector2((i-1)*52.0,12.0+sin(t*0.7+i)*2.0)
		_shape([p+Vector2(-16,-25),p+Vector2(16,-25),p+Vector2(16,25),p+Vector2(-16,25)],Color("bba488"))
		draw_line(p+Vector2(-12,-19),p+Vector2(12,-19),PAPER,2)
		_diamond(p,7,BRASS)
		draw_arc(p,26,0,TAU,32,Color(AMBER,0.38),1,true)

func _foreground(t:float)->void:
	# Broad vignette and dark hanging pillars, not a dim layer over UI.
	for i in 13:
		var a:=0.055*float(13-i)/13.0
		draw_rect(Rect2(i*7,0,8,360),Color(INK,a))
		draw_rect(Rect2(632-i*7,0,8,360),Color(INK,a))
	for side in [-1,1]:
		var x:=0.0 if side<0 else 640.0
		var d:=float(-side)
		_shape([Vector2(x,0),Vector2(x+d*48,0),Vector2(x+d*(30+sin(t*0.16)*2),230),Vector2(x+d*72,360),Vector2(x,360)],Color(INK,0.80))
	draw_rect(Rect2(0,0,640,360),Color(BRASS,0.52),false,2)
