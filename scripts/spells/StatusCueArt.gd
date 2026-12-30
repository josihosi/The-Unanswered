extends RefCounted
## Compact, original pixel-scale recipient marks. Read-only geometry:
## the view supplies actual paid status recipients and displacement facts.
## Never used for targeting, collisions, damage, duration, or rewards.
const INK:=Color("171b35")
const ALLEGIANCE:=Color("83f8d5")
const ALLEGIANCE_RIVET:=Color("ffcf75")
const FLIGHT:=Color("ffac73")
const FROST:=Color("a5ddff")
const FORCE:=Color("fff0bc")
const PULL:=Color("d4b8ff")

static func path(points:Array,center:Vector2,color:Color,width:float)->Dictionary:
	var shifted:=PackedVector2Array()
	for p in points:shifted.append(center+Vector2(p))
	return {"kind":"line","points":shifted,"color":color,"width":width}
static func shape(points:Array,center:Vector2,color:Color)->Dictionary:
	var shifted:=PackedVector2Array()
	for p in points:shifted.append(center+Vector2(p))
	return {"kind":"shape","points":shifted,"color":color}
static func stroke(points:Array,center:Vector2,color:Color,width:=2.5)->Array:
	return [path(points,center,INK,width+3.0),path(points,center,color,width)]

# Distinct locations and geometry: right shoulder shield, left shoulder
# split flight pennant, lower-left hourglass. No color-only encodings, HUD
# boxes, countdowns, or overlapping text/health-bar labels.
static func persistent(kind:String,at:Vector2,radius:float,bearing:Vector2,tick:int,reduced:bool)->Array:
	var r:=clampf(radius,10.0,28.0)
	var out:Array=[]
	match kind:
		"charm":
			var c:=at+Vector2(r+10,-r-6)
			out.append(shape([Vector2(-8,-8),Vector2(8,-8),Vector2(8,3),Vector2(0,10),Vector2(-8,3)],c,ALLEGIANCE))
			out.append(path([Vector2(-4,0),Vector2(-1,4),Vector2(5,-3)],c,INK,2.5))
			out.append(path([Vector2(-4,-6),Vector2(4,-6)],c,ALLEGIANCE_RIVET,2.0))
			# Short base brackets match allied-helper feet without claiming
			# an enlarged hitbox or full circular halo.
			for side in [-1,1]:
				var foot:=at+Vector2(side*(r-5.0),r+7.0)
				out.append_array(stroke([Vector2(-side*4,0),Vector2(side*3,0),Vector2(side*3,-4)],foot,ALLEGIANCE,2.0))
		"fear","panic":
			var c:=at+Vector2(-r-10,-r-6)
			# Two swept, separated feathers read as flight rather than
			# a lightning bolt, question mark, generic ring or push arrow.
			out.append(shape([Vector2(-10,-6),Vector2(-2,-3),Vector2(-1,8),Vector2(-5,3),Vector2(-10,1)],c,FLIGHT))
			out.append(shape([Vector2(10,-6),Vector2(2,-3),Vector2(1,8),Vector2(5,3),Vector2(10,1)],c,FLIGHT))
			out.append(path([Vector2(-7,-3),Vector2(-3,1)],c,FORCE,1.5))
			out.append(path([Vector2(7,-3),Vector2(3,1)],c,FORCE,1.5))
			# A subtle, directional flutter behind the actual flee order.
			# Zero native heading gets no invented motion vector.
			if not bearing.is_zero_approx():
				var dir:=bearing.normalized()
				var across:=dir.orthogonal()
				var phase:=0.0 if reduced else float(tick%8)*0.45
				for side in [-1,1]:
					var tail:Vector2=at-dir*(r+5.0+phase)+across*side*7.0
					out.append_array(stroke([Vector2.ZERO,dir*7.0-across*side*3.0],tail,FLIGHT,2.0))
		"slow":
			var c:=at+Vector2(-r-8,r+10)
			# An hourglass denotes slowed movement, not remaining time:
			# the two sand/ice triangles remain constant in both modes.
			out.append(shape([Vector2(-7,-8),Vector2(7,-8),Vector2(5,-4),Vector2(1,0),Vector2(5,4),Vector2(7,8),Vector2(-7,8),Vector2(-5,4),Vector2(-1,0),Vector2(-5,-4)],c,FROST))
			out.append(shape([Vector2(-4,-5),Vector2(4,-5),Vector2(0,-1)],c,INK))
			out.append(shape([Vector2(-4,5),Vector2(4,5),Vector2(0,1)],c,INK))
			out.append(path([Vector2(-7,-8),Vector2(7,-8)],c,Color.WHITE,1.5))
			out.append(path([Vector2(-7,8),Vector2(7,8)],c,Color.WHITE,1.5))
	return out

# Actual origin -> paid displacement end only. The short chevrons are
# force marks (not new hit areas); color and shape are distinct from the
# persistent flight feathers. No mark without actual committed movement.
static func force(kind:String,origin:Vector2,at:Vector2,life:float,reduced:bool)->Array:
	if origin.distance_squared_to(at)<0.01:return []
	var dir:=origin.direction_to(at)
	var across:=dir.orthogonal()
	var opacity:=0.85 if reduced else clampf(life,0.28,1.0)
	var color:=Color(FORCE if kind=="push" else PULL,opacity)
	var out:Array=[]
	out.append(path([origin-at,Vector2.ZERO],at,Color(INK,opacity*0.8),5.0))
	out.append(path([origin-at,Vector2.ZERO],at,Color(color,opacity*0.65),2.0))
	for i in 2:
		var tip:=dir*(11.0+float(i)*12.0)
		var edge:=[tip-dir*8.0-across*7.0,tip,tip-dir*8.0+across*7.0]
		out.append(path(edge,at,Color(INK,opacity),6.0))
		out.append(path(edge,at,color,3.0))
	return out

static func paint(layer:Node2D,commands:Array)->void:
	for item in commands:
		if item.kind=="shape":
			layer.draw_colored_polygon(item.points,item.color)
			var outline:PackedVector2Array=item.points.duplicate()
			outline.append(outline[0])
			layer.draw_polyline(outline,INK,2.5)
		else:layer.draw_polyline(item.points,item.color,item.width)
