extends Node
## Controlled native behavior fixtures. Actual spawned enemies and hero damage,
## map interactions and wave routing; not a natural full-run or model output.
const Bestiary:=preload("res://scripts/campaign/RealmBestiary.gd")
const EnemyScene:=preload("res://scenes/Enemy.tscn")
var main
var player
var director
var waves
var failures:=0
var checks:=0
func check(ok:bool,message:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func clear_enemies()->void:
	for e in GameManager.enemies.values():
		GameManager.enemies.erase(e.serial)
		e.queue_free()
	for item in waves.deadlines:
		if item.kind=="birth" and is_instance_valid(item.data.indicator):item.data.indicator.queue_free()
	waves.deadlines.clear()
func setup_map(id:String,wave:=3,hard:=false)->void:
	clear_enemies()
	GameManager.fidelity_mode=true
	# Controlled fixture owns in-memory unlock prerequisites only, never save.
	GameManager.completed_maps=["cloister","foundry","observatory"]
	GameManager.selected_map=id
	GameManager.selected_difficulty="hard" if hard else "normal"
	GameManager.selected_character="pilgrim"
	GameManager.reset()
	GameManager.wave=wave
	GameManager.begin_fight()
	GameManager.player_stats.max_hp=1000
	GameManager.player_stats.hp=1000.0
	GameManager.player_stats.armor=0
	GameManager.player_stats.dodge=0.0
	player.is_dead=false
	player.defense=null
	player.global_position=director.CENTER
	director.start_run()
	director.begin_wave()
	waves._wave_id=GameManager.wave_id
	waves.age=0
	waves.timeout_tick=6000
	waves._boss_spawned=false
	waves.overtime=false
	waves._realm_opening_pick=false
	waves.campaign_rng.seed=18027
func definition(id:String)->Dictionary:
	for def in Bestiary.entries(GameManager.selected_map):
		if def.realm_kind==id:return def
	return {}
func spawn(id:String,at:Vector2):
	var recipe:=definition(id)
	waves._do_spawn(at,recipe)
	var e=GameManager.enemies.values().back()
	check(e.realm_kind==id and e.silhouette==recipe.tex and e.sprite.texture.resource_path.ends_with("enemy_"+id+".png"),"actual native spawn assigns "+id+" original art and existing receipt archetype")
	return e
func tick(e,n:int)->void:
	for i in n:e.advance(1.0/60.0,player)
func _run()->void:
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	player=main.player
	director=main.director
	waves=main.wave_manager
	var center:Vector2=director.CENTER
	setup_map("cloister")
	var wisp=spawn("moon_wisp",center)
	player.global_position=center+Vector2(240,0)
	tick(wisp,24)
	check(wisp.global_position.x>center.x and absf(wisp.global_position.y-center.y)>2 and wisp.targetable(),"wisp genuinely weaves laterally while pursuing; remains spell-targetable")
	var health:float=wisp.hp
	var receipt:Dictionary=wisp.take_hit(2.0,true,9,1,"spell")
	check(receipt.accepted and receipt.applied==2 and receipt.silhouette=="light" and wisp.hp==health-2,"same actual spell HP receipt and archetype for moving realm foe")
	clear_enemies()
	var acolyte=spawn("veil_acolyte",center)
	player.global_position=center+Vector2(65,0)
	tick(acolyte,1)
	check(acolyte.realm_ai.stage=="warning" and acolyte.realm_ai.windups==1 and GameManager.player_stats.hp==1000.0,"acolyte stops and visibly winds up before any pulse damage")
	tick(acolyte,30)
	player.global_position=center+Vector2(115,0)
	tick(acolyte,30)
	check(GameManager.player_stats.hp==1000.0 and acolyte.realm_ai.hits==0,"moving outside the marked vow radius genuinely dodges pulse")
	clear_enemies()
	acolyte=spawn("veil_acolyte",center)
	player.global_position=center+Vector2(65,0)
	tick(acolyte,65)
	check(acolyte.realm_ai.hits==1 and acolyte.realm_ai.attempts==1 and GameManager.player_stats.hp==991.0,"one actual vow pulse applies nine damage, no contact double-hit")
	clear_enemies()
	acolyte=spawn("veil_acolyte",center)
	player.global_position=center+Vector2(65,0)
	tick(acolyte,1)
	acolyte.immobilized=true
	tick(acolyte,60)
	check(acolyte.realm_ai.interruptions==1 and acolyte.realm_ai.stage=="approach" and GameManager.player_stats.hp==991.0,"native hard-control interrupts and cannot release an invisible delayed pulse")
	clear_enemies()
	acolyte=spawn("veil_acolyte",center)
	tick(acolyte,1)
	acolyte.apply_order("charm",Vector2.ZERO)
	tick(acolyte,60)
	check(acolyte.realm_ai.interruptions==1 and not acolyte.targetable() and GameManager.player_stats.hp==991.0,"charmed realm enemy cannot execute its former attack")
	clear_enemies()
	acolyte=spawn("veil_acolyte",center)
	tick(acolyte,1)
	acolyte.held=true
	tick(acolyte,60)
	check(acolyte.realm_ai.interruptions==1 and not acolyte.targetable() and acolyte.realm_ai.hits==0,"held enemy cannot complete a prior warning")
	clear_enemies()
	acolyte=spawn("veil_acolyte",center)
	tick(acolyte,1)
	acolyte.displace(Vector2(-30,0))
	tick(acolyte,1)
	check(acolyte.realm_ai.interruptions==1 and acolyte.realm_ai.stage=="approach","real prayer displacement can interrupt a pinned warning")
	setup_map("foundry")
	var ram=spawn("kiln_ram",center)
	player.global_position=center+Vector2(130,0)
	tick(ram,1)
	var locked:Vector2=ram.realm_ai.destination
	check(ram.realm_ai.stage=="warning" and locked.is_equal_approx(center+Vector2(180,0)),"ram locks a genuine fixed charge lane during warning")
	player.global_position=center+Vector2(120,100)
	tick(ram,95)
	check(ram.realm_ai.hits==0 and GameManager.player_stats.hp==1000.0 and absf(ram.global_position.y-center.y)<1.0,"sidestep fixed charge dodges, no homing")
	clear_enemies()
	ram=spawn("kiln_ram",center)
	player.global_position=center+Vector2(130,0)
	tick(ram,105)
	check(ram.realm_ai.hits==1 and ram.realm_ai.attempts==1 and GameManager.player_stats.hp==988.0,"swept charge crosses hero once and applies native damage once")
	var normal_distance:float=ram.global_position.distance_to(center)
	clear_enemies()
	ram=spawn("kiln_ram",center)
	player.global_position=center+Vector2(130,0)
	ram.slow_factor=0.5
	tick(ram,105)
	check(ram.global_position.distance_to(center)<normal_distance*0.7 and ram.realm_ai.hits==0 and GameManager.player_stats.hp==988.0,"existing slow status genuinely reduces charge distance and allows escape")
	clear_enemies()
	var vent_pos:Vector2=center+director.map.valve+Vector2(0,50)
	var vent=spawn("cinder_vent",vent_pos)
	player.global_position=center+director.map.valve
	director.clock=5.2
	tick(vent,1)
	check(vent.realm_ai.stage=="warning" and director.heat_warning_at(vent.global_position),"vent uses actual active copper lane warning")
	var before_quench:float=GameManager.player_stats.hp
	check(director.interact() and director.suppression>0,"actual local valve interaction cools conduit")
	tick(vent,1)
	check(vent.realm_ai.interruptions==1 and vent.realm_ai.stage=="approach" and vent.realm_ai.hits==0 and GameManager.player_stats.hp==before_quench,"quenching real valve interrupts vent windup before damage")
	# Cooling is not invulnerability to the still-living foe's contact attack.
	player.global_position+=Vector2(160,0)
	tick(vent,59)
	check(vent.realm_ai.hits==0 and GameManager.player_stats.hp==before_quench,"interrupted vent cannot deliver a delayed pulse after quench")
	clear_enemies()
	vent=spawn("cinder_vent",center)
	player.global_position=center+Vector2(60,0)
	director.suppression=0.0
	director.clock=5.2
	tick(vent,1)
	check(vent.realm_ai.stage=="approach" and not director.heat_warning_at(vent.global_position),"vent outside active lane cannot emit pulse")
	clear_enemies()
	vent=spawn("cinder_vent",vent_pos)
	player.global_position=center+director.map.valve
	var before_vent:float=GameManager.player_stats.hp
	tick(vent,60)
	check(vent.realm_ai.hits==1 and vent.realm_ai.attempts==1 and GameManager.player_stats.hp==before_vent-9.0,"unquenched native heat vent pulse pays actual damage exactly once")
	setup_map("observatory")
	var watcher=spawn("astral_watcher",center)
	player.global_position=center+Vector2(180,0)
	tick(watcher,1)
	check(watcher.realm_ai.stage=="warning" and watcher.realm_ai.destination.is_equal_approx(center+Vector2(220,0)),"watcher announces a fixed real line, not a projectile")
	player.global_position=center+Vector2(180,50)
	tick(watcher,60)
	check(watcher.realm_ai.hits==0 and GameManager.player_stats.hp==1000.0 and get_tree().get_nodes_in_group("enemy_bullets").is_empty(),"sidestep dodges line and no nonexistent hostile projectile is created")
	clear_enemies()
	watcher=spawn("astral_watcher",center)
	player.global_position=center+Vector2(180,0)
	tick(watcher,60)
	check(watcher.realm_ai.hits==1 and GameManager.player_stats.hp==990.0,"standing in fixed line applies one actual exposure hit")
	clear_enemies()
	var beacon:Vector2=center+director.map.shrines[director.beacon]
	var moth=spawn("beacon_moth",beacon+Vector2(0,-120))
	player.global_position=beacon+Vector2(55,0)
	tick(moth,1)
	check(moth.realm_ai.lure==beacon and moth.velocity.normalized().dot(Vector2.DOWN)>0.99,"moth genuinely pressures active shrine instead of following hero's offset")
	director.captured_chapters.append(director.chapter())
	tick(moth,1)
	check(moth.realm_ai.lure==Vector2.INF and moth.velocity.x>5,"captured shrine no longer attracts moth; ordinary pursuit resumes")
	# Actual spawn deadline path, including pending and live special caps.
	for id in ["cloister","foundry","observatory"]:
		setup_map(id,3)
		waves._prepare_spawn()
		var first:Dictionary=waves.deadlines[0].data.type
		check(first.has("realm_kind") and first in Bestiary.entries(id),id+" first actual pending birth guaranteed local identity")
		for i in 24:waves._prepare_spawn()
		var kinds:={}
		for item in waves.deadlines:
			var def:Dictionary=item.data.type
			if def.has("realm_kind"):
				kinds[def.realm_kind]=int(kinds.get(def.realm_kind,0))+1
				check(def in Bestiary.entries(id),id+" only its own fauna in pending weighted birth")
		check(kinds.size()==2,id+" both different local species in actual seeded spawn routing")
		for def in Bestiary.entries(id):check(kinds.get(def.realm_kind,0)<=Bestiary.capacity(def,3,false),id+" pending species cap respected")
		waves.age=51
		waves._deliver()
		check(GameManager.enemies.size()==25 and GameManager.enemies.size()<=GameManager.campaign_enemy_cap(),id+" actual deadline births preserve live global cap")
		check(GameManager.enemies.values().any(func(e):return e.realm_kind==first.realm_kind),id+" real enrolled enemy has local behavior")
		setup_map(id,1,true)
		check(GameManager.is_hard_mode(),id+" hard mode committed at run start")
		for i in 24:waves._prepare_spawn()
		var hard_kinds:={}
		for item in waves.deadlines:
			var def:Dictionary=item.data.type
			if def.has("realm_kind"):hard_kinds[def.realm_kind]=int(hard_kinds.get(def.realm_kind,0))+1
		check(hard_kinds.size()==2,id+" hard first trial has both realm specialists rather than just extra HP")
		for def in Bestiary.entries(id):check(hard_kinds.get(def.realm_kind,0)<=Bestiary.capacity(def,1,true),id+" hard specialist limits respected")
	clear_enemies()
	GameManager.fidelity_mode=false
	var old=EnemyScene.instantiate()
	main.get_node("GameObjects").add_child(old)
	old.setup_realm("moon_wisp")
	check(old.realm_kind=="" and old.realm_ai==null,"legacy native enemy cannot acquire campaign-only kit")
	old.queue_free()
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("RESULT realm enemies checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
