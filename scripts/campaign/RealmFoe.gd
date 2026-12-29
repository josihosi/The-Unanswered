extends RefCounted
## Original realm-local normal enemy movement and readable, finite attacks.
## This controller never changes spell authority, enemy HP, rewards, target
## identity, native grid contacts or the inherited non-campaign enemy AI.
var kind:String
var stage:="approach"
var clock:=0.0
var timer:=0.0
var cooldown:=0.0
var duration:=0.0
var origin:=Vector2.ZERO
var destination:=Vector2.ZERO
var lure:=Vector2.INF
var radius:=0.0
var paid:=false
var windups:=0
var attempts:=0
var hits:=0
var interruptions:=0
const MOTION_COLOR:=Color("f5bc7b")
const VOW_COLOR:=Color("dd9de8")
const STAR_COLOR:=Color("b6d6ff")
func _init(id:String)->void:
	kind=id

func _director(enemy):
	var scene=enemy.get_tree().current_scene
	if is_instance_valid(scene) and "director" in scene and is_instance_valid(scene.director):return scene.director
	return null
func _heated(enemy)->bool:
	var director=_director(enemy)
	return director!=null and director.heat_warning_at(enemy.global_position)
func _beacon(enemy,player)->Vector2:
	var director=_director(enemy)
	return director.beacon_for_moth(player.global_position) if director!=null else Vector2.INF

func interrupt(enemy)->void:
	# A held, controlled or knocked-away caster cannot fire a hidden charge
	# on release. This also invalidates a foundry vent if the lane is quenched.
	if lure!=Vector2.INF:
		lure=Vector2.INF
		enemy.queue_redraw()
	if stage in ["warning","charge"]:
		interruptions+=1
		cooldown=maxf(cooldown,2.4)
		stage="approach"
		timer=0.0
		paid=false
		lure=Vector2.INF
		enemy.velocity=Vector2.ZERO
		enemy.queue_redraw()

func _step(enemy,delta:float,direction:Vector2,mult:=1.0)->void:
	enemy.velocity=direction.normalized()*float(enemy.speed)*float(enemy.slow_factor)*mult
	enemy.move_and_collide(enemy.velocity*delta)
func _wait(enemy)->void:
	enemy.velocity=Vector2.ZERO

func _warning(enemy,player,seconds:float,reach:float,width:float)->void:
	stage="warning"
	timer=seconds
	duration=seconds
	origin=enemy.global_position
	var axis:Vector2=origin.direction_to(player.global_position)
	if axis==Vector2.ZERO: axis=Vector2.RIGHT
	destination=origin+axis*reach
	radius=width
	paid=false
	windups+=1
	enemy.damage_timer=0.0
	_wait(enemy)

func _damage(player,amount:float)->void:
	if paid:return
	paid=true
	attempts+=1
	var before:float=GameManager.player_stats.hp
	player.take_damage(amount)
	if float(GameManager.player_stats.hp)<before:hits+=1

func _recover(enemy,seconds:float,rest:float)->void:
	stage="recovery"
	timer=seconds
	cooldown=rest
	_wait(enemy)

func _inside_line(at:Vector2,start:Vector2,end:Vector2,width:float)->bool:
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at,start,end))<=width

# Returns whether the inherited contact clock should advance this tick.
func advance(enemy,delta:float,player)->bool:
	clock+=delta
	cooldown=maxf(0.0,cooldown-delta)
	var p:Vector2=player.global_position
	var at:Vector2=enemy.global_position
	var final_pursuit:bool=GameManager.fidelity_mode and GameManager.campaign_clearing and GameManager.enemies.size()<=3
	var direction:Vector2=at.direction_to(p)
	var distance:float=at.distance_to(p)
	lure=Vector2.INF
	if stage=="recovery":
		timer-=delta
		_wait(enemy)
		if timer<=0:stage="approach"
		return false
	if stage=="warning":
		_wait(enemy)
		if at.distance_to(origin)>24.0 or (kind=="cinder_vent" and not _heated(enemy)):
			interrupt(enemy)
			return false
		timer-=delta
		if timer>0:return false
		match kind:
			"veil_acolyte":
				if p.distance_to(origin)<=radius:_damage(player,9.0)
				_recover(enemy,0.65,5.0)
			"cinder_vent":
				if p.distance_to(origin)<=radius:_damage(player,9.0)
				_recover(enemy,1.0,4.0)
			"astral_watcher":
				if _inside_line(p,origin,destination,radius):_damage(player,10.0)
				_recover(enemy,0.7,5.0)
			"kiln_ram":
				stage="charge"
				timer=0.5
		return false
	if stage=="charge":
		var axis:=origin.direction_to(destination)
		if absf((at-origin).dot(axis.orthogonal()))>24.0:
			interrupt(enemy)
			return false
		var remaining:float=maxf(0.0,(destination-at).dot(axis))
		var stride:=minf(remaining,360.0*float(enemy.slow_factor)*delta)
		enemy.velocity=axis*(stride/maxf(delta,0.00001))
		enemy.move_and_collide(axis*stride)
		enemy._clamp_to_arena()
		if not paid and _inside_line(p,at,enemy.global_position,radius):_damage(player,12.0)
		timer-=delta
		if timer<=0 or (destination-enemy.global_position).dot(axis)<=2.0:_recover(enemy,1.0,5.0)
		return false
	match kind:
		"moon_wisp":
			# Deterministic lateral weave; still a normal target during movement.
			if distance>60.0:direction+=direction.orthogonal()*sin(clock*5.0+float(enemy.serial%7))*0.55
		"veil_acolyte":
			if distance<=105.0 and cooldown<=0:
				_warning(enemy,player,0.85,0,84.0)
				return false
		"kiln_ram":
			if distance<=155.0 and cooldown<=0:
				_warning(enemy,player,0.9,180.0,24.0)
				return false
		"cinder_vent":
			if distance<=112.0 and cooldown<=0 and _heated(enemy):
				_warning(enemy,player,0.8,0,70.0)
				return false
			var director=_director(enemy)
			if director!=null and not final_pursuit:
				var lane:Vector2=director.vent_lure(p)
				if lane!=Vector2.INF and at.distance_to(lane)>18.0:direction=at.direction_to(lane)
		"astral_watcher":
			if distance<=205.0 and cooldown<=0:
				_warning(enemy,player,0.85,220.0,19.0)
				return false
			# Maintain a distinct casting range during recovery cooldown.
			if distance<90.0 and not final_pursuit:direction=-direction
		"beacon_moth":
			lure=Vector2.INF if final_pursuit else _beacon(enemy,player)
			if lure!=Vector2.INF and at.distance_to(lure)>28.0:
				direction=at.direction_to(lure)
	_step(enemy,delta,direction)
	return true

func draw(enemy)->void:
	var color:=VOW_COLOR if kind=="veil_acolyte" else (STAR_COLOR if kind=="astral_watcher" or kind=="beacon_moth" else MOTION_COLOR)
	if kind=="beacon_moth" and lure!=Vector2.INF:
		var axis:Vector2=enemy.global_position.direction_to(lure)
		var side:=axis.orthogonal()
		var tip:=axis*24.0
		enemy.draw_polyline(PackedVector2Array([tip-axis*8.0+side*5.0,tip,tip-axis*8.0-side*5.0]),color,1.7,true)
	if stage not in ["warning","charge"]:return
	var from:Vector2=origin-enemy.global_position
	var to:Vector2=destination-enemy.global_position
	if kind in ["veil_acolyte","cinder_vent"]:
		enemy.draw_circle(from,radius,Color(color,0.12))
		enemy.draw_arc(from,radius,0,TAU,48,Color("2c1e32"),5.0,true)
		enemy.draw_arc(from,radius,0,TAU,48,color,2.0,true)
		enemy.draw_arc(from,radius+4,-PI/2,-PI/2+TAU*(1.0-clampf(timer/duration,0,1)),48,Color("fff0d9"),3.0,true)
		# Interior inward-facing chevrons distinguish an unsafe pulse from
		# the friendly solid shrine ring without relying on hue.
		for i in 4:
			var axis:=Vector2.from_angle(i*TAU/4.0)
			var side:=axis.orthogonal()
			var tip:=from+axis*(radius-10.0)
			enemy.draw_polyline(PackedVector2Array([tip+axis*7-side*5,tip,tip+axis*7+side*5]),color,2.0,true)
	else:
		var side:Vector2=(to-from).normalized().orthogonal()*radius
		var band:=PackedVector2Array([from+side,to+side,to-side,from-side])
		enemy.draw_colored_polygon(band,Color(color,0.14))
		var edges:=PackedVector2Array([from+side,to+side,to-side,from-side,from+side])
		enemy.draw_polyline(edges,Color("2c1e32"),5.0,true)
		enemy.draw_polyline(edges,color,2.0,true)
		# Two directional chevrons read as an impending line/charge even
		# in monochrome; their positions lie on the true attack segment.
		var axis:Vector2=(to-from).normalized()
		var lateral:=axis.orthogonal()
		for t in [0.35,0.65]:
			var tip:Vector2=from.lerp(to,t)
			enemy.draw_polyline(PackedVector2Array([tip-axis*8-lateral*7,tip,tip-axis*8+lateral*7]),Color("fff0d9"),2.0,true)
		enemy.draw_line(to-Vector2(7,7),to+Vector2(7,7),color,2.0,true)
		enemy.draw_line(to-Vector2(7,-7),to+Vector2(7,-7),color,2.0,true)
		if stage=="warning":enemy.draw_arc(from,21,-PI/2,-PI/2+TAU*(1.0-clampf(timer/duration,0,1)),32,color,3.0,true)
