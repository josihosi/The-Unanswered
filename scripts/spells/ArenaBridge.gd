extends "res://scripts/spells/Battlefield.gd"
## Refresh once per tick, then recheck the living target at every mutation.
var _generation := -1
var _normal_alpha := 1.0
var _player: CharacterBody2D

func _init(player: CharacterBody2D, generation: int) -> void:
	_player = player
	_generation = generation
	run_seed = GameManager.run_seed
	grid = GameManager.grid
	materials = GameManager.material_positions
	recovery = GameManager.recovery
	facts = GameManager.arena_facts
	caster = player.global_position
	before = caster
	refresh()

func valid() -> bool:
	return active and GameManager.live(_generation) and is_instance_valid(_player) and not _player.is_dead

func hide_owner(value: bool) -> void:
	if value==concealed: return
	super.hide_owner(value)
	if not is_instance_valid(_player) or not is_instance_valid(_player.sprite): return
	if value: _normal_alpha = _player.sprite.self_modulate.a
	_player.sprite.self_modulate.a = _normal_alpha * (0.26 if value else 1.0)

func prepare() -> void:
	refresh()

func complete() -> void:
	before = caster

func refresh() -> void:
	stamp = GameManager.active_tick
	heading = _player.last_direction
	caster = _player.global_position
	hp = GameManager.player_stats.hp
	max_hp = GameManager.player_stats.max_hp
	focus = _player.aim_position()
	aim = caster.direction_to(focus)
	if aim.is_zero_approx(): aim = _player.last_direction
	for id in foes.keys():
		if not GameManager.enemies.has(id): foes.erase(id)
	for id in GameManager.enemies:
		var enemy = GameManager.enemies[id]
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.is_dying:
			foes.erase(id)
			continue
		if not foes.has(id): add(id, enemy.global_position, enemy.hp, enemy.is_boss)
		var f: Dictionary = foes[id]
		f.previous = enemy.previous
		f.pos = enemy.global_position
		f.hp = enemy.hp
		f.damage = enemy.damage
		f.max_hp = enemy.max_hp
		f.held = enemy.held
		f.silhouette = enemy.silhouette
	if GameManager.book.loadout_mode and not GameManager.book.authored_enabled:
		# Normal campaign automatic deliveries use actual enemy targeting,
		# not an unobserved pointer. Match native proof nearest selection.
		var nearest:=0
		var best:=480.0*480.0
		for id in foes:
			if not targetable(id):continue
			var d:float=caster.distance_squared_to(foes[id].pos)
			if d<best or (is_equal_approx(d,best) and (nearest==0 or id<nearest)):
				best=d
				nearest=id
		focus=foes[nearest].pos if nearest!=0 else caster+heading*120.0
		aim=caster.direction_to(focus)
		if aim.is_zero_approx():aim=heading

func targetable(id: int) -> bool:
	if not valid() or not super.targetable(id): return false
	var enemy = GameManager.enemies.get(id)
	return is_instance_valid(enemy) and enemy.targetable()

func hit(id: int, damage: int, packet := 0, source := 0, credit := "spell") -> Dictionary:
	if not targetable(id): return {"accepted": false}
	var receipt: Dictionary = GameManager.enemies[id].take_hit(damage, true, packet, source, credit, true)
	if not valid() or not receipt.accepted: return receipt
	if receipt.killed:
		foes.erase(id)
	else:
		foes[id].hp = receipt.after
	return receipt

func settled(receipt: Dictionary) -> void:
	# The death and rewards have happened. End the wave synchronously,
	# after the finishing HP loss has reached the spell's own totals.
	if receipt.has("finish_boss") and valid():
		GameManager.boss_killed.emit(receipt.finish_boss)

func heal(amount: float) -> float:
	if not valid(): return 0.0
	var before := float(GameManager.player_stats.hp)
	_player.heal(amount)
	hp = GameManager.player_stats.hp
	return hp - before

func move_owner(at: Vector2) -> void:
	if not valid(): return
	super.move_owner(at)
	_player.global_position = caster

func exchange(id: int) -> bool:
	if not super.exchange(id): return false
	var enemy = GameManager.enemies[id]
	enemy.global_position = foes[id].pos
	enemy.previous = enemy.global_position
	return true

func claim_material(id: int, at: Vector2, radius: int) -> Dictionary:
	if not valid() or not materials.has(id) or at.distance_to(materials[id])>radius: return {}
	var drop = GameManager.material_drops.get(id)
	if not is_instance_valid(drop) or drop.serial!=id or drop.generation!=_generation: return {}
	var position: Vector2 = drop.global_position
	if at.distance_to(position)>radius or not drop.claim(): return {}
	return {"pos":position}

func displace(id: int, delta: Vector2) -> float:
	if not targetable(id): return 0.0
	var enemy = GameManager.enemies[id]
	enemy.displace(delta)
	var old: Vector2 = foes[id].pos
	foes[id].pos = enemy.global_position
	return old.distance_to(foes[id].pos)

func hold(id: int, held: bool, pos: Vector2) -> bool:
	if not valid() or not GameManager.enemies.has(id) or not super.hold(id, held, pos):
		return false
	var enemy = GameManager.enemies[id]
	enemy.held = held
	enemy.visible = not held
	enemy.damage_timer = 0.0
	if not held:
		enemy.global_position = foes[id].pos
		enemy.previous = enemy.global_position
	return true

func control(id: int, slow: float, stagger: bool) -> void:
	if not valid() or not GameManager.enemies.has(id): return
	super.control(id, slow, stagger)
	var enemy = GameManager.enemies[id]
	enemy.slow_factor = 1.0 - slow / 100.0
	enemy.immobilized = stagger

func direct(id: int, order: String, direction: Vector2) -> void:
	if not foes.has(id) or foes[id].boss: return
	super.direct(id,order,direction)
	var enemy = GameManager.enemies.get(id)
	if not is_instance_valid(enemy) or enemy.generation!=_generation: return
	enemy.apply_order(order,direction)
