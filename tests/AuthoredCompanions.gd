extends Node2D
## Production proof and real moving-enemy test, with no external model.
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Group:=preload("res://scripts/spells/MultiPrayerRuntime.gd")
const Grid:=preload("res://scripts/spells/SpatialIndex.gd")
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
	for id in Starter.COMPANIONS:
		var result:=Starter.admitted(id)
		check(result.has("spell"),id+" compiles and proves actual utility")
		if not result.has("spell"):
			print("DETAIL ",result.get("code")," ",result.get("report",{}).get("damage",0))
			continue
		var feature:="slow" if id=="rain_bead" else "displacement"
		check(result.report.samples==12 and result.report.damage==0 and result.report.get(feature,0)>0,id+" 12 samples, zero damage and real "+feature)
		GameManager.reset()
		var book=GameManager.book
		book.enter(1)
		GameManager.player_stats.materials=100
		check(book.companion_quote(id).is_empty() and not book.take_companion(id,GameManager.player_stats,{}),"no utility-only starter")
		check(book.take_starter("thorn_wisp") and book.restart_visit(),"manual attack permits utility purchase")
		var stats:Dictionary=GameManager.player_stats
		stats.materials=23
		var quote:Dictionary=book.companion_quote(id)
		check(quote.price==24 and not book.take_companion(id,stats,quote) and stats.materials==23,"insufficient wallet unchanged")
		stats.materials=24
		var stale:=quote.duplicate(true)
		stale.stamp[2]-=1
		check(not book.take_companion(id,stats,stale) and stats.materials==24,"stale quote rejected")
		check(book.take_companion(id,stats,quote) and stats.materials==0 and book.all_spells().size()==2,"confirmed utility quote appends, exactly 24")
		check(book.binding_price()==0 and book.authored_price()==24,"companion independent of both attack price ladders")
		check(book.restart_visit() and book.companion_remaining().is_empty() and not book.take_companion(id,stats,quote),"one utility choice per run and stale double spend refused")
		book.close()
		GameManager.begin_fight()
		var player=preload("res://scripts/Player.gd").new()
		for n in [Sprite2D.new(),CollisionShape2D.new(),Node2D.new(),Camera2D.new()]:
			n.name=["Sprite","Collision","RangeIndicator","Camera2D"][player.get_child_count()]
			player.add_child(n)
		objects.add_child(player)
		player.global_position=Vector2(640,390)
		var enemy=preload("res://scenes/Enemy.tscn").instantiate()
		objects.add_child(enemy)
		enemy.global_position=player.global_position+Vector2(150 if id=="rain_bead" else 70,0)
		enemy.setup(300,120 if id=="rain_bead" else 0,0,0,0)
		enemy.enroll()
		player.point_at_world(enemy.global_position)
		var group:=Group.new(book.all_spells(),player,GameManager.wave_id)
		var slowed:=false
		var resumed:=false
		var start:Vector2=enemy.global_position
		for tick in 105:
			GameManager.active_tick+=1
			var before:Vector2=player.global_position
			group.before_movement()
			group.move_player()
			var previous:Vector2=enemy.global_position
			enemy.advance(1.0/60.0,player)
			var travel:float=previous.distance_to(enemy.global_position)
			if id=="rain_bead":
				# Physics positions are float-rounded at world coordinates;
				# compare actual displacement within a hundredth pixel.
				if is_equal_approx(enemy.slow_factor,0.7) and absf(travel-1.4)<0.02: slowed=true
				if slowed and is_equal_approx(enemy.slow_factor,1.0) and absf(travel-2.0)<0.02: resumed=true
			GameManager.grid.clear()
			GameManager.grid.insert(enemy.serial,previous,enemy.global_position,16)
			var contacts:=[]
			group.stage(before,contacts)
			contacts.sort_custom(Grid.order)
			for item in contacts: group.resolve(item)
			group.finish()
			enemy.previous=enemy.global_position
			GameManager.arena_facts.clear()
		var rt=group.runtimes[1]
		print("NATIVE ",id," casts=",rt.stats.casts," damage=",rt.stats.damage," slow=",rt.stats.slow," displacement=",rt.stats.displacement)
		check(enemy.hp==300.0 and rt.stats.damage==0 and group.runtimes[0].stats.casts==0,"actual combat no damage and manual attack not invoked")
		if id=="rain_bead": check(slowed and resumed and rt.stats.slow>0,"moving enemy actually slows from 2px to 1.4px/tick then recovers")
		else: check(rt.stats.displacement>=29.9 and enemy.global_position.distance_to(start)>=29.9,"Knell causes at least 30px physical displacement")
		group.stop()
		for child in objects.get_children(): child.queue_free()
		await get_tree().process_frame
	var fresh:=Book.new()
	fresh.reset(1,123)
	fresh.enable_loadout(true)
	fresh.enter(1)
	var stats:Dictionary={"materials":9999}
	var spell=Starter.compile("sunshard").spell
	var proof:=Balance.new().evaluate(spell)
	for i in 6:
		var receipt:=fresh.issue(spell,i,proof)
		check(not receipt.is_empty() and fresh.bind_slot(receipt.id,i,false,stats),"generated attack fills slot")
		fresh.restart_visit()
	check(fresh.all_spells().size()==6 and fresh.companion_quote("rain_bead").is_empty(),"full arsenal blocks utility appends")
	fresh.reset(2,124)
	fresh.enable_loadout(true)
	fresh.enter(1)
	var receipt:=fresh.issue(spell,1,proof)
	check(fresh.bind_slot(receipt.id,1,false,stats) and fresh.restart_visit() and fresh.companion_remaining().size()==2,"fresh run and generated attack unlock utility choices")
	var quote:=fresh.companion_quote("rain_bead")
	check(fresh.take_companion("rain_bead",stats,quote) and fresh.restart_visit(),"generated-first can purchase utility")
	check(fresh.select_slot(1),"select utility for genuine generated replacement")
	var overwrite:=fresh.issue(spell,2,proof)
	check(fresh.bind_slot(overwrite.id,2,true,stats,true) and fresh.restart_visit(),"replace utility via confirmed generated binding")
	check(fresh.companion_remaining().is_empty() and fresh.companion_quote("knell").is_empty(),"replaced utility does not refund companion eligibility")
	fresh.reset(3,125)
	fresh.enter(1)
	check(fresh.companion_quote("rain_bead").is_empty(),"legacy mode has no utility purchasing")
	get_tree().quit(1 if failures else 0)
