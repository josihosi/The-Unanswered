extends RefCounted
## World-space aim is sampled at cast. Aimed flight chooses one landing
## site. It never sweeps through bystanders while above the arena floor.
const Motion := preload("res://scripts/spells/SpellMotion.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const FLIGHTS := ["lob","fall","rise"]
const SPACING := 44.0
const REACH := 480.0
const ALTITUDE := 120.0
const AXIAL := ["between_hero_and_nearest","beyond_nearest"]

static func focus(world) -> Vector2:
	var target: Vector2 = world.focus
	if not target.is_finite(): target = world.caster+world.aim*180
	var point: Vector2 = world.caster+(target-world.caster).limit_length(REACH)
	return safe(point)

static func safe(p: Vector2) -> Vector2:
	var room := World.ARENA.grow(-5)
	return Motion.quantize(p.clamp(room.position,room.end))

# A snapshot of one target and one origin. Shorten both arms equally
# near an edge. Clamping a single endpoint changes the line's center.
static func axial(engine, origin: Vector2, b: Dictionary) -> Dictionary:
	var picks: Array = engine.world.pick(origin,REACH,1)
	if picks.is_empty(): return {}
	var foe: Vector2 = engine.pos(picks[0])
	var distance := origin.distance_to(foe)
	if distance<1: return {}
	var axis := origin.direction_to(foe)
	var beyond: bool = b.axis_site=="beyond_nearest"
	var room := World.ARENA.grow(-5)
	var half := 80.0 if b.kind=="point" else 0.0
	var center := origin.lerp(foe,0.5)
	if beyond:
		var extra := minf(20,REACH-distance)
		while extra>=8 and not room.has_point(foe+extra*axis): extra -= 1
		if extra<8: return {}
		center = foe+extra*axis
	if not room.has_point(center): return {}
	var positions := []
	if half:
		while half>=16 and (not room.has_point(center+axis.orthogonal()*half) or not room.has_point(center-axis.orthogonal()*half)):
			half -= 4
		if half<16: return {}
		positions = [safe(center-axis.orthogonal()*half),safe(center+axis.orthogonal()*half)]
	else:
		positions = [safe(center)]
	return {"positions":positions,"axis":axis,"id":picks[0],"foe":foe}

static func validate(b: Dictionary) -> Dictionary:
	if b.has("axis_site"):
		if b.axis_site not in AXIAL or b.has("at_center") or b.has("at_site") or b.has("pair_center") or b.has("flight") or b.has("recipient"):
			return {"code":"SITE_FRAME"}
		if b.kind=="point":
			if b.get("layout")!="span": return {"code":"SITE_FRAME"}
		elif b.kind not in ["zone","shot","actor"] or b.get("path",{}).get("kind")!="fixed" or b.shape.kind=="strip" or b.has("layout"):
			return {"code":"SITE_FRAME"}
	if b.has("band") and (not b.band is bool or not b.band or b.kind!="zone" or b.shape.kind!="annulus" or b.shape.start!=b.shape.end):
		return {"code":"PERIMETER","hint":"A steady perimeter needs matching radii on a ring field."}
	if b.has("curve") and (b.curve not in ["ellipse","figure_eight"] or b.get("path",{}).get("kind")!="orbit" or b.path.approach or b.path.radius>120 or absi(b.path.angular)>360):
		return {"code":"CURVE_LIMIT","hint":"Closed loops have up to 120 px radius and 360 degrees per second."}
	if b.has("at_center") and (not b.at_center is bool or not b.at_center or b.kind not in ["shot","actor","zone"] or
			b.get("path",{}).get("kind")!="fixed" or b.has("at_site") or b.has("pair_center") or b.has("flight") or b.has("layout") or b.shape.kind=="strip"):
		return {"code":"MIDPOINT"}
	if b.has("at_site") and (not b.at_site is bool or not b.at_site or b.kind not in ["shot","actor","zone"] or
			b.get("path",{}).get("kind")!="fixed" or b.has("layout") or b.has("pair_center") or b.get("shape",{}).get("kind")=="strip"):
		return {"code":"FIXED_SITE","hint":"One stationary area, ring, familiar or projectile can be placed at an aim point."}
	if b.has("recoverable"):
		if not b.recoverable is bool or not b.recoverable or b.kind not in ["shot","actor","zone","point"] or \
				(not b.has("flight") and b.get("path",{}).get("kind","fixed")!="fixed") or b.get("track",0):
			return {"code":"RECLAIM_SITE","hint":"Recover a world-fixed form or landed flight only. No recording."}
	if b.has("hinge"):
		if not b.hinge is bool or not b.hinge or b.kind!="blade" or b.path.kind!="swing" or b.shape.angle!=60 or b.has("ramp"):
			return {"code":"HINGE","hint":"Closing sweep uses two blades without a length ramp."}
	if b.has("pair_center"):
		if not b.pair_center is bool or not b.pair_center or b.kind!="zone" or b.shape.kind!="disk" or b.path.kind!="fixed" or b.has("layout"):
			return {"code":"PAIR_CENTER","hint":"Aim between two foes using a single fixed disk field."}
	if b.has("flight"):
		if b.flight not in FLIGHTS or b.kind not in ["shot","actor","zone"] or b.path.kind!="line" or \
			b.shape.kind!="disk" or b.life<48 or b.has("steps") or b.has("walls") or b.has("layout") or \
			b.get("ramp",{}).get("stat")=="speed":
			return {"code":"FLIGHT","hint":"Use arc_to_target, drop_from_above or rise_from_below on a disk projectile, field or companion. No walls, steps, formation or speed ramp."}
	if b.has("layout"):
		if b.layout=="span" and b.kind=="point": return {}
		if b.layout not in ["row","column"] or b.kind not in ["shot","actor","zone","point"] or \
				b.get("path",{}).get("kind","fixed") not in ["fixed","line","seek"]:
			return {"code":"FORMATION","hint":"Use 2–3 copies with fixed, follow_owner, straight or homing and row or column spacing."}
	return {}

static func action(b: Dictionary, a: Dictionary) -> String:
	if b.has("axis_site") and (a.kind!="create" or a.at!="impact" or a.heading!="nearest" or a.frame!="world" or
			a.angle or a.offset or a.spread or a.exclude or a.count!=(2 if b.kind=="point" else 1)): return "SITE_FRAME"
	if b.has("at_center") and (a.kind!="create" or a.count!=1 or a.frame!="world" or a.offset!=0 or a.angle!=0 or a.heading!="radial"): return "MIDPOINT"
	if b.has("at_site") and (a.kind!="create" or a.count!=1 or a.frame!="world" or a.offset!=0 or a.angle!=0 or
			(a.heading not in ["strongest","largest","smallest","nearest","aim"] and b.get("recipient")!="same_foe")):
		return "SITE_AIM"
	if b.has("recoverable") and (a.kind!="create" or a.frame!="world"): return "RECLAIM_SITE"
	if b.has("hinge") and (a.kind!="create" or a.count!=2 or a.spread!=0 or a.offset!=0): return "HINGE"
	if b.has("pair_center") and (a.kind!="create" or a.count!=1 or a.frame!="world" or a.heading!="nearest" or a.offset!=0):
		return "PAIR_CENTER"
	if b.has("flight"):
		if a.kind!="create" or a.frame!="world" or a.offset!=0 or a.angle!=0 or \
				(a.heading not in ["strongest","largest","smallest","nearest","aim"] and b.get("recipient")!="same_foe"):
			return "FLIGHT_AIM"
	if b.get("layout","")=="span" and a.get("count",0)!=2: return "FORMATION"
	if b.has("layout") and (a.kind!="create" or a.count<2 or a.count>3 or a.spread!=0):
		return "FORMATION"
	return ""

# One bounded local query. Prefer a pair that can actually meet in the
# field. Distance to the emitter and serial provide deterministic ties.
# A third foe crossing the same point is never substituted for one.
static func pair(engine, at: Vector2, radius: int, skip: Dictionary) -> Array:
	var nearby: Array = engine.world.pick(at,REACH,8,"nearest",skip,true)
	var chosen := []
	var best := INF
	for i in nearby.size():
		for j in range(i+1,nearby.size()):
			var gap: float = engine.pos(nearby[i]).distance_squared_to(engine.pos(nearby[j]))
			if gap>1 and gap<=4*radius*radius and gap<best:
				best = gap
				chosen = [nearby[i],nearby[j]]
	return chosen

static func close_blade(b: Dictionary, i: int) -> void:
	b.reverse = i==1
	b.base += deg_to_rad(b.def.shape.angle)*(0.5 if b.reverse else -0.5)
	b.pos = Motion.quantize(Motion.pose(b.center,b.base,"swing",b.def.shape,float(i)))
	b.before = b.pos
	b.trail = [b.pos]

static func place(center: Vector2, heading: Vector2, index: int, count: int, axis: String) -> Vector2:
	if axis=="span": return safe(center+heading.orthogonal()*(160.0*index-80.0))
	var bearing := heading.orthogonal() if axis=="row" else heading
	return safe(center+bearing*SPACING*(index-0.5*(count-1)))

static func plan(b: Dictionary, at: Vector2, target: Vector2, selected: int, i: int, count: int) -> void:
	var scatter := Vector2.RIGHT*(i-0.5*(count-1))*16.0
	b.goal = safe(at+(target-at).limit_length(REACH)+scatter)
	var vertical := Vector2.UP if b.def.flight=="rise" else Vector2.DOWN
	b.launch = safe(at) if b.def.flight=="lob" else safe(b.goal-vertical*ALTITUDE)
	b.pos = b.launch
	b.before = b.launch
	b.trail = [b.pos]
	b.selected = selected
	b.scatter = scatter
	b.landed = false
	b.airtime = clampi(51-roundi(b.def.path.speed/25.0),24,42)
	b.rise = minf(ALTITUDE,minf(b.goal.y,b.pos.y)-World.ARENA.position.y-5.0)
	b.dir = vertical if b.def.flight!="lob" else Motion.direction(b.goal-b.pos-Vector2.DOWN*4.0*b.rise,b.dir)

static func advance(engine, b: Dictionary, age: int) -> void:
	if b.landed: return
	# Follow a marked landing target by at most 3 px per tick. Losing
	# the foe leaves the last site fixed, with no hidden retargeting.
	if b.selected and engine.exists(b.selected):
		var target: Vector2 = engine.pos(b.selected)+b.scatter
		var desired := safe(b.origin+(target-b.origin).limit_length(REACH))
		b.goal = safe(b.goal.move_toward(desired,3.0))
	var t := clampf(float(age)/b.airtime,0.0,1.0)
	var pos: Vector2 = b.launch.lerp(b.goal,t)
	if b.def.flight=="lob": pos.y -= b.rise*4.0*t*(1.0-t)
	b.pos = safe(pos)
	if b.pos.y<b.launch.y-20: b.rose = true
	if age<b.airtime: return
	b.landed = true
	if (b.def.flight=="lob" and b.get("rose",false)) or \
			(b.def.flight=="fall" and b.pos.y>b.launch.y+20) or \
			(b.def.flight=="rise" and b.pos.y<b.launch.y-20):
		engine.observe(b.type,b.def.flight,b.id)
	engine.record("land",{"id":b.id,"target":-b.selected,"pos":b.pos,"origin":b.launch,"duration":age})
	engine.publish(engine.event(b,"land",0,b.pos))

# Keep both ranked candidates in the event. One foe, or a tie broken by
# proximity, cannot demonstrate a choice based specifically on HP.
static func rank(engine,b: Dictionary,picks: Array,order := "strongest") -> void:
	b.erase("rank")
	if picks.size()<2: return
	if order in ["largest","smallest"]:
		var first: float = engine.world.foes[-picks[0]].radius
		var other: float = engine.world.foes[-picks[1]].radius
		if (first>other if order=="largest" else first<other): b.rank = {"selected_radius":first,"runner_up":-picks[1],"other_radius":other}
		return
	var hp: float = engine.world.foes[-picks[0]].hp
	var second: float = engine.world.foes[-picks[1]].hp
	if hp>second:
		b.rank = {"selected_hp":hp,"runner_up":-picks[1],"other_hp":second}

# A cast at the player's feet cannot collect itself. Only a later
# approach can take the form off the ground and trigger its reaction.
static func retrieve(engine, b: Dictionary) -> bool:
	if b.get("reclaimed",false): return true
	var d: float = engine.world.caster.distance_squared_to(b.pos)
	if d>44*44: b.armed = true
	if not b.has("armed") or d>24*24: return false
	b.reclaimed = true
	engine.observe(b.type,"reclaim")
	engine.record("reclaim",{"id":b.id,"pos":b.pos,"from":engine.world.caster})
	engine.publish(engine.event(b,"reclaim",0,b.pos))
	return true

static func airborne(b: Dictionary) -> bool:
	return b.has("landed") and not b.landed
