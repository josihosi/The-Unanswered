extends Node2D
## Native campaign-only balance fixture, no provider or scripted spell results.
const EnemyScene:=preload("res://scenes/Enemy.tscn")
var failures:=0
var objects:Node2D
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _ready()->void: call_deferred("_run")
func _enemy(boss:=false):
	var enemy:=EnemyScene.instantiate()
	objects.add_child(enemy)
	enemy.global_position=Vector2(640,390)
	if boss: enemy.setup_boss(750,55,14,90,50,"summon")
	else: enemy.setup(20,0,0,2,1)
	enemy.enroll()
	return enemy
func _summoned()->Array:
	return GameManager.enemies.values().filter(func(enemy):return enemy.guardian_summoned)
func _run()->void:
	objects=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	GameManager.fidelity_mode=true
	GameManager.reset()
	GameManager.wave=15
	GameManager.begin_fight()
	var player=preload("res://scripts/Player.gd").new()
	for n in [Sprite2D.new(),CollisionShape2D.new(),Node2D.new(),Camera2D.new()]:
		n.name=["Sprite","Collision","RangeIndicator","Camera2D"][player.get_child_count()]
		player.add_child(n)
	objects.add_child(player)
	GameManager.player_stats.dodge=0.0
	GameManager.player_stats.armor=25
	GameManager.player_stats.hp=100.0
	player.take_damage(20.0)
	check(is_equal_approx(GameManager.player_stats.hp,95.6),"actual armored campaign damage retains 22 percent floor")
	GameManager.player_stats.armor=2
	player.take_damage(8.0)
	check(is_equal_approx(GameManager.player_stats.hp,89.6),"early Warden armor preserves normal damage")
	GameManager.fidelity_mode=false
	GameManager.player_stats.armor=25
	player.take_damage(20.0)
	check(is_equal_approx(GameManager.player_stats.hp,88.6),"legacy armor retains one HP floor")
	GameManager.fidelity_mode=true
	check(GameManager.guardian_reserved and GameManager.campaign_spawn_room()==54,"guardian slot reserved before warning or birth")
	for i in 54: _enemy()
	check(GameManager.enemies.size()==54 and GameManager.campaign_spawn_room()==0,"54 ordinary live enemies fills reserved arena")
	var rejected=_enemy()
	check(rejected.serial==0 and rejected.is_queued_for_deletion(),"actual late ordinary birth refused")
	var guardian=_enemy(true)
	check(guardian.serial>0 and GameManager.enemies.size()==55 and not GameManager.guardian_reserved,"guardian consumes reserved slot at actual birth")
	guardian._boss_summon()
	check(_summoned().is_empty() and GameManager.enemies.size()==55,"guardian summons obey global live cap")
	# Remove ordinary enemies from actual registry to permit normal summon tests.
	for e in GameManager.enemies.values():
		if e!=guardian:
			GameManager.enemies.erase(e.serial)
			e.queue_free()
	guardian._ability_timer=0
	guardian._boss_ai(0.0)
	check(_summoned().size()==2 and is_equal_approx(guardian._ability_timer,5.5),"normal guardian summons two with 5.5s cadence")
	guardian._boss_summon()
	guardian._boss_summon()
	guardian._boss_summon()
	check(_summoned().size()==6,"six live summons normal maximum")
	var summon=_summoned()[0]
	check(is_equal_approx(summon.hp,31.0) and summon.damage==5 and summon.xp_reward==0 and summon.mat_reward==0,"summon is weaker and distinct but retains contact damage")
	var xp:int=GameManager.player_stats.xp
	var mats:int=GameManager.player_stats.materials
	var drops:int=GameManager.material_drops.size()
	summon.take_hit(1000.0,true)
	check(GameManager.player_stats.xp==xp and GameManager.player_stats.materials==mats and GameManager.material_drops.size()==drops,"summon death grants no XP, material or drops")
	GameManager.guardian_overtime=true
	guardian._ability_timer=0
	guardian._boss_ai(0.0)
	check(_summoned().size()==5 and is_equal_approx(guardian._ability_timer,8.75),"overtime refuses excess live summons and uses slower cadence")
	for e in _summoned():
		GameManager.enemies.erase(e.serial)
		e.queue_free()
	guardian._boss_summon()
	check(_summoned().size()==1,"overtime summons one per burst")
	for i in 5: guardian._boss_summon()
	check(_summoned().size()==3,"overtime three live summons maximum")
	GameManager.fidelity_mode=false
	guardian._ability_timer=0
	guardian._boss_ai(0.0)
	check(GameManager.enemies.size()==7 and is_equal_approx(guardian._ability_timer,5.5),"legacy summons three at original cadence")
	GameManager.fidelity_mode=true
	GameManager.begin_fight()
	check(not GameManager.guardian_overtime and GameManager.guardian_reserved,"new guardian wave clears overtime and reserves its slot")
	get_tree().quit(1 if failures else 0)
