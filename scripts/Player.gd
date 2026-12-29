# Player.gd
extends CharacterBody2D

signal survived_hit
var last_direction := Vector2.RIGHT
var pointer := Vector2.INF
var world_target := Vector2.INF
var defense
var _visual_step := 0.0

@onready var sprite: Sprite2D            = $Sprite
@onready var collision: CollisionShape2D = $Collision
@onready var range_indicator: Node2D     = $RangeIndicator
@onready var camera: Camera2D            = $Camera2D

const BULLET_SCENE := preload("res://scenes/Bullet.tscn")

const ARENA_MIN := Vector2(-10, -260)
const ARENA_MAX := Vector2(1290, 1040)
const HALF := Vector2(18, 18)

var weapon_cooldowns: Array[float] = []
var is_dead: bool = false
# A loan never enters the inventory. It cannot be sold, combined or
# kept across waves. Holstering it in the pause menu retains the cooldown.
const LOAN := {"def_id":"pistol","tier":1}
var loan_available := false
var loan_active := false
var _loan_wait := 0.0

func set_loan(available: bool, armed := false) -> void:
	loan_available = available and GameManager.player_weapons.is_empty()
	loan_active = loan_available and armed
	_loan_wait = 0.0

func _ready() -> void:
	z_index = 2
	_sync_stats()
	if camera:
		camera.enabled = true
		camera.make_current()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		world_target = Vector2.INF
		pointer = event.position

# Controllers which already selected a point in the arena can submit that
# input at the physics boundary. Never project through a moving camera twice.
func point_at_world(target: Vector2) -> void:
	if target.is_finite(): world_target = target

func aim_position() -> Vector2:
	if world_target.is_finite(): return world_target
	# Real mouse users keep aiming at the visible cursor as the camera scrolls.
	if not pointer.is_finite(): return get_global_mouse_position()
	return get_canvas_transform().affine_inverse() * pointer

func _sync_stats() -> void:
	is_dead = false
	pointer = Vector2.INF
	world_target = Vector2.INF
	last_direction = Vector2.RIGHT
	if is_instance_valid(sprite) and GameManager.fidelity_mode:
		sprite.position.y=0
		# Art readability only; movement/collision remain unchanged.
		sprite.scale=Vector2(3.15,3.15)
		queue_redraw()
	weapon_cooldowns.clear()
	for _w in GameManager.player_weapons:
		weapon_cooldowns.append(0.0)

func advance(delta: float) -> void:
	if GameManager.game_state not in ["fight","interlude"] or is_dead:
		velocity = Vector2.ZERO
		return
	# Защита: если количество слотов изменилось вне _sync_stats (например, продажа в магазине → возврат в бой)
	if weapon_cooldowns.size() != GameManager.player_weapons.size():
		_sync_stats()
	_handle_movement(delta)
	_clamp_to_arena()

func _handle_movement(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	if dir.length() > 0:
		dir = dir.normalized()
		last_direction = dir
	velocity = dir * float(GameManager.player_stats["speed"])
	move_and_collide(velocity * delta)
	if GameManager.fidelity_mode and sprite:
		if absf(dir.x)>0.1: sprite.flip_h=dir.x<0
		if GameManager.reduced_motion or dir.is_zero_approx(): sprite.position.y=0.0
		else:
			_visual_step=fmod(_visual_step+delta*10.0,TAU)
			sprite.position.y=-roundf(absf(sin(_visual_step))*3.0)

func _clamp_to_arena() -> void:
	global_position.x = clampf(global_position.x, ARENA_MIN.x + HALF.x, ARENA_MAX.x - HALF.x)
	global_position.y = clampf(global_position.y, ARENA_MIN.y + HALF.y, ARENA_MAX.y - HALF.y)

func _handle_shooting(delta: float) -> void:
	if GameManager.book.loadout_mode: return
	if GameManager.player_weapons.is_empty():
		if loan_available and loan_active:
			_loan_wait -= delta
			if _loan_wait<=0:
				var pistol := GameManager.get_weapon_effective_stats(LOAN)
				var enemy := _find_nearest_enemy_within(pistol.range)
				if enemy: _fire_weapon(LOAN,pistol,enemy)
				_loan_wait = pistol.cooldown if enemy else 0.1
		return
	# Contacts commit after all guns fire. Reuse the nearest serial for the
	# entire volley, expanding an unsuccessful search only for longer ranges.
	var target: Node2D
	var searched := 0.0
	var distance2 := INF
	for i in range(GameManager.player_weapons.size()):
		weapon_cooldowns[i] -= delta
		if weapon_cooldowns[i] > 0.0:
			continue
		var weapon: Dictionary = GameManager.player_weapons[i]
		var eff: Dictionary = GameManager.get_weapon_effective_stats(weapon)
		if eff.is_empty():
			weapon_cooldowns[i] = 0.5
			continue
		var reach := float(eff["range"])
		if target == null and reach > searched:
			searched = reach
			target = _find_nearest_enemy_within(reach)
			if target != null: distance2 = global_position.distance_squared_to(target.global_position)
		if distance2 >= reach*reach:
			weapon_cooldowns[i] = 0.1
			continue
		_fire_weapon(weapon, eff, target)
		weapon_cooldowns[i] = float(eff["cooldown"])

func _find_nearest_enemy_within(r: float) -> Node2D:
	var best: Node2D = null
	var distance2 := r*r
	var radius := Vector2.ONE * r
	for serial in GameManager.grid.query(global_position - radius, global_position + radius, false):
		var node = GameManager.enemies.get(serial)
		if not is_instance_valid(node) or not node.targetable(): continue
		var d := global_position.distance_squared_to(node.global_position)
		if d < distance2:
			distance2 = d
			best = node
	return best

func _fire_weapon(_weapon: Dictionary, eff: Dictionary, target: Node2D) -> void:
	var base_dir := (target.global_position - global_position).normalized()
	var count := int(eff["bullet_count"])
	var spread := deg_to_rad(float(eff["spread_deg"]))
	if count <= 1:
		var jitter := randf_range(-0.5, 0.5) * spread
		_spawn_bullet(base_dir.rotated(jitter), eff)
	else:
		for i in range(count):
			var t: float = float(i) / float(count - 1) - 0.5
			_spawn_bullet(base_dir.rotated(t * spread), eff)
	# Эффекты выстрела
	AudioBus.play(String(eff["def_id"]) + "_fire")
	var pat := String(eff["pattern"])
	var shake: float = 1.5
	match pat:
		"sniper":  shake = 4.0
		"shotgun": shake = 5.0
		"smg":     shake = 0.6
	GameManager.request_shake.emit(shake)

func _spawn_bullet(dir: Vector2, eff: Dictionary) -> void:
	var bullet := BULLET_SCENE.instantiate()
	get_tree().current_scene.get_node("GameObjects").add_child(bullet)
	bullet.global_position = global_position
	bullet.setup_extended({
		"dir":      dir,
		"damage":   float(eff["damage"]),
		"pierce":   int(eff["pierce"]),
		"speed":    float(eff["bullet_speed"]),
		"lifetime": float(eff["bullet_lifetime"]),
		"pattern":  String(eff["pattern"]),
		"color":    eff["color"],
	})

func take_damage(amount: float) -> void:
	if is_dead or GameManager.game_state != "fight":
		return
	if randf() < float(GameManager.player_stats["dodge"]):
		return
	var armor: int = int(GameManager.player_stats.get("armor", 0))
	var actual: float = maxf(amount - float(armor), 1.0)
	if GameManager.fidelity_mode: actual=maxf(actual,amount*0.22)
	if defense!=null:
		actual = defense.absorb(actual)
		if actual<=0: return
	GameManager.player_stats["hp"] = float(GameManager.player_stats["hp"]) - actual
	GameManager.request_shake.emit(3.0)
	AudioBus.play("player_hurt")
	if float(GameManager.player_stats["hp"]) <= 0.0:
		GameManager.player_stats["hp"] = 0
		is_dead = true
		GameManager.player_died.emit()
	else:
		survived_hit.emit()

func heal(amount: float) -> void:
	GameManager.player_stats["hp"] = minf(
		float(GameManager.player_stats["hp"]) + amount,
		float(GameManager.player_stats["max_hp"])
	)

func _draw() -> void:
	# Fixed notch and shadow locate the player when an ally overlaps it.
	draw_set_transform(Vector2(0,17),0,Vector2(1,0.35))
	draw_circle(Vector2.ZERO,22 if GameManager.fidelity_mode else 19,Color("0b1020a6"))
	draw_set_transform(Vector2.ZERO)
	var h:float=-36.0 if GameManager.fidelity_mode else -31.0
	var w:float=7.0 if GameManager.fidelity_mode else 6.0
	draw_polyline(PackedVector2Array([Vector2(-w,h),Vector2(0,h+4),Vector2(w,h)]),Color("131525"),6)
	draw_polyline(PackedVector2Array([Vector2(-w,h),Vector2(0,h+4),Vector2(w,h)]),Color("ffdb8c"),3)
