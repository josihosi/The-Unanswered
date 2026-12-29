# Enemy.gd
extends CharacterBody2D

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite: Sprite2D        = $Sprite

var serial := 0
var generation := -1
var previous := Vector2.ZERO
var silhouette := "fast"
var realm_kind := ""
var realm_ai
var slow_factor := 1.0
var immobilized := false
var held := false
var order := ""
var _former_scale := Vector2.ONE
var _former_visibility := true
var directed := Vector2.ZERO
var _flash := 0.0
var _numbers := {}
var hp: float       = 20.0
var max_hp: float   = 20.0
var speed: float    = 70.0
var damage: float   = 8.0
var xp_reward: int  = 3
var mat_reward: int = 2
var damage_timer: float = 0.0
var is_dying: bool  = false
var _orig_color := Color.WHITE
var _visual_step := 0.0
# Ephemeral campaign redirection, not a spell order or an ownership claim.
const ADDRESS_TICKS:=24
var address_until:=-1
var address_site:=Vector2.ZERO
var address_last_player_distance:=0.0
var address_travelled:=0.0

# Boss-поля
var guardian_summoned := false
var is_boss: bool       = false
var boss_ability: String = ""
var ability_cooldown: float = 2.5
var _ability_timer: float   = 2.5
var _dashing: bool = false
var _dash_target: Vector2 = Vector2.ZERO
var _dash_elapsed: float = 0.0
const DASH_DURATION := 0.45

# Арена 1300x1300, центр (640, 390)
const ARENA_MIN := Vector2(-10, -260)
const ARENA_MAX := Vector2(1290, 1040)
const HALF_E    := Vector2(16, 16)
const HALF_BOSS := Vector2(40, 40)

const Arena := preload("res://scripts/spells/Battlefield.gd")
const RealmFoe:=preload("res://scripts/campaign/RealmFoe.gd")
const DROP_SCENE        := preload("res://scenes/Drop.tscn")
const FLOAT_TEXT_SCENE  := preload("res://scenes/FloatText.tscn")
const ENEMY_BULLET_SCENE := preload("res://scenes/EnemyBullet.tscn")
const HIT_PARTICLE_SCENE := preload("res://scenes/HitParticle.tscn")

func _ready() -> void:
	generation = GameManager.wave_id
	_orig_color = sprite.modulate if sprite else Color.WHITE
	if GameManager.fidelity_mode and is_instance_valid(sprite):
		# Texture scale only; Battlefield contacts and grid radii stay 16/40.
		sprite.scale=Vector2(2.6,2.6)
		health_bar.offset_left=-21; health_bar.offset_right=21
		health_bar.offset_top=-32; health_bar.offset_bottom=-25

func enroll() -> void:
	if serial != 0 or not GameManager.live(generation): return
	previous = global_position
	serial = GameManager.register_enemy(self)
	if serial==0 and GameManager.fidelity_mode: queue_free()

func _exit_tree() -> void:
	if GameManager.live(generation):
		GameManager.enemies.erase(serial)

func active_enemy() -> bool:
	return serial != 0 and GameManager.live(generation) and not (held or is_dying or is_queued_for_deletion())

func targetable() -> bool:
	return active_enemy() and order!="charm"

func displace(offset: Vector2) -> void:
	if targetable() and not is_boss:
		global_position += offset.limit_length(30.0)
		_clamp_to_arena()

func setup(p_hp: float, p_speed: float, p_damage: float, p_xp: int, p_mat: int) -> void:
	hp         = p_hp
	max_hp     = p_hp
	speed      = p_speed
	damage     = p_damage
	xp_reward  = p_xp
	mat_reward = p_mat
	_update_health_bar()

func setup_realm(id:String) -> void:
	if not GameManager.fidelity_mode or is_boss or guardian_summoned or id=="":return
	realm_kind=id
	realm_ai=RealmFoe.new(id)

func setup_boss(p_hp: float, p_speed: float, p_damage: float, p_xp: int, p_mat: int, ability: String) -> void:
	setup(p_hp, p_speed, p_damage, p_xp, p_mat)
	is_boss = true
	if GameManager.fidelity_mode: _update_health_bar()
	boss_ability = ability
	add_to_group("bosses")
	_ability_timer = 2.5
	if sprite:
		sprite.scale = Vector2(3.85,3.85) if GameManager.fidelity_mode else Vector2(3.5,3.5)
	if health_bar:
		health_bar.offset_left = -40; health_bar.offset_right = 40
		health_bar.offset_top  = -54 if GameManager.fidelity_mode else -50; health_bar.offset_bottom = -46 if GameManager.fidelity_mode else -44

# A brief change of appearance never creates a new enemy. Preserve the
# actual sprite, HP, rewards and serial, including during an early release.
func apply_order(value: String, direction: Vector2) -> void:
	if is_boss: return
	if order!=value:
		damage_timer = Arena.contact_transition(damage_timer,order,value)
		if order in ["transfigure","shrink"]:
			sprite.scale = _former_scale
			sprite.visible = _former_visibility
		if value in ["transfigure","shrink"]:
			_former_scale = sprite.scale
			_former_visibility = sprite.visible
			if value=="shrink": sprite.scale *= 0.5
			else: sprite.visible = false
		order = value
	directed = direction

func address_eligible()->bool:
	return GameManager.fidelity_mode and targetable() and not is_boss and not guardian_summoned and realm_ai==null and speed>0.0 and not immobilized and order==""

func begin_address(site:Vector2,player_at:Vector2,expected_wave:int)->bool:
	if not address_eligible() or generation!=expected_wave or address_until>=0 or not site.is_finite():return false
	if global_position.distance_to(site)<=12.0 or player_at.distance_to(site)<12.0:return false
	if global_position.direction_to(site).dot(global_position.direction_to(player_at))>=0.985:return false
	address_until=GameManager.active_tick+ADDRESS_TICKS
	address_site=site
	address_last_player_distance=player_at.distance_to(site)
	address_travelled=0.0
	return true

func cancel_address()->void:
	address_until=-1

func _advance_address(delta:float,player:Node2D)->bool:
	if not address_eligible() or GameManager.active_tick>address_until:
		cancel_address()
		return false
	var distance:float=player.global_position.distance_to(address_site)
	if distance<=address_last_player_distance+0.01:
		cancel_address()
		return false
	address_last_player_distance=distance
	var from:=global_position
	var goal:=from.direction_to(address_site)
	var normal:=from.direction_to(player.global_position)
	if from.distance_to(address_site)<=4.0 or goal.dot(normal)>=0.985:
		cancel_address()
		return false
	velocity=goal*speed*slow_factor
	move_and_collide(velocity*delta)
	_clamp_to_arena()
	var actual:=global_position-from
	if actual.length()>0.01 and actual.dot(goal)>0.0 and actual.normalized().dot(normal)<0.985:
		address_travelled+=actual.length()
	# Physical contact remains dangerous and is checked against the real
	# player, not the reflection. No hard control, attacks or ownership.
	_check_player_contact(delta,player)
	_visual_pose(delta)
	return true

func advance(delta: float, player: Node2D) -> void:
	if address_until>=0 and not address_eligible():cancel_address()
	if not active_enemy():
		if realm_ai!=null:realm_ai.interrupt(self)
		velocity = Vector2.ZERO
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			sprite.modulate = _orig_color
		if GameManager.fidelity_mode: queue_redraw()
	if order!="" and not is_boss:
		if realm_ai!=null:realm_ai.interrupt(self)
		velocity = directed * speed * slow_factor
		move_and_collide(velocity*delta)
		_clamp_to_arena()
		if Arena.contact_order(order): _check_player_contact(delta,player)
		_visual_pose(delta)
		return
	if GameManager.fidelity_mode and realm_ai!=null and not is_boss:
		if immobilized:
			realm_ai.interrupt(self)
			velocity=Vector2.ZERO
		else:
			var regular:bool=realm_ai.advance(self,delta,player)
			_clamp_to_arena()
			if regular:_check_player_contact(delta,player)
		_visual_pose(delta)
		queue_redraw()
		return
	if address_until>=0 and _advance_address(delta,player):return
	if _dashing:
		_update_dash(delta)
	elif not immobilized:
		_seek_player(delta, player)
	else:
		velocity = Vector2.ZERO
	_clamp_to_arena()
	if not immobilized:
		_check_player_contact(delta, player)
	if is_boss and not _dashing and targetable():
		_boss_ai(delta)
	_visual_pose(delta)

func _visual_pose(delta: float) -> void:
	if not GameManager.fidelity_mode or not is_instance_valid(sprite): return
	if absf(velocity.x)>1.0: sprite.flip_h=velocity.x<0
	if not sprite.visible or GameManager.reduced_motion or immobilized or velocity.length_squared()<1.0:
		sprite.position.y=0.0
	else:
		var cadence:=5.0 if is_boss else (12.0 if silhouette=="light" else 8.0)
		_visual_step=fmod(_visual_step+delta*cadence,TAU)
		sprite.position.y=-roundf(absf(sin(_visual_step+float(posmod(serial,4))))* (4.0 if is_boss else 2.0))
	# Keep the existing collision/scale/illusion behavior untouched; these
	# floor cues are visual only and use actual boss ability state.
	if is_boss: queue_redraw()

func _draw() -> void:
	if not GameManager.fidelity_mode: return
	var width:=38.0 if is_boss else 17.0
	draw_set_transform(Vector2(0,width*0.68),0,Vector2(1,0.3))
	draw_circle(Vector2.ZERO,width,Color("080e19a8"))
	draw_set_transform(Vector2.ZERO)
	# A paid contact produces four small sparks, never a fake damage area.
	# Non-moving static marks remain in reduced motion; no hit-stop/timing edits.
	if _flash>0.0 and get_tree().get_first_node_in_group("campaign_combat_fx")==null:
		var life:=clampf(_flash/0.14,0.0,1.0)
		var reach:=width+5.0+(0.0 if GameManager.reduced_motion else 6.0*(1.0-life))
		var ink:=Color("e5c17a")
		ink.a=0.9*maxf(0.35,life)
		for i in 4:
			var axis:=Vector2.from_angle(PI/4.0+TAU*i/4.0)
			draw_line(axis*reach,axis*(reach+5.0),Color("151424"),5,true)
			draw_line(axis*reach,axis*(reach+5.0),ink,2,true)
	if guardian_summoned:
		draw_arc(Vector2.ZERO,width+3.0,0,TAU,24,Color("d79cf2"),2,true)
	if realm_ai!=null:realm_ai.draw(self)
	if is_boss:
		var warn:=_ability_timer<0.7 or _dashing
		var color:=Color("ffba6b") if warn else Color("ad7896")
		draw_arc(Vector2.ZERO,width+7.0,0,TAU,48,color,2,true)
		if _dashing:
			var end:=_dash_target-global_position
			draw_line(Vector2.ZERO,end,Color("ffad6d88"),5,true)
			draw_arc(end,28.0,0,TAU,32,color,2,true)
		elif warn:
			draw_arc(Vector2.ZERO,width+11.0,-PI/2,-PI/2+TAU*(1.0-clampf(_ability_timer/0.7,0,1)),48,color,3,true)
			for i in 3:
				var axis:=Vector2.from_angle(-PI/2+TAU*i/3.0)
				var tip:=axis*(width+16.0)
				var side:=axis.orthogonal()
				match boss_ability:
					"shoot":
						draw_line(tip-side*4,tip+side*4,Color("fff2c9"),2.5,true)
					"summon":
						draw_polyline(PackedVector2Array([tip-axis*4,tip+side*4,tip+axis*4,tip-side*4,tip-axis*4]),Color("fff2c9"),2,true)
					"dash":
						draw_polyline(PackedVector2Array([tip+axis*6-side*5,tip,tip+axis*6+side*5]),Color("fff2c9"),2,true)

func _seek_player(delta: float, player: Node2D) -> void:
	velocity = (player.global_position - global_position).normalized() * speed * slow_factor
	move_and_collide(velocity * delta)

func _clamp_to_arena() -> void:
	var half := HALF_BOSS if is_boss else HALF_E
	global_position.x = clampf(global_position.x, ARENA_MIN.x + half.x, ARENA_MAX.x - half.x)
	global_position.y = clampf(global_position.y, ARENA_MIN.y + half.y, ARENA_MAX.y - half.y)

func _check_player_contact(delta: float, player: Node2D) -> void:
	damage_timer = Arena.contact_clock(damage_timer,delta,global_position.distance_to(player.global_position),is_boss)
	if damage_timer >= Arena.CONTACT_INTERVAL:
		damage_timer = 0.0
		player.call("take_damage", damage)

# The sole damage and reward path for every weapon and spell. Record the
# transition before a lethal boss hit can synchronously close the arena.
func take_hit(dmg: float, spell := false, packet := 0, source := 0, credit := "gun", settle_boss := false) -> Dictionary:
	if not targetable() or dmg < 0 or hp <= 0:
		return {"accepted": false}
	var before := hp
	hp = maxf(0.0, hp - dmg)
	var applied := before - hp
	var receipt := {"accepted": true, "attempted": dmg, "portion": dmg, "before": before,
		"after": hp, "applied": applied, "killed": hp == 0, "serial": serial,
		"packet": packet, "source": source, "credit": credit, "position": global_position,
		"boss": is_boss, "silhouette": silhouette}
	if applied <= 0.0: return receipt
	GameManager.player_stats["total_damage"] += applied
	_update_health_bar()
	_show_damage_number(applied, spell)
	# Campaign spell impacts are played from actual paying SpellView
	# receipts, once per tick with the true payload element.
	var ls := float(GameManager.player_stats["lifesteal"])
	if not spell and ls > 0.0:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.heal(applied * ls)
	# Original fidelity sprites are untinted white; white-on-white did
	# not show a hit. A modest highlight is paid only for applied>0.
	if GameManager.fidelity_mode:
		sprite.modulate=_orig_color.lerp(Color(1.40,1.30,1.14,1.0),0.70 if GameManager.reduced_motion else 0.95)
		_flash=0.14
		queue_redraw()
	else:
		sprite.modulate = Color.WHITE
		_flash = 0.08
	if hp == 0:
		if is_boss and settle_boss: receipt.finish_boss = boss_ability
		_die(receipt)
	return receipt

func _die(receipt: Dictionary) -> void:
	if is_dying:
		return
	is_dying = true
	GameManager.arena_facts.append({"kind": "death", "enemy": serial, "pos": global_position,
		"boss": is_boss, "credit": receipt.credit, "silhouette": silhouette,
		"packet": receipt.packet, "time": GameManager.active_tick})
	if GameManager.fidelity_mode and GameManager.live(generation) and not is_boss and not guardian_summoned and receipt.get("accepted",false) and receipt.get("killed",false) and float(receipt.get("applied",0.0))>0.0:
		GameManager.campaign_ordinary_kills+=1
	GameManager.enemies.erase(serial)
	GameManager.player_stats["total_kills"] += 1
	var mat_mult := 1.0 + float(GameManager.player_stats.get("materials_pct", 0.0))
	if not (GameManager.fidelity_mode and guardian_summoned):
		GameManager.player_stats["materials"] += int(round(mat_reward * mat_mult))
		GameManager.add_xp(xp_reward)
		_spawn_drops(receipt)
	# Партиклы цвета врага
	var effects:=get_tree().get_first_node_in_group("campaign_combat_fx") if GameManager.fidelity_mode else null
	if is_instance_valid(effects):
		effects.defeat(generation,receipt,guardian_summoned)
	else:
		var particle := HIT_PARTICLE_SCENE.instantiate()
		get_tree().current_scene.get_node("GameObjects").add_child(particle)
		(particle as Node2D).global_position = global_position
		if particle.has_method("set_color"):
			particle.call("set_color", Color("e5c17a") if GameManager.fidelity_mode else _orig_color)
	if is_boss:
		GameManager.request_shake.emit(3.0 if GameManager.fidelity_mode else 10.0)
		AudioBus.play("boss_die")
		if not receipt.has("finish_boss"): GameManager.boss_killed.emit(boss_ability)
	else:
		if not GameManager.fidelity_mode:GameManager.request_shake.emit(1.0)
		if GameManager.fidelity_mode: AudioBus.play_feedback("enemy_die",6)
		else: AudioBus.play("enemy_die")
	queue_free()

func _spawn_drops(receipt:Dictionary) -> void:
	for i in range(mat_reward):
		var drop := DROP_SCENE.instantiate()
		# Provenance for one campaign effect, not additional loot or reward.
		if GameManager.fidelity_mode:
			drop.origin_enemy=serial
			drop.origin_packet=int(receipt.packet)
			drop.origin_source=int(receipt.source)
			drop.origin_credit=String(receipt.credit)
		get_tree().current_scene.get_node("GameObjects").add_child(drop)
		drop.global_position = global_position + Vector2(randf_range(-20, 20), randf_range(-20, 20))
		GameManager.material_positions[drop.serial] = drop.global_position

func _show_damage_number(dmg: float, spell: bool) -> void:
	var ft = _numbers.get(spell)
	if not is_instance_valid(ft) or not ft.accepts_hit():
		ft = FLOAT_TEXT_SCENE.instantiate()
		get_tree().current_scene.get_node("GameObjects").add_child(ft)
		ft.global_position = global_position + Vector2(15 if spell else -15, -56 if is_boss else -34)
		_numbers[spell] = ft
	ft.add_loss(dmg,spell)

func _update_health_bar() -> void:
	if health_bar:
		health_bar.value   = (hp / max_hp) * 100.0
		health_bar.visible = is_boss or hp < max_hp

# ─── Boss AI ─────────────────────────────────────────────────────────────────
func _boss_ai(delta: float) -> void:
	_ability_timer -= delta
	if _ability_timer > 0.0:
		return
	match boss_ability:
		"dash":
			_boss_dash()
			_ability_timer = 3.5
		"shoot":
			_boss_shoot()
			_ability_timer = 2.0
		"summon":
			_boss_summon()
			_ability_timer = 8.75 if GameManager.fidelity_mode and GameManager.guardian_overtime else 5.5
		_:
			_ability_timer = 5.0

func _boss_dash() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	# Точка приземления — за игроком, ограниченная границами арены
	var dir := (player.global_position - global_position).normalized()
	var dist := global_position.distance_to(player.global_position) + 60.0
	var target := global_position + dir * dist
	target.x = clampf(target.x, ARENA_MIN.x + HALF_BOSS.x, ARENA_MAX.x - HALF_BOSS.x)
	target.y = clampf(target.y, ARENA_MIN.y + HALF_BOSS.y, ARENA_MAX.y - HALF_BOSS.y)
	_dashing = true
	_dash_target = target
	_dash_elapsed = 0.0
	if sprite:
		sprite.modulate = Color(1.0, 0.7, 0.0)   # «зарядка»

func _update_dash(delta: float) -> void:
	_dash_elapsed += delta
	var t: float = clampf(_dash_elapsed / DASH_DURATION, 0.0, 1.0)
	global_position = global_position.lerp(_dash_target, t * 0.4)
	velocity = Vector2.ZERO
	if t >= 1.0:
		_dashing = false
		if sprite:
			sprite.modulate = _orig_color

func _boss_shoot() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var dir := (player.global_position - global_position).normalized()
	# Стреляем веером из 3 пуль
	for i in range(3):
		var angle: float = deg_to_rad(20.0) * (float(i) - 1.0)
		var bullet := ENEMY_BULLET_SCENE.instantiate()
		get_tree().current_scene.get_node("GameObjects").add_child(bullet)
		bullet.global_position = global_position
		bullet.call("setup", dir.rotated(angle), 320.0, damage * 0.8)

func _boss_summon() -> void:
	# Resolve after scene loading. Preloading our own scene is a cyclic dependency.
	var minion_scene := load("res://scenes/Enemy.tscn") as PackedScene
	var count:int=GameManager.campaign_summon_room() if GameManager.fidelity_mode else 3
	for i in range(count):
		if GameManager.fidelity_mode and GameManager.campaign_summon_room()<=0: break
		var minion := minion_scene.instantiate()
		get_tree().current_scene.get_node("GameObjects").add_child(minion)
		var angle: float = TAU * float(i) / float(count)
		minion.global_position = global_position + Vector2(cos(angle), sin(angle)) * 80.0
		# Лёгкий быстрый враг
		var w := float(GameManager.wave)
		if GameManager.fidelity_mode:
			minion.guardian_summoned=true
			minion.silhouette="light"
			minion.call("setup",10.0+1.4*w,130.0,5.0,0,0)
		else: minion.call("setup", 10.0 + 2.0 * w, 130.0, 5.0, 2, 1)
		var s := minion.get_node_or_null("Sprite") as Sprite2D
		if s:
			s.modulate = Color(0.67, 0.53, 1.0)
			if GameManager.fidelity_mode:
				s.texture=preload("res://assets/sprites/enemy_light.png")
				minion._orig_color=s.modulate
		minion.enroll()
