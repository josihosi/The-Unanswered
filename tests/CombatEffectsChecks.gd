extends "res://tests/FidelityPresentation.gd"
## Actual native hit/death and scheduled boss birth transitions. Dense
## receipt loop is a controlled load test, not a natural combat victory.
func _run()->void:
	await boot(false)
	await enter_altar()
	var waves=main.wave_manager
	var fx=main.combat_fx
	var generation:int=GameManager.wave_id
	check(fx.wave==generation and fx.marks.is_empty(),"actual wave starts a fresh bounded world effect canvas")
	if GameManager.game_state!="fight":_done();return
	waves.set_physics_process(false)
	main.set_physics_process(false)
	fx.set_process(false)
	var before_kills:int=GameManager.player_stats.total_kills
	var before_wallet:int=GameManager.player_stats.materials
	var def:Dictionary=waves.ENEMY_TYPES[0].duplicate(true)
	def.base_hp=500
	def.xp=0
	def.mat=1
	var targets:Array=[]
	for i in 30:
		waves._do_spawn(main.player.global_position+Vector2(80+float(i%6)*25,-90+float(i/6)*22),def)
		targets.append(GameManager.enemies.values().back())
	var effect_names:=["neutral","venom","storm","ember"]
	var damage_before:float=GameManager.player_stats.total_damage
	var hp_before:float=targets[0].hp
	var zero:Dictionary=targets[0].take_hit(0.0,true,1,1,"spell",true)
	check(not fx.payment(generation,{"kind":"payment","amount":zero.applied,"target":zero.serial,"pos":zero.position},"neutral") and fx.marks.is_empty(),"actual zero receipt never admits impact")
	var applied:=0.0
	var actual_events:Array=[]
	for i in targets.size():
		var enemy=targets[i]
		var receipt:Dictionary=enemy.take_hit(1.0,true,1,1,"spell",true)
		applied+=receipt.applied
		var event={"kind":"payment","amount":receipt.applied,"target":receipt.serial,"pos":receipt.position,"killed":receipt.killed}
		var family:String=effect_names[i%4]
		actual_events.append({"event":event,"family":family})
		var accepted:bool=fx.payment(generation,event,family)
		check(accepted and not fx.payment(generation,event,family),"actual positive contact has one local cue per same target volley")
	check(is_equal_approx(GameManager.player_stats.total_damage-damage_before,applied) and targets[0].hp==hp_before-1.0 and GameManager.player_stats.total_kills==before_kills and GameManager.player_stats.materials==before_wallet,"visual requests add no HP damage, defeat or loot")
	check(fx.marks.size()==fx.LIMIT and fx.peak_count==fx.LIMIT,"dense actual receipts have hard 24-mark cap")
	for family in effect_names:
		check(fx.marks.any(func(row):return row.family==family),"distinct actual receipt presentation family "+family)
	check(not fx.payment(generation+1,{"kind":"payment","amount":1,"target":targets[0].serial,"pos":targets[0].global_position},"storm"),"wrong generation cannot add a cue")
	# Replay the exact already accepted receipt facts to the PRESENTATION
	# layer alone under alternate enabled/disabled states. No gameplay
	# mutation/extra HP payment. A 30-contact batch is a controlled upper
	# bound on simultaneous marks, not a measured graphical frame.
	var costs:Dictionary={false:[],true:[]}
	var hold_damage:float=GameManager.player_stats.total_damage
	for batch in 60:
		var enabled:bool=batch%2==0
		if enabled:fx.begin(GameManager.run_id,generation)
		else:fx.leave(false)
		var started:=Time.get_ticks_usec()
		for event in actual_events:fx.payment(generation,event.event,event.family)
		fx._process(1.0/60.0)
		costs[enabled].append(Time.get_ticks_usec()-started)
		if enabled:check(fx.marks.size()==fx.LIMIT,"controlled presentation load stays capped")
		else:check(fx.marks.is_empty(),"disabled generation rejects exact same receipt batch")
	for enabled in [false,true]:
		costs[enabled].sort()
		print("COMBAT FX BATCH enabled=",enabled," p50usec=",costs[enabled][15]," p95usec=",costs[enabled][28]," maxusec=",costs[enabled].back()," contacts=30")
	check(GameManager.player_stats.total_damage==hold_damage and GameManager.player_stats.total_kills==before_kills and GameManager.player_stats.materials==before_wallet,"exact paired presentation-only load does not mutate actual native receipts or rewards")
	fx.begin(GameManager.run_id,generation)
	for event in actual_events:fx.payment(generation,event.event,event.family)

	# Real ordinary, elite and echo defeat paths use the existing sole
	# damage and reward authority. Echo gives no material or XP.
	var ordinary=targets[0]
	var result:Dictionary=ordinary.take_hit(ordinary.hp+1,true,1,1,"spell")
	check(result.killed and fx.marks.any(func(row):return row.kind=="fall" and row.key==result.serial),"actual ordinary lethal receipt replaces generic death instance")
	var elite=targets[1];elite.silhouette="elite"
	result=elite.take_hit(elite.hp+1,true,1,1,"spell")
	check(result.killed and fx.marks.any(func(row):return row.kind=="elite_fall" and row.key==result.serial),"actual elite death is a distinct fragment event")
	var echo=targets[2];echo.guardian_summoned=true
	result=echo.take_hit(echo.hp+1,true,1,1,"spell")
	check(result.killed and fx.marks.any(func(row):return row.kind=="echo_fall" and row.key==result.serial),"actual guardian echo death is distinct and not guardian victory")
	check(GameManager.player_stats.total_kills==before_kills+3 and GameManager.player_stats.materials==before_wallet+2 and GameManager.book.pending()==0,"exact ordinary/elite material and echo exclusion unchanged")
	# Controller boundary fixture: preserve actual scheduler's warning and
	# enrollment authority while testing a real boss in the fifth trial.
	GameManager.wave=5
	# Controlled boundary: the previous ordinary-wave load crossed the
	# guardian cap. Retire four fixture actors without deaths/rewards
	# before asking production enrollment to spawn a guardian.
	for i in range(26,30):
		var retired=targets[i]
		GameManager.enemies.erase(retired.serial)
		retired.queue_free()
	targets.resize(26)
	check(GameManager.enemies.size()<GameManager.campaign_enemy_cap(),"controlled guardian setup respects actual population cap")
	var bossdef:Dictionary=waves._find_boss_def(5).duplicate(true)
	bossdef.xp=0
	bossdef.mat=0
	waves._spawn_boss(main.player.global_position+Vector2(200,20),bossdef)
	var boss=GameManager.enemies.values().back()
	check(boss.is_boss and fx.marks.any(func(row):return row.kind=="guardian_arrive" and row.key==boss.serial),"actual enrolled guardian triggers one bounded arrival")
	var bossid:int=boss.serial
	check(not fx.guardian_arrival(generation,boss),"same real arrival cannot duplicate within volley")
	# High-priority cue survives an adversarial horde of same real receipts.
	for i in 100:
		var enemy=targets[3+i%23]
		var paid:Dictionary=enemy.take_hit(1.0,true,2,1,"spell",true)
		fx.payment(generation,{"kind":"payment","amount":paid.applied,"target":paid.serial,"pos":paid.position},"storm")
	check(fx.marks.size()<=fx.LIMIT and fx.marks.any(func(row):return row.kind=="guardian_arrive" and row.key==bossid),"horde cannot evict native guardian arrival")
	var boss_loss:Dictionary=boss.take_hit(boss.hp+1,true,1,1,"spell")
	check(boss_loss.killed and GameManager.game_state=="interlude","actual sole guardian death synchronously enters real interlude")
	check(fx.wave==-1 and fx.marks.size()==1 and fx.marks[0].kind=="guardian_fall" and fx.marks[0].key==bossid,"guardian death survives wave object retirement; ordinary effects retire")
	check(GameManager.player_stats.total_kills==before_kills+4 and GameManager.player_stats.materials==before_wallet+2,"guardian visual lifetime grants no extra rewards")
	# Explicit native visual lifetime, separate from combat clock.
	GameManager.reduced_motion=true
	fx._process(0.5)
	check(fx.marks.size()==1 and fx.marks[0].elapsed>0 and GameManager.game_state=="interlude","reduced-motion static guardian symbol persists only visual lifetime")
	fx._process(0.25)
	check(fx.marks.is_empty() and not fx.is_processing(),"all effects expire and idle canvas stops processing")
	main._show_title()
	check(fx.wave==-1 and fx.marks.is_empty(),"title clears all prior run effects")
	_done()

func _done()->void:
	get_tree().paused=false
	if is_instance_valid(main):main.queue_free()
	await frames(5)
	print("RESULT campaign combat effects checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
