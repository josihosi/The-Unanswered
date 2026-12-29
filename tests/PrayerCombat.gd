extends Node2D
const Group:=preload("res://scripts/spells/MultiPrayerRuntime.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Grid:=preload("res://scripts/spells/SpatialIndex.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _ready()->void:
	call_deferred("_run")
func _run()->void:
	GameManager.fidelity_mode=true
	GameManager.reset()
	var objects:=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	GameManager.begin_fight()
	var player=preload("res://scripts/Player.gd").new()
	for n in [Sprite2D.new(),CollisionShape2D.new(),Node2D.new(),Camera2D.new()]:
		n.name=["Sprite","Collision","RangeIndicator","Camera2D"][player.get_child_count()]
		player.add_child(n)
	objects.add_child(player)
	player.global_position=Vector2(640,390)
	var enemy=preload("res://scenes/Enemy.tscn").instantiate()
	objects.add_child(enemy)
	enemy.global_position=player.global_position+Vector2(80,0)
	enemy.setup(300,0,0,1,1)
	enemy.enroll()
	player.point_at_world(enemy.global_position)
	var first:=Starter.compile()
	var second_source:Dictionary=first.spell.data.source.duplicate(true)
	second_source.cast.cooldown=108
	second_source.payloads[0].effects[0].amount=16
	second_source.drawings[0].palette="jade"
	var second:=Compiler.compile(second_source)
	check(second.has("spell"),"different second prayer compiles")
	if not second.has("spell"):
		print(second)
		get_tree().quit(1)
		return
	var reactive_source:Dictionary=first.spell.data.source.duplicate(true)
	reactive_source.cast.trigger="weapon_hit"
	var reactive:=Compiler.compile(reactive_source)
	check(reactive.has("spell"),"peer-reactive prayer compiles")
	if not reactive.has("spell"):
		get_tree().quit(1)
		return
	var book=GameManager.book
	book.enter(1)
	var balance:=preload("res://scripts/spells/SpellBalancer.gd").new()
	GameManager.player_stats.materials=200
	for spell in [first.spell,second.spell,reactive.spell]:
		var receipt:Dictionary=book.issue(spell,1,balance.evaluate(spell))
		if receipt.is_empty() or not book.bind_slot(receipt.id,1,false,GameManager.player_stats):
			check(false,"production proof binding in combat fixture")
			get_tree().quit(1)
			return
		book.restart_visit()
	book.close()
	var group:=Group.new(book.all_spells(),player,GameManager.wave_id)
	for tick in 240:
		GameManager.active_tick+=1
		var before:Vector2=player.global_position
		group.before_movement()
		group.move_player()
		GameManager.grid.clear()
		if GameManager.enemies.has(enemy.serial):
			GameManager.grid.insert(enemy.serial,enemy.global_position,enemy.global_position,16)
		var contacts:=[]
		group.stage(before,contacts)
		contacts.sort_custom(Grid.order)
		for item in contacts: group.resolve(item)
		group.finish()
		GameManager.arena_facts.clear()
		if group.stopped: break
	for i in 3:
		print("SLOT ",i+1," casts=",group.runtimes[i].stats.casts," damage=",group.runtimes[i].stats.damage)
	check(group.runtimes[0].stats.damage>0 and group.runtimes[1].stats.damage>0,"two independent prayer weapons deal actual enemy HP loss")
	check(group.runtimes[0].stats.casts!=group.runtimes[1].stats.casts,"independent cooldowns")
	check(group.runtimes[2].stats.damage>0,"another prayer's genuine committed hit triggers peer-reactive prayer")
	check(GameManager.player_weapons.is_empty(),"no conventional weapons")
	check(group.select_slot(1) and group.selected==1,"select slot for manual use")
	var a=group.runtimes[0].world
	var b=group.runtimes[1].world
	var id:int=enemy.serial
	check(a.may_claim_control(id,18),"global control first claim allowed")
	a.claim_control(id)
	check(not b.may_claim_control(id,18),"second slot cannot duplicate hard control")
	a.release_control(id,group.runtimes[0].tick+60)
	check(not b.may_claim_control(id,18),"global post-control immunity retained")
	a.control(id,35,true)
	b.control(id,55,false)
	check(is_equal_approx(enemy.slow_factor,0.45) and enemy.immobilized,"strongest independent slow and stun preserved")
	b.control(id,0,false)
	check(is_equal_approx(enemy.slow_factor,0.65) and enemy.immobilized,"one slot expiry preserves other slot")
	a.control(id,0,false)
	check(is_equal_approx(enemy.slow_factor,1.0) and not enemy.immobilized,"both expiry restores actual enemy state")
	group.stop()
	check(group.stopped,"cleanup")
	get_tree().quit(1 if failures else 0)
