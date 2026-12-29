extends Node2D
## Native causal controls with real compiled prayers, normal enemy motion,
## paid hits and the actual existing Drop.claim path; no model, fake hit,
## planted gift or asserted natural campaign victory.
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Group:=preload("res://scripts/spells/MultiPrayerRuntime.gd")
const Grid:=preload("res://scripts/spells/SpatialIndex.gd")
var objects:Node2D
var player
var group
var fixtures:Dictionary={}
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func fixture(name:String,source:Dictionary)->bool:
	var compiled:=Compiler.compile(source)
	if not compiled.has("spell"):
		print("COMPILE ",name," ",compiled.get("code","?"))
		return false
	var report:=Balance.new().evaluate(compiled.spell)
	if report.get("samples",0)!=12:return false
	fixtures[name]={"spell":compiled.spell,"report":report}
	return true
func prepare(names:Array)->bool:
	if group!=null:group.stop()
	for child in objects.get_children():child.queue_free()
	await get_tree().process_frame
	seed(18027)
	GameManager.fidelity_mode=true
	GameManager.reset()
	GameManager.player_stats.materials=999
	var book=GameManager.book
	book.enter(1)
	for i in names.size():
		var chosen:Dictionary=fixtures[names[i]]
		var offer:Dictionary=book.issue(chosen.spell,i,chosen.report)
		if offer.is_empty() or not book.bind_slot(offer.id,i,false,GameManager.player_stats):return false
		if i<names.size()-1 and not book.restart_visit():return false
	book.close()
	GameManager.begin_fight()
	player=preload("res://scripts/Player.gd").new()
	for n in [Sprite2D.new(),CollisionShape2D.new(),Node2D.new(),Camera2D.new()]:
		n.name=["Sprite","Collision","RangeIndicator","Camera2D"][player.get_child_count()]
		player.add_child(n)
	objects.add_child(player)
	player.global_position=Vector2(640,390)
	group=Group.new(book.all_spells(),player,GameManager.wave_id)
	return group.resonance!=null
func spawn(health:=10.0,speed:=80.0,offset:=Vector2(220,0)):
	var enemy=preload("res://scenes/Enemy.tscn").instantiate()
	objects.add_child(enemy)
	enemy.global_position=player.global_position+offset
	enemy.setup(health,speed,0.0,3,2)
	enemy.enroll()
	player.point_at_world(enemy.global_position)
	return enemy
func sim()->void:
	GameManager.active_tick+=1
	var before:Vector2=player.global_position
	group.before_movement()
	group.move_player()
	for d in get_tree().get_nodes_in_group("drops"):
		if d.advance(1.0/60.0,player):group.collected(d.serial)
	GameManager.grid.clear()
	for e in GameManager.enemies.values():
		var from:Vector2=e.global_position
		e.advance(1.0/60.0,player)
		group.note_enemy_motion(e,from)
		if e.targetable():GameManager.grid.insert(e.serial,e.previous,e.global_position,16)
	var contacts:=[]
	group.stage(before,contacts)
	contacts.sort_custom(func(a,b):
		if Grid.order(a,b):return true
		if Grid.order(b,a):return false
		return a.get("prayer_slot",-1)<b.get("prayer_slot",-1))
	for item in contacts:group.resolve(item)
	for e in GameManager.enemies.values():e.previous=e.global_position
	group.finish()
	GameManager.arena_facts.clear()
func frames(n:int)->void:
	for i in n:sim()
func slow_then_kill(e,slot:=1)->bool:
	var id:int=e.serial
	for i in 150:
		if not e.targetable():return false
		if e.slow_factor<0.99 and group.runtimes[slot].tick>=group.runtimes[slot].ready_at:break
		sim()
	if e.slow_factor>=0.99:return false
	group.select_slot(slot)
	group.invoke()
	for i in 90:
		sim()
		if not GameManager.enemies.has(id):return true
	return false
func _positive_and_caps()->void:
	check(await prepare(["rain","strike"]),"native two-slot attack and utility proof bound")
	if group==null or group.resonance==null:return
	var e=spawn()
	var id:int=e.serial
	var hp_before:float=GameManager.player_stats.total_damage
	var wallet:int=GameManager.player_stats.materials
	var xp:int=GameManager.player_stats.xp
	var start:Vector2=player.global_position
	check(slow_then_kill(e),"distinct paid primary attack actually kills previously slowed moving normal enemy")
	var res=group.resonance
	check(res.stats.ferry_reserved==1 and res.stats.ferry_moved==0,"one existing drop reserved, discovery waits for real movement")
	check(GameManager.player_stats.total_damage-hp_before==10.0 and GameManager.player_stats.xp==xp+3 and GameManager.player_stats.total_kills==1,"native HP loss, defeat and XP unchanged")
	check(GameManager.material_drops.size()==2 and GameManager.player_stats.materials==wallet+2,"unchanged native drop count and direct defeat reward")
	var drop=res.active_drop
	if not is_instance_valid(drop):check(false,"actual ferry original drop exists");return
	check(drop.origin_enemy==id and drop.origin_credit=="spell" and drop.ferry_destination==start,"actual source identity and fixed impact-position snapshot")
	var original_pos:Vector2=drop.global_position
	player.global_position=start+Vector2(0,210)
	frames(10)
	check(is_instance_valid(drop) and drop.ferry_travelled>0 and drop.global_position.distance_to(start)<original_pos.distance_to(start),"actual original crystal moves toward snapshot, not wandering player")
	check(res.stats.ferry_moved==1 and GameManager.resonance_discoveries.has("moon_ferry") and GameManager.resonance_counts.get("moon_ferry",0)==1,"discovery only after actual observed physical consequence")
	check(GameManager.player_stats.materials==wallet+2 and GameManager.material_drops.has(drop.serial),"transport alone does not credit offerings")
	player.global_position=drop.global_position
	sim()
	check(drop.claimed and not drop.claim() and GameManager.player_stats.materials==wallet+3 and res.stats.ferry_collected==1,"actual collision calls ordinary claim once only")
	player.global_position=start
	# While shared cooldown is still active, another real qualifying defeat
	# retains its original drops without starting a second effect.
	var second=spawn()
	check(slow_then_kill(second),"second qualifying actual defeat during cooldown")
	check(res.stats.ferry_reserved==1,"shared cooldown prevents repeat transport")
	while GameManager.active_tick<res.next_ready+1:sim()
	var third=spawn()
	check(slow_then_kill(third) and res.stats.ferry_reserved==2,"after cooldown a second qualifying native ferry can start")
	frames(40)
	while GameManager.active_tick<res.next_ready+1:sim()
	var fourth=spawn()
	check(slow_then_kill(fourth) and res.stats.ferry_reserved==2,"two-per-wave cap blocks third ferry even after cooldown")
	check(res.stats.ferry_moved<=2 and GameManager.resonance_counts.get("moon_ferry",0)<=2,"bounded physical consequences and discovery counter")
	GameManager.leave_fight("interlude")
	group.stop()
	check(not res.live() and not is_instance_valid(res.active_drop),"wave transition retires actual ferry authority")
func _matched_collection(enabled:bool)->Dictionary:
	if not await prepare(["rain","strike"]):return {}
	if not enabled:group.resonance.stop()
	var start:Vector2=player.global_position
	var wallet:int=GameManager.player_stats.materials
	var e=spawn()
	if not slow_then_kill(e):return {}
	var births:int=GameManager.material_drops.size()
	# Identical controlled player route in both conditions. Player leaves
	# the impact position, then revisits it after the bounded transport.
	player.global_position=start+Vector2(0,240)
	frames(40)
	player.global_position=start
	frames(2)
	return {"damage":GameManager.player_stats.total_damage,"xp":GameManager.player_stats.xp,"kills":GameManager.player_stats.total_kills,"initial_drops":births,"wallet_delta":GameManager.player_stats.materials-wallet,"drops_remaining":GameManager.material_drops.size(),"discoveries":GameManager.resonance_counts.duplicate()}

func _negative_controls()->void:
	check(await prepare(["rain","strike"]),"native stationary negative fixture bound")
	var still=spawn(10.0,0.0)
	check(slow_then_kill(still) and group.resonance.stats.ferry_reserved==0,"stationary slowed enemy cannot trigger ferry")
	check(await prepare(["same","strike"]),"same-slot negative fixture bound")
	var same=spawn(8.0,60.0)
	var same_id:int=same.serial
	for i in 240:
		sim()
		if not GameManager.enemies.has(same_id):break
	check(not GameManager.enemies.has(same_id) and group.runtimes[0].stats.damage==8 and group.runtimes[0].stats.slow>0 and group.resonance.stats.ferry_reserved==0,"actual same-slot slow and lethal payment cannot resonate")
	check(await prepare(["manual_rain","strike"]),"expired-slow negative fixture bound")
	var expired=spawn(10.0,60.0,Vector2(280,0))
	group.select_slot(0)
	group.invoke()
	var seen:=false
	for i in 150:
		sim()
		if expired.slow_factor<0.99:seen=true
		if seen and expired.slow_factor>=0.999:break
	check(seen and expired.slow_factor>=0.999,"real slow was applied and expired before later attack")
	group.select_slot(1)
	group.invoke()
	var expired_id:int=expired.serial
	for i in 90:
		sim()
		if not GameManager.enemies.has(expired_id):break
	check(not GameManager.enemies.has(expired_id) and group.resonance.stats.ferry_reserved==0,"expired actual effect cannot ferry a later kill")
	check(await prepare(["rain","strike"]),"protected-target negative fixture bound")
	var protected=spawn(10.0,60.0)
	for i in 70:
		sim()
		if protected.slow_factor<0.99:break
	protected.apply_order("charm",Vector2.ZERO)
	group.select_slot(1)
	group.invoke()
	frames(65)
	check(protected.hp==10 and group.resonance.stats.ferry_reserved==0,"charmed protected target rejects actual attack and cannot ferry")
	check(await prepare(["rain","strike"]),"held target negative fixture bound")
	var held=spawn(10.0,60.0)
	for i in 70:
		sim()
		if held.slow_factor<0.99:break
	held.held=true
	group.select_slot(1)
	group.invoke()
	frames(65)
	check(held.hp==10 and group.resonance.stats.ferry_reserved==0,"held target cannot generate a ferry")
	check(await prepare(["rain","strike"]),"guardian-echo negative fixture bound")
	var echo=spawn(10.0,60.0)
	echo.guardian_summoned=true
	check(slow_then_kill(echo) and group.resonance.stats.ferry_reserved==0 and GameManager.material_drops.is_empty(),"guardian echo cannot produce ferry or reward drops")
	check(await prepare(["rain","strike"]),"boss negative fixture bound")
	var boss=spawn(10.0,60.0)
	boss.setup_boss(10.0,60.0,0.0,3,2,"dash")
	check(slow_then_kill(boss) and group.resonance.stats.ferry_reserved==0,"actual boss defeat cannot activate ferry")
func _run()->void:
	objects=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	var rain:Dictionary=Starter.compile("rain_bead").spell.data.source.duplicate(true)
	var strike:Dictionary=Starter.compile("sunshard").spell.data.source.duplicate(true)
	strike.cast.trigger="invoke"
	var same:Dictionary=Starter.compile("sunshard").spell.data.source.duplicate(true)
	same.payloads[0].effects=[{"kind":"damage","amount":4},{"kind":"slow","amount":15,"duration":90}]
	var manual_rain:Dictionary=rain.duplicate(true)
	manual_rain.cast.trigger="invoke"
	for item in [["rain",rain],["strike",strike],["same",same],["manual_rain",manual_rain]]:
		check(fixture(item[0],item[1]),"actual native compile + measured proof: "+str(item[0]))
	if fixtures.size()!=4:get_tree().quit(1);return
	await _positive_and_caps()
	await _negative_controls()
	var baseline:Dictionary=await _matched_collection(false)
	var candidate:Dictionary=await _matched_collection(true)
	print("MATCHED_COLLECTION ",baseline," vs ",candidate)
	check(not baseline.is_empty() and not candidate.is_empty() and baseline.damage==candidate.damage and baseline.xp==candidate.xp and baseline.kills==candidate.kills and baseline.initial_drops==candidate.initial_drops,"matched actual route leaves native damage, XP, kills and original drop birth count identical")
	check(not baseline.is_empty() and not candidate.is_empty() and candidate.wallet_delta==baseline.wallet_delta+1 and candidate.drops_remaining==baseline.drops_remaining-1,"same revisit route physically collects exactly one additional existing crystal")
	if group!=null:group.stop()
	for child in objects.get_children():child.queue_free()
	await get_tree().process_frame
	print("RESULT moon ferry native checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
