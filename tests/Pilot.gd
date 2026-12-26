extends RefCounted
## Reproducible player inputs for the route smoke. No stat writes or spawn controls.
const MOTION := ["move_left","move_right","move_up","move_down"]
var purchases := 0
var closest_dist := INF
var guard_until := 0
var sturdy := INF
var mixed := false

# All open prayers use this same route. A fixed loop mixes holding ground,
# closing the distance, passing a threat and backing away. It never reads
# the wish, offered behavior, cooldown, HP or defensive state.
func _maneuver(tick: int, dir: Vector2, distance: float) -> Vector2:
	var phase := tick%320
	if distance>180.0: return dir
	if phase<65: return dir.orthogonal()*0.7+dir*clampf((distance-70.0)/70.0,-1,1)
	if phase<140: return Vector2.ZERO
	if phase<205: return dir
	if phase<250: return -dir+dir.orthogonal()*0.18
	if phase<285: return dir+dir.orthogonal()*0.22
	return Vector2.ZERO

func release() -> void:
	for action in MOTION: Input.action_release(action)

func move(main, state) -> void:
	var at: Vector2 = main.player.global_position
	var midpoint: Vector2 = main.ARENA_RECT.get_center()
	var target := midpoint
	var closest := 10000.0
	sturdy = INF
	var repulsion := Vector2.ZERO
	for enemy in state.enemies.values():
		if not enemy.targetable(): continue
		var delta: Vector2 = enemy.global_position-at
		var distance := delta.length()
		if enemy.hp>24 and distance<sturdy: sturdy = distance
		var margin := 142.0 if enemy.is_boss else (42.0 if state.wave==2 else 96.0)
		if distance<margin: repulsion -= delta.normalized() * (margin-distance)
		if distance<closest:
			target = enemy.global_position
			closest = distance
	closest_dist = closest
	var dir := at.direction_to(target)
	var desired := 58.0 if state.wave==2 else 115.0
	var steer := dir*clampf((closest-desired)/35.0,-1.0,1.0)+dir.orthogonal()*0.82
	if state.wave==2 and closest<165: steer = Vector2.ZERO
	if closest==10000: steer = at.direction_to(midpoint) if at.distance_to(midpoint)>55 else Vector2.ZERO
	# Open at the same range and posture as the standard route. From seven
	# seconds onward, exercise both mobile and stationary play.
	var varying: bool = mixed and state.wave==2 and main.wave_manager.age>=420
	if varying and closest<10000:
		steer = _maneuver(main.wave_manager.age,dir,closest)
	elif not repulsion.is_zero_approx(): steer += repulsion/18.0
	var offset := at-midpoint
	if absf(offset.x)>515: steer.x -= signf(offset.x)*(absf(offset.x)-515)/35.0
	if absf(offset.y)>515: steer.y -= signf(offset.y)*(absf(offset.y)-515)/35.0
	if not varying and main.wave_manager.age<guard_until and state.wave==2: steer = Vector2.ZERO
	steer_toward(main,steer,target)

func steer_toward(main, heading: Vector2, target: Vector2) -> void:
	var steer := heading.normalized()
	var axes := [-steer.x,steer.x,-steer.y,steer.y]
	for i in 4:
		if axes[i]>0.054: Input.action_press(MOTION[i],axes[i])
		else: Input.action_release(MOTION[i])
	# This is an arena-space input. A later camera update (including cosmetic
	# shake) must never change it between this physics sample and the cast.
	main.player.point_at_world(target)

func cast(main) -> void:
	guard_until = main.wave_manager.age+170
	press(main,KEY_Q)

func press(main, key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.device = 0
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		main.get_viewport().push_input(event)

func _buy(grid: GridContainer, i: int) -> bool:
	var button := grid.get_child(i).find_child("Purchase",true,false) as Button
	if button==null or button.disabled or not button.is_visible_in_tree(): return false
	button.pressed.emit()
	purchases += 1
	return true

func _train(shop, state, skill: String) -> bool:
	shop.tab_body_btn.pressed.emit()
	for i in state.BODY_UPGRADES.size():
		if state.BODY_UPGRADES[i].id==skill: return _buy(shop.body_grid,i)
	return false

func shop_for_wave(shop, state) -> void:
	if state.player_stats.lifesteal<0.035 and state.player_stats.materials>=35:
		_train(shop,state,"lifesteal")
	shop.tab_weapon_btn.pressed.emit()
	var preference := ["minigun","flamer","smg","sniper","shotgun","pistol"]
	for gun in preference:
		if state.player_weapons.size()>=state.MAX_WEAPON_SLOTS: break
		for i in shop._weapon_offers.size():
			if shop._weapon_offers[i].def_id==gun and _buy(shop.shop_weapons_grid,i): break
	if state.player_weapons.size()<=2: return
	for skill in ["armor","damage","attack_speed","pierce","lifesteal","max_hp","range","dodge"]:
		if skill=="lifesteal" and state.player_stats.lifesteal>=0.15: continue
		if skill=="range" and state.player_stats.range_pct>=0.45: continue
		_train(shop,state,skill)
