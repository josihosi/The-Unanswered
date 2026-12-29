extends Node2D
## Native explicit authored starter choice and actual enemy damage fixture.
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Group:=preload("res://scripts/spells/MultiPrayerRuntime.gd")
const Grid:=preload("res://scripts/spells/SpatialIndex.gd")
const Runtime:=preload("res://scripts/spells/SpellRuntime.gd")
const World:=preload("res://scripts/spells/Battlefield.gd")
var failures:=0
var objects:Node2D
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _ready()->void: call_deferred("_run")
func _run()->void:
	GameManager.fidelity_mode=true
	objects=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	for id in Starter.IDS:
		var result:=Starter.admitted(id)
		check(result.has("spell"),id+" compiles and pays in native 12-sample proof")
		if not result.has("spell"):
			print("DETAIL ",result.get("code")," ",result.get("report",{}).get("damage",0))
			continue
		GameManager.reset()
		var book=GameManager.book
		book.enter(1)
		var wallet:int=GameManager.player_stats.materials
		check(book.take_starter(id) and book.has_attack() and book.all_spells().size()==1,id+" explicit free binding")
		check(GameManager.player_stats.materials==wallet and book.binding_price()==0,id+" leaves generated first prayer free")
		check(not book.take_starter(id),id+" cannot bind a second starter over an attack")
		book.close()
		GameManager.begin_fight()
		var player=preload("res://scripts/Player.gd").new()
		for n in [Sprite2D.new(),CollisionShape2D.new(),Node2D.new(),Camera2D.new()]:
			n.name=["Sprite","Collision","RangeIndicator","Camera2D"][player.get_child_count()]
			player.add_child(n)
		objects.add_child(player)
		player.global_position=Vector2(640,390)
		var targets:=[]
		for offset in [Vector2(80,0),Vector2(0,95),Vector2(-105,0)]:
			var enemy=preload("res://scenes/Enemy.tscn").instantiate()
			objects.add_child(enemy)
			enemy.global_position=player.global_position+offset
			enemy.setup(300,0,0,0,0)
			enemy.enroll()
			targets.append(enemy)
		player.point_at_world(targets[0].global_position)
		var group:=Group.new(book.all_spells(),player,GameManager.wave_id)
		for tick in 240:
			GameManager.active_tick+=1
			var before:Vector2=player.global_position
			group.before_movement()
			group.move_player()
			GameManager.grid.clear()
			for e in targets: GameManager.grid.insert(e.serial,e.global_position,e.global_position,16)
			if id=="thorn_wisp" and tick==0: group.invoke()
			var contacts:=[]
			group.stage(before,contacts)
			contacts.sort_custom(Grid.order)
			for item in contacts: group.resolve(item)
			group.finish()
			GameManager.arena_facts.clear()
		var damaged:=0
		for e in targets:
			if e.hp<300.0: damaged+=1
		print("NATIVE ",id," casts=",group.stats.casts," damage=",group.stats.damage," targets=",damaged)
		check(group.stats.damage>0 and damaged>0,id+" damages actual arena enemies")
		if id=="moonring":
			check(damaged>=2,"Moonring hits several distinct nearby enemies")
			var room:=World.new()
			room.add(1,room.caster+Vector2(220,0),100.0)
			var native:=Runtime.new(result.spell,room)
			for i in 120:native.step()
			check(native.stats.casts==0,"Moonring does not spend casts on distant foes")
			room.foes[1].pos=room.caster+Vector2(80,0)
			for i in 50:native.step()
			check(native.stats.casts==1 and room.foes[1].hp<100.0,"actual nearby foe opens guard and receives committed pulse")
			native.stop()
		if id=="thorn_wisp": check(group.stats.casts==1,"Thorn Wisp requires explicit manual invocation")
		group.stop()
		for child in objects.get_children(): child.queue_free()
		await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
