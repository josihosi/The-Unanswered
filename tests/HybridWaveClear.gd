extends Node
## Native normal campaign, weak short-range automatic attack + zero-damage
## support. Controlled timer boundary is explicitly not a natural run.
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
var main
var checks:=0
var failures:=0
var ended:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func frames(n:=4)->void:
	for i in n:await get_tree().process_frame
func ticks(n:int)->void:
	for i in n:await get_tree().physics_frame
func release_move()->void:
	for action in ["move_up","move_left","move_down","move_right"]:Input.action_release(action)
func pursue(target:Vector2)->void:
	release_move()
	if not target.is_finite():return
	var delta:Vector2=target-main.player.global_position
	if absf(delta.x)>8:Input.action_press("move_right" if delta.x>0 else "move_left")
	if absf(delta.y)>8:Input.action_press("move_down" if delta.y>0 else "move_up")
func resolve_blessings()->void:
	var deadline:=Time.get_ticks_msec()+60000
	while main.combat_blessing.blocks_input() and Time.get_ticks_msec()<deadline:
		if GameManager.book.choices.size()==3:
			var button=main.combat_blessing.find_child("CombatChoose0",true,false)
			if button!=null:button.pressed.emit()
		await frames(1)
		OS.delay_msec(2)
func _bind(id:String,edit:int)->bool:
	var result:=Starter.compile(id)
	if not result.has("spell"):return false
	var proof:=Balance.new().evaluate(result.spell)
	var offer:Dictionary=GameManager.book.issue(result.spell,edit,proof)
	return not offer.is_empty() and GameManager.book.bind_slot(offer.id,edit,false,GameManager.player_stats)
func _run()->void:
	if not GameManager.explicit_fidelity_test():get_tree().quit(2);return
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	main.title_screen.find_child("BeginCampaign",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	main.front.start.pressed.emit()
	await frames()
	main.shop.prayer.session.configure(preload("res://scripts/prayer/ModelAdapter.gd").new())
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.director.interact(),"actual first normal altar")
	check(_bind("moonring",1),"actual proof-backed short-range automatic attack")
	GameManager.player_stats.materials=24
	check(GameManager.book.restart_visit() and _bind("rain_bead",2),"actual proof-backed zero-damage support in second independent slot")
	main.shop.prayer.session._upgrades()
	await frames()
	main.shop.continue_btn.pressed.emit()
	await frames()
	main.player.global_position=main.director.CENTER+main.director.next_gate()
	check(main.director.interact(),"actual next trial starts normal combat")
	var waves=main.wave_manager
	waves.wave_ended.connect(func():ended+=1)
	for i in 1600:
		if not GameManager.enemies.is_empty():break
		await ticks(1)
	check(GameManager.game_state=="fight" and not GameManager.enemies.is_empty() and GameManager.campaign_ordinary_kills==0,"ordinary registered enemy actually spawned before zero-kill cutoff")
	if GameManager.enemies.is_empty():_finish();return
	var generation:int=GameManager.wave_id
	var kills:int=GameManager.player_stats.total_kills
	var wallet:int=GameManager.player_stats.materials
	var serials:Array=GameManager.enemies.keys()
	# Controlled boundary: only change this fixture's timer, before actual
	# _physics_process delivery. No kill/phase/time payment fabricated.
	waves.timeout_tick=waves.age+2
	await ticks(4)
	check(waves.clearing and GameManager.campaign_clearing and GameManager.game_state=="fight" and ended==0 and GameManager.wave_id==generation and GameManager.campaign_ordinary_kills==0,"zero kills at timer cannot clear or retire native arena")
	check(waves.deadlines.is_empty() and waves.clear_population().y>0 and waves.clear_target_position().is_finite(),"actual population visible and no future spawn deadlines")
	# Controlled native bridge classification, not a spell proof: charmed
	# originals temporarily stop being targetable but cannot vanish as kills.
	var world=waves.magic.runtimes[0].world
	for id in serials:world.direct(id,"charm",Vector2.ZERO)
	await ticks(12)
	check(waves.clear_population().x==0 and waves.clear_population().y==serials.size() and GameManager.game_state=="fight" and ended==0 and GameManager.player_stats.total_kills==kills and GameManager.player_stats.materials==wallet,"native temporary allies never count as kills and do not pass empty active population")
	check(GameManager.enemies.keys()==serials and waves.deadlines.is_empty(),"no real new births after clear deadline")
	for id in serials:world.direct(id,"",Vector2.ZERO)
	await ticks(2)
	check(waves.clear_population().x>0,"same original bodies return as valid targets after release")
	# Actual native automatic casts while moving toward living enemies, no Q
	# or direct combat damage. Resolve any authentic earned reward separately.
	var saw_grace:=false
	for i in 2400:
		if GameManager.game_state!="fight":break
		if main.combat_blessing.blocks_input():
			release_move();await resolve_blessings()
		if waves.clear_ready_at>=0:saw_grace=true
		pursue(waves.clear_target_position())
		await ticks(1)
	release_move()
	check(GameManager.player_stats.total_kills>kills and GameManager.player_stats.total_damage>0,"real automatic prayer killed original foes by actual native contact")
	check(saw_grace,"one-second actual collection grace after final ordinary death")
	check(GameManager.game_state=="interlude" and ended==1 and GameManager.wave_id!=generation and not GameManager.campaign_clearing,"only actual ordinary defeats and cleared population grant one interlude")
	if GameManager.game_state!="interlude":_finish();return
	var after:int=GameManager.player_stats.materials
	await ticks(30)
	check(GameManager.player_stats.materials==after and ended==1,"no duplicate payout or completion after interlude")
	# Explicit diagnostic no-body/no-kill classification on a new genuine
	# trial before its first scheduled spawn, not a normal gameplay outcome.
	main.player.global_position=main.director.CENTER+main.director.next_gate()
	check(main.director.interact(),"actual next trial after clear")
	check(GameManager.campaign_ordinary_kills==0 and not waves.clearing,"new actual wave resets ordinary count and clearing phase")
	waves.timeout_tick=waves.age+1
	await ticks(4)
	check(waves.clearing and waves.clear_block=="no_kills" and GameManager.game_state=="fight" and ended==1,"impossible empty no-defeat phase honestly refuses victory")
	_finish()
func _finish()->void:
	release_move()
	print("RESULT hybrid wave clear checks=",checks," failures=",failures)
	if is_instance_valid(main):main.queue_free()
	get_tree().paused=false
	await frames()
	get_tree().quit(1 if failures else 0)
