# WaveManager.gd
extends Node

signal wave_ended

@onready var player = $"../GameObjects/Player"
var campaign_director:Node2D
const Grid := preload("res://scripts/spells/SpatialIndex.gd")
const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")
const Bestiary:=preload("res://scripts/campaign/RealmBestiary.gd")
const Pacing:=preload("res://scripts/campaign/EncounterPacing.gd")
const REALM_TEXTURES:={
	"moon_wisp":preload("res://assets/sprites/enemy_moon_wisp.png"),
	"veil_acolyte":preload("res://assets/sprites/enemy_veil_acolyte.png"),
	"kiln_ram":preload("res://assets/sprites/enemy_kiln_ram.png"),
	"cinder_vent":preload("res://assets/sprites/enemy_cinder_vent.png"),
	"astral_watcher":preload("res://assets/sprites/enemy_astral_watcher.png"),
	"beacon_moth":preload("res://assets/sprites/enemy_beacon_moth.png")}

const TEX_FAST   := preload("res://assets/sprites/enemy_fast.png")
const TEX_LIGHT  := preload("res://assets/sprites/enemy_light.png")
const TEX_TANK   := preload("res://assets/sprites/enemy_tank.png")
const TEX_ELITE  := preload("res://assets/sprites/enemy_elite.png")
const TEX_BOSS_DASH   := preload("res://assets/sprites/boss_dash.png")
const TEX_BOSS_SHOOT  := preload("res://assets/sprites/boss_shoot.png")
const TEX_BOSS_SUMMON := preload("res://assets/sprites/boss_summon.png")
const TEX_BOSS_FINAL  := preload("res://assets/sprites/boss_final.png")

const ENEMY_TYPES := [
	{"base_hp": 18,  "hp_per_wave": 5,  "speed": 65,  "damage": 8,  "xp": 3,  "mat": 2,  "color": Color(1, 1, 1), "tex": "fast"},
	{"base_hp": 10,  "hp_per_wave": 2,  "speed": 115, "damage": 5,  "xp": 2,  "mat": 1,  "color": Color(1, 1, 1), "tex": "light"},
	{"base_hp": 45,  "hp_per_wave": 9,  "speed": 38,  "damage": 14, "xp": 5,  "mat": 4,  "color": Color(1, 1, 1), "tex": "tank"},
	{"base_hp": 110, "hp_per_wave": 22, "speed": 44,  "damage": 18, "xp": 14, "mat": 10, "color": Color(1, 1, 1), "tex": "elite"},
]

const BOSS_WAVES := [5, 10, 15, 20]
const BOSS_DEFS := [
	{"wave": 5,  "ability": "dash",   "hp_mult": 20.0, "dmg_mult": 1.6, "speed": 70.0,  "xp": 40, "mat": 25, "color": Color(1.0, 0.4, 0.4), "tex": "boss_dash"},
	{"wave": 10, "ability": "shoot",  "hp_mult": 35.0, "dmg_mult": 1.7, "speed": 50.0,  "xp": 60, "mat": 35, "color": Color(0.6, 0.4, 1.0), "tex": "boss_shoot"},
	{"wave": 15, "ability": "summon", "hp_mult": 55.0, "dmg_mult": 1.9, "speed": 55.0,  "xp": 90, "mat": 50, "color": Color(1.0, 0.6, 0.2), "tex": "boss_summon"},
	{"wave": 20, "ability": "dash",   "hp_mult": 100.0,"dmg_mult": 2.4, "speed": 95.0,  "xp": 150,"mat": 80, "color": Color(0.95, 0.1, 0.1), "tex": "boss_final"},
]

func _tex_for(name: String) -> Texture2D:
	match name:
		"fast":        return TEX_FAST
		"light":       return TEX_LIGHT
		"tank":        return TEX_TANK
		"elite":       return TEX_ELITE
		"boss_dash":   return TEX_BOSS_DASH
		"boss_shoot":  return TEX_BOSS_SHOOT
		"boss_summon": return TEX_BOSS_SUMMON
		"boss_final":  return TEX_BOSS_FINAL
	return TEX_FAST

# Арена 1300x1300
const ARENA_MIN    := Vector2(-10, -260)
const ARENA_MAX    := Vector2(1290, 1040)
const VIEW_HALF    := Vector2(640, 360)
const SPAWN_MARGIN := 80.0

var arena_rect: Rect2 = Rect2()
var _boss_spawned: bool = false
var _wave_id := -1
var age := 0
var timeout_tick := 0
var overtime := false
var _boss_completion_pending:=false
var clearing:=false
var clear_block:=""
var clear_ready_at:=-1
const CLEAR_COLLECTION_TICKS:=60
var deadlines := []
var _order := 0
const Group := preload("res://scripts/spells/MultiPrayerRuntime.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Bridge := preload("res://scripts/spells/ArenaBridge.gd")
const View := preload("res://scripts/spells/SpellView.gd")
var magic
var spell_view
var last_step_usec := 0
var campaign_rng := RandomNumberGenerator.new()
var _realm_opening_pick:=false
var _surges:Array=[]
var surge_warnings:=0
var surge_releases:=[]
var surge_birth_count:=0
var _surge_pattern:=""
var _surge_until:=0

func _ready() -> void:
	GameManager.boss_killed.connect(_on_boss_killed)
	player.survived_hit.connect(_hurt)

func _hurt() -> void:
	if magic != null: magic.hurt()

func _unhandled_input(event: InputEvent) -> void:
	if magic==null or not GameManager.live(_wave_id) or get_tree().paused: return
	if GameManager.book.loadout_mode and not GameManager.book.authored_enabled: return
	if GameManager.book.loadout_mode and event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_1 and event.keycode<=KEY_6:
		if magic.select_slot(event.keycode-KEY_1): get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("switch_spell") and magic.switch_mode():
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cast_spell"):
		magic.invoke()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_PAUSED] and magic != null:
		magic.clear_input()

func seconds_left() -> float:
	# The boss timer still rolls its scheduling deadline forward. Once
	# time is up, the HUD shows the objective, never another countdown.
	if overtime: return 0.0
	return maxf(0.0, (timeout_tick - age) / 60.0)

func _schedule(kind: String, delay: int, data := {}) -> void:
	_order += 1
	deadlines.append({"kind": kind, "due": age + delay, "serial": _order,
		"run": GameManager.run_id, "generation": _wave_id, "data": data})

func _interval() -> int:
	if GameManager.fidelity_mode:
		var factor:=Pacing.ordinary_interval_factor(GameManager.wave,GameManager.is_hard_mode(),_boss_spawned)
		return ceili(GameManager.get_spawn_interval()*60.0*factor)
	# The inherited cadence is 1.20 - 0.04 seconds per wave, minimum 0.30.
	return ceili(maxi(30, 120 - GameManager.wave * 4) * 60 / 100.0)

func _campaign_reinforcement_batch() -> int:
	if overtime or clearing:return 0
	return Pacing.ordinary_batch(GameManager.wave,GameManager.is_hard_mode(),_boss_spawned)

func _campaign_room_after_pending()->int:
	var pending:int=deadlines.filter(func(d):return d.kind=="birth" and not d.data.boss).size()
	return maxi(0,GameManager.campaign_spawn_room()-pending)

func _schedule_surges()->void:
	_surges=Pacing.burst_schedule(GameManager.wave,GameManager.is_hard_mode()) if GameManager.fidelity_mode else []
	surge_warnings=0
	surge_releases.clear()
	surge_birth_count=0
	_surge_pattern=""
	_surge_until=0
	for i in _surges.size():
		var pulse:Dictionary=_surges[i].duplicate()
		pulse.index=i
		_schedule("surge_warning",pulse.warning_tick,pulse)
		_schedule("surge_batch",pulse.release_tick,pulse)

func active_surge_pattern()->String:
	return _surge_pattern if GameManager.fidelity_mode and not clearing and GameManager.game_state=="fight" and age<_surge_until else ""

func surge_warning_active()->bool:
	if not GameManager.fidelity_mode or not GameManager.live(_wave_id) or active_surge_pattern()=="":return false
	for pulse in _surges:
		if age>=pulse.warning_tick and age<pulse.release_tick:return true
	return false

func surge_status()->String:
	if clearing or _surges.is_empty() or GameManager.game_state!="fight":return ""
	for record in surge_releases:
		if age>=record.release_tick and age<record.release_tick+Pacing.BIRTH_WARNING_TICKS:
			return "Surge held · arena full" if record.queued==0 else "MEGAWAVE · %d warned arrivals!"%record.queued
	return Pacing.pulse_status(GameManager.wave,age,GameManager.is_hard_mode())

func _release_surge(pulse:Dictionary)->void:
	if not GameManager.fidelity_mode or clearing or overtime or GameManager.wave%5!=3:return
	var count:=0
	if age+Pacing.BIRTH_WARNING_TICKS<timeout_tick:
		count=mini(int(pulse.count),_campaign_room_after_pending())
		for i in count:
			var side:=0 if pulse.pattern=="west" else (1 if pulse.pattern=="east" else i%2)
			_prepare_spawn(false,side,pulse.index)
	surge_releases.append({"index":pulse.index,"release_tick":pulse.release_tick,"pattern":pulse.pattern,"requested":pulse.count,"queued":count})
	if count<=0:_surge_pattern=""

func _can_ordinary_birth() -> bool:
	return not GameManager.fidelity_mode or (not clearing and not overtime and GameManager.campaign_spawn_room()>0)

func start_wave(rect: Rect2) -> void:
	clearing=false
	clear_block=""
	clear_ready_at=-1
	GameManager.campaign_clearing=false
	assert(Engine.physics_ticks_per_second == 60)
	_wave_id = GameManager.wave_id
	if GameManager.fidelity_mode:
		var effects:=get_tree().get_first_node_in_group("campaign_combat_fx")
		if is_instance_valid(effects):effects.begin(GameManager.run_id,_wave_id)
	arena_rect = rect
	campaign_rng.seed=GameManager.run_seed+GameManager.wave*190081
	_realm_opening_pick=false
	overtime = false
	GameManager.guardian_overtime=false
	if GameManager.fidelity_mode: GameManager.guardian_reserved=GameManager.wave in BOSS_WAVES
	var unarmed := not GameManager.book.loadout_mode and GameManager.wave in BOSS_WAVES and GameManager.player_weapons.is_empty()
	player.set_loan(unarmed,unarmed and not GameManager.book.can_hurt_boss_alone())
	if GameManager.book.loadout_mode and not GameManager.book.all_spells().is_empty():
		magic = Group.new(GameManager.book.all_spells(),player,_wave_id)
		player.defense=magic
	elif GameManager.book.equipped != null:
		magic = Runtime.new(GameManager.book.equipped, Bridge.new(player, _wave_id))
		player.defense = magic
		spell_view = View.new()
		spell_view.name = "SpellView"
		player.get_parent().add_child(spell_view)
		spell_view.setup(magic, GameManager.reduced_motion)
	_boss_spawned = false
	age = 0
	_order = 0
	deadlines.clear()
	timeout_tick = int(GameManager.get_wave_duration() * 60)
	_schedule("spawn", _interval())
	_schedule_surges()
	if GameManager.wave in BOSS_WAVES:
		_schedule("boss",ceili(timeout_tick/3.0) if GameManager.fidelity_mode else (30 if GameManager.wave == 20 else ceili(timeout_tick / 2.0)))

func stop_wave() -> void:
	clearing=false
	clear_block=""
	clear_ready_at=-1
	GameManager.campaign_clearing=false
	_boss_completion_pending=false
	GameManager.guardian_overtime=false
	GameManager.guardian_reserved=false
	_wave_id = -1
	_surge_pattern=""
	_surge_until=0
	player.defense = null
	player.set_loan(false)
	deadlines.clear()
	if magic != null:
		if GameManager.game_state in ["fight","shop"]:
			GameManager.book.last_wave = {"casts":magic.stats.casts,"damage":magic.stats.damage,
				"kills":magic.stats.kills,"healing":magic.stats.healing,"catches_hp":magic.stats.blocked}
		magic.stop()
	magic = null
	if is_instance_valid(spell_view): spell_view.queue_free()
	spell_view = null

func _physics_process(delta: float) -> void:
	if not GameManager.live(_wave_id): return
	if _boss_completion_pending:
		if GameManager.book.pending()==0: _finish_boss_wave()
		return
	var started := Time.get_ticks_usec()
	age += 1
	GameManager.active_tick += 1
	var before: Vector2 = player.global_position
	if magic != null: magic.before_movement()
	player.advance(delta)
	if GameManager.fidelity_mode and is_instance_valid(campaign_director):
		campaign_director.advance_vigil()
		if not GameManager.live(_wave_id):return
	if GameManager.fidelity_mode and GameManager.book.loadout_mode and magic!=null:magic.note_player_motion(before,player.global_position)
	if magic!=null:
		magic.world.caster = player.global_position
		magic.move_player()
	for drop in get_tree().get_nodes_in_group("drops"):
		if drop.advance(delta,player) and magic!=null: magic.collected(drop.serial)
	GameManager.grid.clear()
	for enemy in GameManager.enemies.values():
		if not GameManager.live(_wave_id): return
		var from:Vector2=enemy.global_position
		enemy.advance(delta, player)
		if not GameManager.live(_wave_id): return
		# Native actual before/after movement, not intended velocity or
		# displacement from another spell's prior finish phase.
		if GameManager.fidelity_mode and GameManager.book.loadout_mode and magic!=null:magic.note_enemy_motion(enemy,from)
		if enemy.targetable():
			GameManager.grid.insert(enemy.serial, enemy.previous, enemy.global_position, 40.0 if enemy.is_boss else 16.0)
	player._handle_shooting(delta)
	var contacts := []
	var guns := get_tree().get_nodes_in_group("player_bullets")
	var hostile := get_tree().get_nodes_in_group("enemy_bullets")
	for shot in guns: shot.stage(delta, contacts)
	if magic != null:
		magic.stage(before, contacts)
		if not GameManager.book.loadout_mode and magic.last_launch.get("tick", -2) == magic.tick:
			GameManager.book.witness(magic.last_launch, GameManager.book.equipped)
	for shot in hostile: shot.stage(delta, before, player.global_position, contacts, magic)
	contacts.sort_custom(func(a,b):
		if Grid.order(a,b): return true
		if Grid.order(b,a): return false
		return a.get("prayer_slot",-1)<b.get("prayer_slot",-1))
	for item in contacts:
		if not GameManager.live(_wave_id) or _boss_completion_pending: return
		match item.kind:
			"gun":
				var paid: Dictionary = item.shot.commit(item.target)
				if magic!=null: magic.weapon_hit(paid)
			"hostile":
				if item.shot.claim(): player.take_damage(item.shot.damage)
			_:
				if magic != null: magic.resolve(item)
	if not GameManager.live(_wave_id) or _boss_completion_pending: return
	for shot in guns + hostile:
		if shot.lifetime <= 0.000001: shot.queue_free()
	for enemy in GameManager.enemies.values():
		enemy.previous = enemy.global_position
	if magic != null:
		magic.finish()
		if is_instance_valid(spell_view): spell_view.consume()
	if not GameManager.live(_wave_id): return
	GameManager.arena_facts.clear()
	_deliver()
	last_step_usec = Time.get_ticks_usec() - started

func _ordinary_survivor(enemy)->bool:
	return is_instance_valid(enemy) and enemy.generation==_wave_id and enemy.serial!=0 and not enemy.is_boss and not enemy.guardian_summoned and not enemy.is_dying and not enemy.is_queued_for_deletion() and enemy.hp>0

func clear_population()->Vector2i:
	# Visible active adversaries (x), original surviving bodies (y).
	# Temporary charm/hold never counts as an active foe or a defeat; wait
	# for its real release rather than paying or deleting it as a kill.
	var pop:=Vector2i.ZERO
	for enemy in GameManager.enemies.values():
		if not _ordinary_survivor(enemy):continue
		pop.y+=1
		if enemy.targetable():pop.x+=1
	return pop

func clear_target_position()->Vector2:
	if not clearing:return Vector2.INF
	var nearest:Vector2=Vector2.INF
	var best:=INF
	var serial:=0
	for enemy in GameManager.enemies.values():
		if not _ordinary_survivor(enemy) or not enemy.targetable():continue
		var d:float=player.global_position.distance_squared_to(enemy.global_position)
		if d<best or (is_equal_approx(d,best) and enemy.serial<serial):
			nearest=enemy.global_position;best=d;serial=enemy.serial
	return nearest

func _begin_clear()->void:
	clearing=true
	GameManager.campaign_clearing=true
	clear_block=""
	clear_ready_at=-1
	_surge_pattern=""
	_surge_until=0
	# No queued births or surge deadlines survive the non-boss timer.
	for item in deadlines:
		if item.kind=="birth":
			var marker=item.data.get("indicator")
			if is_instance_valid(marker):marker.queue_free()
	deadlines.clear()

func _finish_clear_if_ready()->void:
	if not GameManager.live(_wave_id) or player.is_dead:return
	var pop:=clear_population()
	if pop.y>0:
		clear_ready_at=-1
		var operational:=false
		if magic!=null and GameManager.book.loadout_mode:
			for runtime in magic.runtimes:
				if not runtime.stopped and runtime.spell.bounds.damage>0 and runtime.spell.trigger!="weapon_hit":operational=true;break
		elif magic!=null:operational=not magic.stopped and magic.spell.bounds.damage>0 and magic.spell.trigger!="weapon_hit"
		clear_block="no_damage" if not GameManager.book.has_attack() or not operational else ""
		return
	if GameManager.campaign_ordinary_kills<=0:
		# An impossible or empty no-defeat trial is not victory. The existing
		# pause/return confirmation provides an honest exit without loot.
		clear_block="no_kills"
		return
	if clear_ready_at<0:clear_ready_at=age+CLEAR_COLLECTION_TICKS
	if age<clear_ready_at:return
	stop_wave()
	wave_ended.emit()

func _deliver() -> void:
	# A reward earned on the last tick still belongs to this trial.
	# Finish its modal before carrying out the due transition.
	if GameManager.fidelity_mode and GameManager.book.pending()>0:return
	if GameManager.fidelity_mode and GameManager.wave not in BOSS_WAVES and age>=timeout_tick:
		if not clearing:_begin_clear()
		_finish_clear_if_ready()
		return
	if age >= timeout_tick:
		if GameManager.wave not in BOSS_WAVES:
			stop_wave()
			wave_ended.emit()
			return
		overtime = true
		if GameManager.fidelity_mode: GameManager.guardian_overtime=true
		timeout_tick += int(GameManager.get_wave_duration()*60)
	# All entries are registered in stable serial order. New entries have a
	# strictly positive delay, so never deliver them during the creating pass.
	for item in deadlines.duplicate():
		if not GameManager.live(_wave_id): return
		if item.due > age: continue
		deadlines.erase(item)
		if item.generation != _wave_id or item.run != GameManager.run_id: continue
		match item.kind:
			"spawn":
				if not GameManager.fidelity_mode:
					for i in 1 + floori(GameManager.wave / 6.0): _prepare_spawn()
					_schedule("spawn", _interval())
				elif not overtime and age+51<timeout_tick:
					var batch := _campaign_reinforcement_batch()
					for i in mini(batch,_campaign_room_after_pending()):
						_prepare_spawn()
					_schedule("spawn",_interval())
			"surge_warning":
				if GameManager.fidelity_mode and not overtime:
					surge_warnings+=1
					_surge_pattern=item.data.pattern
					_surge_until=item.data.release_tick+Pacing.BIRTH_WARNING_TICKS
					AudioBus.play_campaign("surge_warning")
			"surge_batch": _release_surge(item.data)
			"boss": _prepare_spawn(true)
			"birth":
				item.data.indicator.queue_free()
				if item.data.boss: _spawn_boss(item.data.pos, item.data.type)
				elif _can_ordinary_birth():
					var before_count:int=GameManager.enemies.size()
					_do_spawn(item.data.pos,item.data.type)
					if item.data.get("surge",-1)>=0 and GameManager.enemies.size()>before_count:surge_birth_count+=1

func _prepare_spawn(boss := false, forced_side:=-1, surge_index:=-1) -> void:
	if GameManager.fidelity_mode and clearing:return
	if boss and _boss_spawned: return
	var pos := _random_offscreen_pos(forced_side)
	var warning := SpawnIndicator.new()
	warning.born = age
	warning.surge=surge_index>=0
	warning.clock = self
	warning.z_index = 4
	get_parent().get_node("GameObjects").add_child(warning)
	warning.global_position = pos
	var t: Dictionary
	if boss:
		_boss_spawned = true
		# A warning starts the quieter guardian phase immediately, rather
		# than letting an already queued fast-cadence spawn slip through.
		if GameManager.fidelity_mode:
			for item in deadlines:
				if item.kind=="spawn": item.due=maxi(item.due,age+_interval())
			AudioBus.play_campaign("guardian_arrive")
		warning.radius = 60.0
		t = _find_boss_def(GameManager.wave)
	else:
		if GameManager.fidelity_mode:
			t=_campaign_pick()
		else:
			t = ENEMY_TYPES[randi() % (4 if GameManager.wave >= 5 else 3)]
	_schedule("birth", 90 if boss else 51, {"boss": boss, "indicator": warning, "pos": pos, "type": t,"surge":surge_index})

func _realm_count(id:String)->int:
	var count:=0
	for enemy in GameManager.enemies.values():
		if is_instance_valid(enemy) and enemy.realm_kind==id:count+=1
	for item in deadlines:
		if item.kind=="birth" and not item.data.boss and item.data.type.get("realm_kind","")==id:count+=1
	return count

func _campaign_pick()->Dictionary:
	var map_id:String=GameManager.selected_map
	var wave:int=GameManager.wave
	var hard:bool=GameManager.is_hard_mode()
	var weights:Array=[3,3,1,0] if map_id=="cloister" else ([2,2,4,0] if map_id=="foundry" else [3,2,2,1])
	if wave>=5:weights[3]+=1+floori(wave/8.0)
	if wave%5==2:weights[1]+=4
	if wave%5==4:weights[2]+=3
	var defs:Array=ENEMY_TYPES.duplicate()
	for def in Bestiary.entries(map_id):
		var weight:=Bestiary.weight(def,wave,hard,_boss_spawned,_realm_count(def.realm_kind))
		defs.append(def)
		weights.append(weight)
	# Every trial begins with an identifiable local creature (if room). The
	# rest substitute weighted local fauna for common births, never free mobs.
	if not _realm_opening_pick:
		for i in range(ENEMY_TYPES.size(),defs.size()):
			if weights[i]>0:
				_realm_opening_pick=true
				return defs[i]
	var total:=0
	for w in weights:total+=w
	var roll:=campaign_rng.randi_range(0,total-1)
	for i in weights.size():
		if roll<weights[i]:return defs[i]
		roll-=weights[i]
	return ENEMY_TYPES[0]

func _do_spawn(pos: Vector2, t: Dictionary) -> void:
	var enemy := ENEMY_SCENE.instantiate()
	get_parent().get_node("GameObjects").add_child(enemy)
	var hp: float = float(t["base_hp"]) + float(t["hp_per_wave"]) * float(GameManager.wave)
	if GameManager.fidelity_mode: hp=(float(t["base_hp"])+float(t["hp_per_wave"])*float(GameManager.wave)*0.63)*float(GameManager.Campaign.get_map(GameManager.selected_map).scale)
	enemy.setup(hp, float(t["speed"]) + float(GameManager.wave) * 2.0, float(t["damage"]), int(t["xp"]), int(t["mat"]))
	var realm_id:String=t.get("realm_kind","") if GameManager.fidelity_mode else ""
	if realm_id!="":enemy.setup_realm(realm_id)
	var sprite := enemy.get_node("Sprite") as Sprite2D
	if sprite:
		sprite.texture = REALM_TEXTURES.get(realm_id,_tex_for(String(t.get("tex", "fast"))))
		sprite.modulate = t["color"]
		enemy._orig_color = sprite.modulate
	enemy.global_position = pos

	enemy.silhouette = t.get("tex", "fast")
	enemy.enroll()

func _spawn_boss(pos: Vector2, def: Dictionary) -> void:
	var enemy := ENEMY_SCENE.instantiate()
	get_parent().get_node("GameObjects").add_child(enemy)
	var base_t = ENEMY_TYPES[0]
	var hp: float = float(base_t["base_hp"]) * float(def["hp_mult"]) + float(GameManager.wave) * 40.0
	if GameManager.fidelity_mode: hp=float([280,500,750,1160][floori(GameManager.wave/5.0)-1])*float(GameManager.Campaign.get_map(GameManager.selected_map).scale)
	var dmg: float = float(base_t["damage"]) * float(def["dmg_mult"])
	enemy.setup_boss(hp, float(def["speed"]), dmg, int(def["xp"]), int(def["mat"]), String(def["ability"]))
	var sprite := enemy.get_node("Sprite") as Sprite2D
	if sprite:
		sprite.texture = _tex_for(String(def.get("tex", "boss_dash")))
		sprite.modulate = Color.WHITE if GameManager.fidelity_mode else def["color"]
		enemy._orig_color = sprite.modulate
	enemy.global_position = pos
	enemy.enroll()
	if GameManager.fidelity_mode:
		var effects:=get_tree().get_first_node_in_group("campaign_combat_fx")
		if is_instance_valid(effects):effects.guardian_arrival(_wave_id,enemy)

static func _find_boss_def(w: int) -> Dictionary:
	for d in BOSS_DEFS:
		if int(d["wave"]) == w:
			return d
	return {}

func _on_boss_killed(_ability: String) -> void:
	if not GameManager.live(_wave_id):
		return
	if GameManager.fidelity_mode and GameManager.book.pending()>0:
		_boss_completion_pending=true
		return
	_finish_boss_wave()

func _finish_boss_wave()->void:
	if GameManager.wave == 20:
		stop_wave()
		GameManager.game_won.emit()
	elif GameManager.wave in BOSS_WAVES:
		stop_wave()
		wave_ended.emit()

func _random_offscreen_pos(forced_side:=-1) -> Vector2:
	var player_pos := Vector2(640, 390)
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var p := players[0] as Node2D
		if p != null and is_instance_valid(p): player_pos = p.global_position

	if GameManager.fidelity_mode:
		var best:=Vector2.ZERO
		var distance:= -1.0
		for i in 12:
			var side:=forced_side if forced_side>=0 else campaign_rng.randi_range(0,3)
			var p:=Vector2(campaign_rng.randf_range(ARENA_MIN.x+40,ARENA_MAX.x-40),campaign_rng.randf_range(ARENA_MIN.y+40,ARENA_MAX.y-40))
			match side:
				0:p.x=ARENA_MIN.x+40
				1:p.x=ARENA_MAX.x-40
				2:p.y=ARENA_MIN.y+40
				3:p.y=ARENA_MAX.y-40
			var d:=p.distance_to(player_pos)
			if d>distance:
				best=p
				distance=d
			if d>410 and d<780: return p
		return best

	var cam_left   := player_pos.x - VIEW_HALF.x - SPAWN_MARGIN
	var cam_right  := player_pos.x + VIEW_HALF.x + SPAWN_MARGIN
	var cam_top    := player_pos.y - VIEW_HALF.y - SPAWN_MARGIN
	var cam_bottom := player_pos.y + VIEW_HALF.y + SPAWN_MARGIN

	var ax1 := ARENA_MIN.x + 30.0
	var ax2 := ARENA_MAX.x - 30.0
	var ay1 := ARENA_MIN.y + 30.0
	var ay2 := ARENA_MAX.y - 30.0

	var side := randi() % 4
	var x: float; var y: float
	match side:
		0: x = randf_range(maxf(ax1, cam_left - SPAWN_MARGIN * 2.0), minf(ax2, cam_left));    y = randf_range(ay1, ay2)
		1: x = randf_range(maxf(ax1, cam_right), minf(ax2, cam_right + SPAWN_MARGIN * 2.0));  y = randf_range(ay1, ay2)
		2: x = randf_range(ax1, ax2); y = randf_range(maxf(ay1, cam_top - SPAWN_MARGIN * 2.0), minf(ay2, cam_top))
		3: x = randf_range(ax1, ax2); y = randf_range(maxf(ay1, cam_bottom), minf(ay2, cam_bottom + SPAWN_MARGIN * 2.0))
	return Vector2(clampf(x, ax1, ax2), clampf(y, ay1, ay2))


class SpawnIndicator extends Node2D:
	var radius := 22.0
	var surge:=false
	var born := 0
	var clock: Node

	func _draw() -> void:
		if not is_instance_valid(clock): return
		var progress := clampf((clock.age-born)/(90.0 if radius>22 else 51.0),0.0,1.0)
		var fill := Color("ff4359")
		fill.a = 0.18 + progress*0.20
		draw_circle(Vector2.ZERO,radius,fill)
		draw_arc(Vector2.ZERO,radius,0,TAU,40,Color("672438"),4)
		draw_arc(Vector2.ZERO,radius,0,TAU,40,Color("ff6e60"),1.5)
		draw_arc(Vector2.ZERO,radius,-PI/2,-PI/2+TAU*progress,40,Color("fff2c9"),3.0)
		var r := 6.0 if GameManager.reduced_motion else 4.0+progress*4.0
		for side in [-1,1]:
			draw_line(Vector2(-r,r*side),Vector2(r,-r*side),Color("fff2c9"),2.5)
		if radius>22 and GameManager.fidelity_mode:
			for i in 4:
				var axis:=Vector2.from_angle(-PI/2+TAU*i/4.0)
				var at:=axis*(radius+9)
				var side:=axis.orthogonal()*5
				draw_polyline(PackedVector2Array([at-axis*5,at+side,at+axis*5,at-side,at-axis*5]),Color("fff2c9"),2,true)
		if surge:
			# Nested diamond distinguishes a warned surge birth without color.
			var d:=radius+6.0
			draw_polyline(PackedVector2Array([Vector2.UP*d,Vector2.RIGHT*d,Vector2.DOWN*d,Vector2.LEFT*d,Vector2.UP*d]),Color("fff2c9"),2.0,true)

	func _process(_delta: float) -> void:
		queue_redraw()
