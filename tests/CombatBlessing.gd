extends Node
## Controlled native enemy reward test. Real death/XP, actual Grimoire choices,
## no provider, no manufactured credit, no natural run victory claim.
var main
var failures:=0
var checks:=0
func check(ok:bool,message:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func frames(n:=3)->void:
	for i in n:await get_tree().process_frame
func wait_choices()->bool:
	var until:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<until:
		await frames(1)
		if main.combat_blessing.visible and GameManager.book.choices.size()==3:return true
		OS.delay_msec(2)
	return false
func _run()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	main.front.start.pressed.emit()
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.open_altar(),"actual first altar opens")
	var session=main.shop.prayer.session
	check(session.authored_starter(),"genuine authored test practice attack binds")
	GameManager.player_stats.materials=24
	check(session.another_prayer(),"explicit second prayer visit")
	var quote:Dictionary=GameManager.book.authored_quote("moonring")
	check(session.authored_starter("moonring",quote) and GameManager.book.all_spells().size()==2,"actual second paid authored prayer on controlled wallet")
	main.shop.continue_btn.pressed.emit()
	await frames()
	check(GameManager.game_state=="fight","native first wave enters combat")
	var waves=main.wave_manager
	var book=GameManager.book
	var run:int=GameManager.run_id
	var generation:int=GameManager.wave_id
	var visit:int=GameManager.visit_id
	# The controlled enemy reward is exactly two official XP thresholds.
	# Native setup registers enemy, actual lethal take_hit pays once.
	var enemy_def:Dictionary=waves.ENEMY_TYPES[0].duplicate(true)
	enemy_def.xp=int(GameManager.player_stats.xp_next)+int(GameManager.player_stats.xp_next*1.4)
	waves._do_spawn(main.player.global_position+Vector2(350,0),enemy_def)
	var target=GameManager.enemies.values().back()
	var before_kills:int=GameManager.player_stats.total_kills
	check(target.take_hit(target.hp+10,true,123,1,"spell").killed,"actual native enemy dies")
	check(book.pending()==2 and GameManager.player_stats.level==3,"two serial XP credits earned by actual kill")
	check(GameManager.player_stats.total_kills==before_kills+1,"exactly one kill payment")
	await frames(4)
	check(main.combat_blessing.visible and get_tree().paused,"earned reward immediately pauses live combat")
	check(GameManager.game_state=="fight" and GameManager.wave_id==generation and GameManager.visit_id==visit and not GameManager.visit_open and not main.shop.visible and session.phase=="closed","no altar or provider session and no wave/visit change")
	var tick:int=GameManager.active_tick
	var age:int=waves.age
	var wallet:int=GameManager.player_stats.materials
	var deadlines:Array=waves.deadlines.duplicate(true)
	var ready:=await wait_choices()
	check(ready,"three authoritative choices available")
	if not ready:_finish();return
	check(GameManager.active_tick==tick and waves.age==age and waves.deadlines==deadlines,"fight clock and scheduling genuinely frozen during proof")
	main._toggle_pause()
	check(get_tree().paused and not main.pause_screen.visible,"ordinary pause cannot dismiss mandatory choice")
	var card:Dictionary=book.choices[0]
	var old_spell:String=book.identity()
	var old_runtime=waves.magic.runtimes[book.selected_slot]
	var old_ready:int=old_runtime.ready_at
	var old_tick:int=old_runtime.tick
	var old_stats:Dictionary=old_runtime.stats.duplicate(true)
	var other_index:int=1-book.selected_slot
	var other_runtime=waves.magic.runtimes[other_index]
	var other_stats:Dictionary=other_runtime.stats.duplicate(true)
	var other_tick:int=other_runtime.tick
	var epoch:int=main.combat_blessing._epoch
	var btn:Button=main.combat_blessing.find_child("CombatChoose0",true,false)
	check(btn!=null and btn.is_visible_in_tree() and not btn.disabled,"real actionable first pick")
	btn.pressed.emit()
	check(book.pending()==1 and get_tree().paused,"first pick consumes exactly one credit and remains paused")
	if card.change.id>=0:
		var next=waves.magic.runtimes[book.selected_slot]
		check(book.identity()!=old_spell and next.spell.id==book.identity() and next!=old_runtime and next.ready_at==old_ready and next.tick==old_tick and next.stats==old_stats,"actual changed native slot preserves cooldown, clock and paid totals")
	else:check(old_spell==book.identity() and waves.magic.runtimes[book.selected_slot]==old_runtime,"run-stat choice never replaces active prayer")
	check(waves.magic.runtimes[other_index]==other_runtime and other_runtime.stats==other_stats and other_runtime.tick==other_tick,"other active prayer retains exact runtime, native paid totals and tick")
	main.combat_blessing._choose(card.id,epoch)
	check(book.pending()==1,"duplicate old choice cannot spend next credit")
	ready=await wait_choices()
	check(ready,"second earned credit has another three real choices")
	if not ready:_finish();return
	check(GameManager.active_tick==tick and waves.age==age,"still same paused combat boundary")
	main.combat_blessing.find_child("CombatChoose1",true,false).pressed.emit()
	check(book.pending()==0 and not get_tree().paused and not main.combat_blessing.visible and not book.open,"last choice closes only dedicated reward and resumes")
	check(GameManager.player_stats.materials==wallet and GameManager.player_stats.total_kills==before_kills+1 and GameManager.run_id==run and GameManager.wave_id==generation and GameManager.visit_id==visit,"free rewards neither spend offerings nor duplicate paid kills nor invalidate arena")
	for i in 4:await get_tree().physics_frame
	check(waves.age>age and GameManager.active_tick>tick and GameManager.game_state=="fight","actual same wave simulation advances again")
	_finish()
func _finish()->void:
	print("CombatBlessing native checks: %d / %d"%[checks-failures,checks])
	if is_instance_valid(main):main.queue_free()
	get_tree().paused=false
	get_tree().quit(1 if failures else 0)
