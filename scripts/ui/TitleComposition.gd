extends Control
## Original native, layered moonlit-cloister composition. Art only: put it
## beneath the title/selection controls, with a transparent UI surface.
## Static canvas is cached; only the small atmospheric overlay redraws.
const Ui:=preload("res://scripts/ui/Ui.gd")
const DESIGN:=Vector2(1280,720)
const MOON:=Vector2(1005,217)
const ALTAR:=Vector2(998,535)
const INK:=Color("0e101c")
const DARK:=Color("141927")
const STONE:=Color("252637")
const DUST:=Color("797280")
const BRASS:=Color("b68a62")
const MOONLIGHT:=Color("ecd1a0")
const DEEP_TEAL:=Color("25353c")
var emphasis:=1.0
var motion_reduced:=false
var animation_active:=true
var _time:=0.0
var _since_redraw:=0.0
var _atmosphere:Atmosphere

static func fitted_rect(view:Vector2)->Rect2:
	var factor:=maxf(view.x/DESIGN.x,view.y/DESIGN.y)
	var extent:=DESIGN*maxf(0.0,factor)
	return Rect2((view-extent)*0.5,extent)

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	_atmosphere=Atmosphere.new()
	_atmosphere.name="LivingAtmosphere"
	_atmosphere.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_atmosphere)
	_atmosphere.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_refresh_size)
	visibility_changed.connect(_sync_animation)
	_sync_animation()
	_refresh_size()

func set_emphasis(value:float)->void:
	var v:=clampf(value,0.0,1.0)
	if is_equal_approx(v,emphasis):return
	emphasis=v
	queue_redraw()
	if is_instance_valid(_atmosphere):
		_atmosphere.emphasis=v
		_atmosphere.queue_redraw()

func set_reduced_motion(value:bool)->void:
	if motion_reduced==value:return
	motion_reduced=value
	if value:_time=0.0
	_sync_animation()
	_refresh_size()

# Explicit owner hook for CanvasLayer routes that don't reliably emit a
# CanvasItem visibility signal when a parent layer is hidden.
func set_animation_active(value:bool)->void:
	animation_active=value
	_sync_animation()

func _sync_animation()->void:
	set_process(animation_active and not motion_reduced and is_visible_in_tree())
	if is_instance_valid(_atmosphere):
		_atmosphere.elapsed=0.0 if motion_reduced else _time
		_atmosphere.queue_redraw()

func _refresh_size()->void:
	queue_redraw()
	if is_instance_valid(_atmosphere):
		_atmosphere.emphasis=emphasis
		_atmosphere.elapsed=0.0 if motion_reduced else _time
		_atmosphere.queue_redraw()

func _process(delta:float)->void:
	if motion_reduced or not animation_active or not is_visible_in_tree():
		set_process(false)
		return
	_time=fmod(_time+delta,4096.0)
	_since_redraw+=delta
	if _since_redraw<1.0/24.0:return
	_since_redraw=fmod(_since_redraw,1.0/24.0)
	if is_instance_valid(_atmosphere):
		_atmosphere.elapsed=_time
		_atmosphere.queue_redraw()

func _shape(points:Array,color:Color)->void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _ridge(points:Array,color:Color)->void:
	var contour:=points.duplicate()
	contour.append(Vector2(1280,720))
	contour.append(Vector2(0,720))
	_shape(contour,color)

func _diamond(at:Vector2,r:float,color:Color)->void:
	_shape([at+Vector2.UP*r,at+Vector2.RIGHT*r*0.68,at+Vector2.DOWN*r,at+Vector2.LEFT*r*0.68],color)

func _draw()->void:
	if size.x<=0 or size.y<=0:return
	var fit:=fitted_rect(size)
	draw_set_transform(fit.position,0,Vector2.ONE*fit.size.x/DESIGN.x)
	_sky()
	_landscape()
	_arch()
	_court()
	_pilgrim()
	_foreground()
	# Deep ink falls gradually across the quiet left-side affordance area.
	# This is a static screen-space wash, not a second black UI panel.
	for i in 48:
		var x:=float(i)*16.0
		var strength:=0.68*pow(1.0-float(i)/48.0,1.6)
		draw_rect(Rect2(x,0,16.5,720),Color(Ui.VOID,strength))
	if emphasis<1.0:
		draw_rect(Rect2(Vector2.ZERO,DESIGN),Color(Ui.BG,(1.0-emphasis)*0.88))
	draw_set_transform(Vector2.ZERO)

func _sky()->void:
	# Hand-authored dusk gradient, no texture download, no scene RNG.
	for i in 90:
		var t:=float(i)/89.0
		var color:=Color("101321").lerp(Color("392c42"),pow(t,1.25))
		draw_rect(Rect2(0,i*8,1280,8),color)
	for i in range(14,-1,-1):
		var radius:=174.0+float(i)*5.5
		draw_circle(MOON,radius,Color(BRASS,0.025))
	var rng:=RandomNumberGenerator.new()
	rng.seed=160329
	for i in 76:
		var p:=Vector2(rng.randi_range(95,1240),rng.randi_range(15,382))
		if p.distance_to(MOON)<150:continue
		var a:=rng.randf_range(0.20,0.60)*(0.50 if p.x<535 else 1.0)
		var r:=float(rng.randi_range(1,2))
		if i%13==0 and p.x>620:
			_diamond(p,3.8,Color(MOONLIGHT,a))
		else:draw_rect(Rect2(p,Vector2.ONE*r),Color(MOONLIGHT,a))
	# Lunar eclipse: an authored gold crescent with a dark occluding disk.
	draw_circle(MOON,142,Color("d8b27f"))
	draw_circle(MOON+Vector2(13,-8),135,Color("1a1b2b"))
	draw_arc(MOON+Vector2(13,-8),135,0.15,3.0,88,Color("473a49"),1.5,true)
	draw_arc(MOON,143,0.42,3.48,88,Color(MOONLIGHT,0.7),2,true)
	draw_arc(MOON,154,2.25,4.0,64,Color(BRASS,0.34),1,true)
	draw_arc(MOON,161,-0.36,0.69,48,Color(MOONLIGHT,0.25),1,true)
	for j in 9:
		var axis:=Vector2.from_angle(2.42+float(j)*0.105)
		var at:=MOON+axis*(166.0+float(j%3)*3.0)
		draw_line(at,at+axis*(5.0+float(j%2)*3.0),Color(MOONLIGHT,0.30),1.0,true)
	# Faint angled moonlight, entirely behind the actors and UI.
	_shape([MOON+Vector2(-36,82),MOON+Vector2(-7,106),Vector2(942,555),Vector2(800,555)],Color(MOONLIGHT,0.022))
	_shape([MOON+Vector2(18,103),MOON+Vector2(55,81),Vector2(1185,555),Vector2(1088,555)],Color(MOONLIGHT,0.018))
	# Faint static cloud bands behind the courtyard walls.
	_shape([Vector2(450,312),Vector2(590,291),Vector2(725,307),Vector2(829,292),Vector2(1045,308),Vector2(1200,289),Vector2(1280,300),Vector2(1280,317),Vector2(1100,327),Vector2(875,318),Vector2(695,332),Vector2(490,328)],Color(Color("695064"),0.12))
	_shape([Vector2(660,119),Vector2(802,106),Vector2(900,115),Vector2(970,107),Vector2(1120,119),Vector2(1280,112),Vector2(1280,128),Vector2(1100,138),Vector2(855,125),Vector2(707,136)],Color(Color("66516a"),0.10))

func _landscape()->void:
	_ridge([Vector2(0,410),Vector2(110,380),Vector2(233,427),Vector2(350,363),Vector2(460,426),Vector2(551,396),Vector2(630,334),Vector2(718,393),Vector2(796,360),Vector2(894,420),Vector2(990,343),Vector2(1101,403),Vector2(1197,346),Vector2(1280,402)],Color("303047"))
	_ridge([Vector2(0,483),Vector2(98,442),Vector2(196,469),Vector2(320,421),Vector2(440,474),Vector2(534,423),Vector2(620,469),Vector2(698,417),Vector2(785,484),Vector2(889,435),Vector2(1014,469),Vector2(1111,426),Vector2(1280,473)],Color("252b3b"))
	_ridge([Vector2(0,512),Vector2(121,500),Vector2(266,516),Vector2(430,470),Vector2(535,510),Vector2(680,476),Vector2(810,507),Vector2(913,472),Vector2(1070,513),Vector2(1178,473),Vector2(1280,506)],Color("1b2631"))
	# Distant ruined spires and crenellations silhouetted on the horizon.
	for at in [Vector2(585,472),Vector2(650,458),Vector2(1250,470),Vector2(1173,486)]:
		_shape([at+Vector2(-16,0),at+Vector2(-16,-52),at+Vector2(-10,-52),at+Vector2(-10,-65),at+Vector2(-3,-65),at+Vector2(0,-95),at+Vector2(4,-63),at+Vector2(12,-63),at+Vector2(12,-44),at+Vector2(17,-44),at+Vector2(17,0)],Color("19212b"))
		draw_rect(Rect2(at+Vector2(-3,-48),Vector2(6,17)),Color("393344"))
	draw_rect(Rect2(0,515,1280,205),DARK)

func _arch()->void:
	# A ruined colonnade framing the moon. Right-hand composition leaves a
	# deep quiet area at left for the title/menu; no functional obstacles.
	var center:=Vector2(998,410)
	var dark_stone:=Color("171a28")
	draw_arc(center+Vector2(7,8),210,-PI,0,100,Color("111421"),32,true)
	draw_arc(center,204,-PI,0,100,dark_stone,23,true)
	draw_arc(center,194,-PI,0,100,Color("34303f"),2,true)
	draw_arc(center,214,-PI,0,100,Color("44394b"),2,true)
	# Uneven masonry divisions interrupt the arch without neon outlines.
	for i in 13:
		var a:float=-PI+PI*float(i)/12.0
		var axis:=Vector2.from_angle(a)
		draw_line(center+axis*194,center+axis*214,Color("0f1521"),3,true)
	# An intentional broken upper portion and irregular caps.
	_shape([Vector2(900,228),Vector2(902,205),Vector2(915,201),Vector2(919,225)],DARK)
	_shape([Vector2(1025,202),Vector2(1039,196),Vector2(1044,219),Vector2(1030,224)],DARK)
	for x in [788.0,1203.0]:
		draw_rect(Rect2(x-24,409,48,154),INK)
		draw_rect(Rect2(x-19,415,36,140),STONE)
		draw_rect(Rect2(x-19,415,7,140),Color("333143"))
		draw_rect(Rect2(x+10,416,7,140),Color("161d2a"))
		for y in range(434,553,32):
			draw_line(Vector2(x-18,y),Vector2(x+16,y),Color("151925"),2)
			draw_line(Vector2(x-13,y+1),Vector2(x+7,y+1),Color("3b3445"),1)
		draw_rect(Rect2(x-31,400,62,20),INK)
		draw_rect(Rect2(x-28,402,56,4),Color("44394a"))
		draw_rect(Rect2(x-35,551,70,15),INK)
		draw_line(Vector2(x-32,553),Vector2(x+32,553),Color("56414b"),2)
	# Hanging ivy silhouettes; tiny warmed leaves on stable deterministic paths.
	for root in [Vector2(802,421),Vector2(1185,426),Vector2(871,282)]:
		var pts:=PackedVector2Array([root,root+Vector2(-5,17),root+Vector2(4,36),root+Vector2(-4,54),root+Vector2(3,68)])
		draw_polyline(pts,Color("283d3e"),2)
		for j in 4:
			var p:Vector2=root+Vector2(-4 if j%2==0 else 6,12+j*15)
			_shape([p+Vector2(-8,0),p+Vector2(-1,-5),p+Vector2(7,0),p+Vector2(0,4)],Color("38484a"))

func _court()->void:
	# Perspective paving, broad stone tiers and an ornamental altar.
	_shape([Vector2(588,720),Vector2(856,520),Vector2(1117,520),Vector2(1280,680),Vector2(1280,720)],Color("222837"))
	for i in 5:
		var y:=550.0+float(i)*31.0
		var half:=125.0+float(i)*38.0
		draw_line(Vector2(ALTAR.x-half,y),Vector2(ALTAR.x+half,y),Color("141a26"),3)
		draw_line(Vector2(ALTAR.x-half,y+2),Vector2(ALTAR.x+half,y+2),Color("3a3442"),1)
	for i in range(-2,3):
		draw_line(Vector2(ALTAR.x+float(i)*36.0,528),Vector2(ALTAR.x+float(i)*124.0,720),Color("131a25"),2)
	for i in 3:
		var y:=600.0-float(i)*15.0
		var w:=160.0-float(i)*20.0
		_shape([Vector2(ALTAR.x-w,y),Vector2(ALTAR.x+w,y),Vector2(ALTAR.x+w+12,y+10),Vector2(ALTAR.x-w-12,y+10)],Color("343142"))
		_shape([Vector2(ALTAR.x-w-12,y+10),Vector2(ALTAR.x+w+12,y+10),Vector2(ALTAR.x+w+12,y+17),Vector2(ALTAR.x-w-12,y+17)],Color("141b2a"))
		draw_line(Vector2(ALTAR.x-w+2,y),Vector2(ALTAR.x+w-2,y),Color("625062"),1)
	# Plinth feet / upright altar face / gently worn gold edges.
	_shape([Vector2(924,523),Vector2(1072,523),Vector2(1060,574),Vector2(936,574)],INK)
	draw_rect(Rect2(939,532,118,36),Color("363242"))
	draw_rect(Rect2(947,538,102,25),Color("292a38"))
	draw_rect(Rect2(947,538,102,25),Color("725749"),false,1)
	draw_line(Vector2(940,534),Vector2(1056,534),Color("897050"),2)
	_diamond(Vector2(998,550),12,Color("6d5a56"))
	draw_circle(Vector2(998,550),6,BRASS)
	draw_circle(Vector2(1002,548),5,Color("34303e"))
	_shape([Vector2(925,510),Vector2(1069,510),Vector2(1086,524),Vector2(910,524)],Color("72605b"))
	_shape([Vector2(910,524),Vector2(1086,524),Vector2(1080,533),Vector2(916,533)],Color("423a43"))
	draw_line(Vector2(923,514),Vector2(1070,514),Color(BRASS,0.82),2)
	# Open manuscript: two parchment leaves, dark spine, and a brass clasp.
	_shape([Vector2(956,503),Vector2(977,497),Vector2(999,502),Vector2(1020,497),Vector2(1041,503),Vector2(1047,515),Vector2(1022,514),Vector2(998,520),Vector2(974,514),Vector2(950,515)],INK)
	_shape([Vector2(958,504),Vector2(978,499),Vector2(997,504),Vector2(997,515),Vector2(975,510),Vector2(954,512)],Color("bd9f7d"))
	_shape([Vector2(999,504),Vector2(1021,499),Vector2(1039,504),Vector2(1043,512),Vector2(1022,510),Vector2(999,515)],MOONLIGHT)
	draw_line(Vector2(998,505),Vector2(998,516),Color("74594e"),2)
	for side in [-1,1]:
		for i in 2:
			var at:=Vector2(998+float(side)*9,505+float(i)*3)
			draw_line(at,at+Vector2(float(side)*17,-2),Color("7d6455"),1)
	# Warm low lanterns and candle clusters: actual wax / wick silhouettes.
	for x in [882.0,1115.0]:
		draw_rect(Rect2(x-9,537,18,6),Color("5e4d4b"))
		draw_rect(Rect2(x-6,526,12,11),Color("9b7557"))
		draw_rect(Rect2(x-4,524,8,2),MOONLIGHT)
		draw_line(Vector2(x,523),Vector2(x,519),INK,1)
		for r in [19.0,13.0,8.0]:
			draw_circle(Vector2(x,516),r,Color(BRASS,0.055))
		_shape([Vector2(x,509),Vector2(x-3,516),Vector2(x,520),Vector2(x+3,516)],MOONLIGHT)

func _pilgrim()->void:
	# Quiet lone pilgrim in silhouette, looking toward the altar. Clothing
	# echoes the actual 16px avatars' ivory hood and pale teal stitching.
	var o:=Vector2(790,622)
	_shape([o+Vector2(-28,11),o+Vector2(-15,-21),o+Vector2(-12,-44),o+Vector2(-5,-66),o+Vector2(5,-73),o+Vector2(17,-61),o+Vector2(20,-43),o+Vector2(13,-32),o+Vector2(22,-12),o+Vector2(38,18),o+Vector2(5,23),o+Vector2(-10,16)],INK)
	_shape([o+Vector2(-12,-44),o+Vector2(-8,-62),o+Vector2(5,-70),o+Vector2(16,-59),o+Vector2(17,-46),o+Vector2(8,-38),o+Vector2(-5,-41)],Color("71645d"))
	_shape([o+Vector2(6,-60),o+Vector2(14,-54),o+Vector2(12,-43),o+Vector2(6,-40),o+Vector2(1,-47)],Color("292937"))
	draw_line(o+Vector2(-9,-42),o+Vector2(11,-38),MOONLIGHT,2)
	draw_line(o+Vector2(-11,-31),o+Vector2(-16,9),Color("5f7370"),3)
	draw_line(o+Vector2(12,-31),o+Vector2(22,-11),Color("3c4c51"),2)
	_shape([o+Vector2(9,-27),o+Vector2(26,-29),o+Vector2(33,-23),o+Vector2(18,-16)],Color("353b43"))
	draw_line(o+Vector2(28,-26),o+Vector2(34,-23),Color("b79a72"),3)
	draw_line(o+Vector2(-18,10),o+Vector2(7,18),Color("706052"),2)
	draw_rect(Rect2(o+Vector2(-16,18),Vector2(11,9)),INK)
	draw_rect(Rect2(o+Vector2(11,17),Vector2(12,10)),INK)

func _foreground()->void:
	_shape([Vector2(0,678),Vector2(103,668),Vector2(230,693),Vector2(386,671),Vector2(501,692),Vector2(620,681),Vector2(710,703),Vector2(720,720),Vector2(0,720)],Color("101722"))
	_shape([Vector2(1280,601),Vector2(1241,617),Vector2(1210,646),Vector2(1173,652),Vector2(1129,691),Vector2(1068,702),Vector2(1090,720),Vector2(1280,720)],Color("111722"))
	for at in [Vector2(605,690),Vector2(704,704),Vector2(1194,680),Vector2(1240,653),Vector2(1180,704)]:
		for i in 3:
			draw_line(at,at+Vector2(-11.0+float(i)*10.0,-17.0-float(i%2)*8.0),DEEP_TEAL,3.0)
		draw_line(at+Vector2(-7,-8),at+Vector2(-14,-12),Color("3c4a4b"),2)
	# A handful of still flecks and small embers are present even without
	# animation. They remain low-contrast outside any UI controls.
	for at in [Vector2(925,474),Vector2(1092,466),Vector2(884,460),Vector2(1150,531),Vector2(956,458)]:
		_diamond(at,2.5,Color(BRASS,0.65))

class Atmosphere extends Control:
	var elapsed:=0.0
	var emphasis:=1.0
	func _draw()->void:
		if size.x<=0 or size.y<=0:return
		var factor:=maxf(size.x/DESIGN.x,size.y/DESIGN.y)
		draw_set_transform((size-DESIGN*factor)*0.5,0,Vector2.ONE*factor)
		var t:=elapsed
		# Slow orbiting glints and a small restrained halo (no flashing).
		var alpha:=0.18+0.07*sin(t*0.55)
		for j in 3:
			var angle:=t*0.14+float(j)*TAU/3.0+0.24
			var axis:=Vector2.from_angle(angle)
			var at:=MOON+axis*(165.0+float(j%2)*8.0)
			draw_line(at-axis*3,at+axis*3,Color(MOONLIGHT,alpha*emphasis),1.5,true)
			draw_arc(MOON,165.0+float(j%2)*8.0,angle-0.18,angle+0.18,24,Color(BRASS,alpha*0.75*emphasis),1.3,true)
		# Embers rise from the altar, not across the left title-button area.
		for i in 21:
			var h:=fposmod(float(i)*37.0+t*(8.0+float(i%3)*1.5),158.0)
			var p:=Vector2(ALTAR.x+sin(float(i)*2.399+t*0.16)*float(42+i%5*19),548.0-h)
			var fade:=sin(h/158.0*PI)*emphasis*(0.25+float(i%4)*0.09)
			draw_rect(Rect2(p.round(),Vector2.ONE*(2.0 if i%4==0 else 1.0)),Color(MOONLIGHT,fade))
		for x in [882.0,1115.0]:
			var drift:=sin(t*1.35+x)*0.8
			var at:=Vector2(x+drift,516.0)
			draw_colored_polygon(PackedVector2Array([at+Vector2(0,-5),at+Vector2(2,2),at+Vector2(0,3),at+Vector2(-2,2)]),Color(MOONLIGHT,0.80*emphasis))
		draw_set_transform(Vector2.ZERO)
