extends Node
## Controlled wave-three setup (not a claim of naturally clearing earlier
## waves). Production Main, actual native 60Hz wave/surge schedule, ordinary
## shrine, world interaction, movement input, HP and XP authorities execute.
## Already-born foes are immobilized solely to isolate the optional hazard and
## reward from unrelated kills/contact. Spawn timing and birth count unchanged.
const Ui:=preload("res://scripts/ui/Ui.gd")
var main
var director
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1

func _ready()->void: _run.call_deferred()

func release_inputs()->void:
	for action in ["move_up","move_down","move_left","move_right"]:Input.action_release(action)

func tick(n:int=1)->void:
	for i in n:
		await get_tree().physics_frame
		# Preserve native birth, enrollment and schedule. Freeze only the
		# already-enrolled ordinary test foes to isolate the real hazard.
		for e in GameManager.enemies.values():
			if is_instance_valid(e):e.immobilized=true
	await get_tree().process_frame

func wait_for(predicate:Callable,limit:int=600)->bool:
	for i in limit:
		if predicate.call():return true
		if GameManager.game_state!="fight":return false
		await tick()
	return predicate.call()

func fresh(realm:="cloister")->bool:
	release_inputs()
	if GameManager.game_state=="fight":main._leave_fight("gameover")
	elif GameManager.game_state=="shop":
		main.shop.close_shop()
	GameManager.game_state="title"
	GameManager.selected_map=realm
	GameManager.selected_difficulty="normal"
	GameManager.selected_character="pilgrim"
	main.front.refresh()
	main._show_title()
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	main.front.start.pressed.emit()
	await tick(2)
	director=main.director
	if GameManager.game_state!="interlude" or director==null:return false
	main.player.global_position=director.CENTER+director.altar
	if not director.interact():return false
	await get_tree().process_frame
	var starter:Button=main.shop.find_child("AuthoredThornWisp",true,false)
	if not is_instance_valid(starter):return false
	# Manual authored Wisp must never be invoked in this fixture; therefore
	# any health or XP change is the ordinary shrine or Daring intent.
	starter.pressed.emit()
	await get_tree().process_frame
	if not GameManager.book.has_attack():return false
	# Explicit controlled setup of the upcoming phase. No shortcuts to the
	# warning clock: ordinary WaveManager starts wave 3 from zero.
	GameManager.wave=2
	main.player.global_position=director.CENTER+director.map.shrines[0]
	main.shop.continue_btn.pressed.emit()
	await tick(2)
	GameManager.player_stats.dodge=0.0
	GameManager.player_stats.armor=0
	GameManager.player_stats.speed=200.0
	return GameManager.game_state=="fight" and GameManager.wave==3 and director.daring.state=="available"

func at_warning()->bool:
	return await wait_for(func():return main.wave_manager.surge_warning_active(),380)

func arm()->bool:
	return director.interact() and director.daring.state=="active"

func move_horizontal(action:String,count:int)->void:
	Input.action_press(action)
	await tick(count)
	Input.action_release(action)
	await tick(1)

func check_hint(large:bool,part:String)->void:
	Ui.large=large
	await tick(2)
	var cue:String=director.vigil_prompt()
	var width:float=ThemeDB.fallback_font.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,Ui.font(15)).x
	check(not director.panel.visible and not director.hint.is_visible_in_tree() and part.to_lower() in cue.to_lower() and width<220.0,"actual local Daring cue contains "+part+" and fits site without floating dashboard at "+("150%" if large else "100%"))

func baseline()->void:
	check(await fresh(),"controlled Cloister starts real native wave three")
	if GameManager.game_state!="fight":return
	check(not director.interact() and director.daring.state=="available","E before real surge warning cannot arm")
	check(await at_warning(),"actual native megawave warning arises naturally")
	check(0 in director.captured and GameManager.player_stats.xp==18 and GameManager.player_stats.materials==12,"ordinary three-second consecration exact normal XP/offerings before warning")
	check(director._vigil_site()==0,"already consecrated well still offers daring even after ordinary reward")
	var xp:int=GameManager.player_stats.xp
	var wallet:int=GameManager.player_stats.materials
	var health:float=GameManager.player_stats.hp
	await tick(365)
	check(director.daring.state=="available" and not GameManager.campaign_vigil_completed and GameManager.player_stats.xp==xp and GameManager.player_stats.materials==wallet and GameManager.player_stats.hp==health,"no opt-in means no hazard or bonus; ordinary reward unaffected")
	check(main.wave_manager.surge_birth_count>0,"real scheduled megawave births occurred during baseline")

func success()->void:
	check(await fresh() and await at_warning(),"fresh real Cloister warning after ordinary shrine")
	if GameManager.game_state!="fight":return
	var d=director.daring
	var xp:int=GameManager.player_stats.xp
	var wallet:int=GameManager.player_stats.materials
	var health:float=GameManager.player_stats.hp
	check(0 in director.captured and director._vigil_site()==0,"already claimed shrine still eligible")
	await check_hint(false,"daring")
	await check_hint(true,"daring")
	check(arm(),"production world E-equivalent explicitly arms Daring Vigil")
	if d.state!="active":return
	check(d.shrine_index==0 and d.site.is_equal_approx(director.CENTER+director.map.shrines[0]),"actual native world site and shrine identity captured")
	var start:int=d.start_tick
	director.interact()
	check(d.state=="active" and d.start_tick==start,"repeated interaction cannot restart or award")
	await check_hint(true,"east")
	await move_horizontal("move_right",11)
	check(main.player.global_position.x>d.site.x+5.0 and main.player.global_position.distance_to(d.site)<=72.0,"actual native right input sidesteps east inside well")
	check(await wait_for(func():return d.sweeps_safe>=1 or d.state!="active",150) and d.sweeps_safe==1,"first actual native sweep at 120 ticks passed")
	check(GameManager.player_stats.xp==xp,"safe first sweep cannot award early XP")
	await check_hint(false,"west")
	await move_horizontal("move_left",22)
	check(main.player.global_position.x<d.site.x-5.0 and main.player.global_position.distance_to(d.site)<=72.0,"actual native left input sidesteps west inside well")
	check(await wait_for(func():return d.sweeps_safe>=2 or d.state!="active",140) and d.sweeps_safe==2,"second actual native sweep passed")
	check(GameManager.player_stats.xp==xp and GameManager.player_stats.materials==wallet,"no interim bonus or wallet effect")
	check(await wait_for(func():return d.state!="active",140) and d.state=="completed","six-second vigil actually completes")
	check(d.last_tick-start==360 and GameManager.campaign_vigil_completed and GameManager.player_stats.xp==xp+6 and GameManager.player_stats.materials==wallet and GameManager.player_stats.hp==health,"exact 360 native ticks, +6 XP once, zero extra offerings/damage")
	await tick(30)
	check(GameManager.player_stats.xp==xp+6 and not d.can_arm(GameManager.run_id,GameManager.wave_id,GameManager.active_tick,0,d.site,main.player.global_position,true,true),"terminal success cannot repeat")
	check(main.wave_manager.surge_birth_count>0,"natural native surge births also occurred during success")
	check(not GameManager.record_daring_vigil(GameManager.run_id,GameManager.wave_id) and GameManager.player_stats.xp==xp+6,"native run authority independently rejects repeat reward")
	# Actual optional success is followed by actual ordinary damage-driven
	# terminal loss; the controlled wave setup is not a natural clear claim.
	main.player.take_damage(9999.0)
	await tick(2)
	var row:Dictionary=GameManager.Chronicle.record_for(GameManager.chronicle,"cloister","normal")
	check(GameManager.game_state=="gameover" and row.vigil and not row.cleared and not GameManager.hard_unlocked("cloister"),"actual earned vigil persists on subsequent real loss without granting a clear")
	check(GameManager.last_chronicle_marks.any(func(mark):return mark.kind=="vigil"),"actual earned optional discovery appears in terminal Chronicle marks")
	GameManager.load_campaign_progress()
	check(GameManager.Chronicle.record_for(GameManager.chronicle,"cloister","normal").vigil,"actual earned vigil persists through native config reload")
	Ui.large=false

func negative_controls()->void:
	check(await fresh() and await at_warning() and arm(),"fresh run after prior completion can arm again")
	var d=director.daring
	var xp:int=GameManager.player_stats.xp
	var wallet:int=GameManager.player_stats.materials
	var before:float=GameManager.player_stats.hp
	check(await wait_for(func():return d.state!="active",150),"stay centered until first actual unsafe sweep")
	check(d.state=="failed" and d.reason=="unsafe_sweep" and is_equal_approx(GameManager.player_stats.hp,before-7.0) and GameManager.player_stats.xp==xp and GameManager.player_stats.materials==wallet,"unsafe sweep uses real low-armor HP damage once and no reward")
	await tick(8)
	check(GameManager.player_stats.hp==before-7.0 and director._vigil_site()<0,"failed vow cannot rearm or duplicate damage")

	check(await fresh() and await at_warning() and arm(),"leave-well fixture arms")
	d=director.daring
	xp=GameManager.player_stats.xp
	wallet=GameManager.player_stats.materials
	before=GameManager.player_stats.hp
	Input.action_press("move_right")
	await tick(26)
	Input.action_release("move_right")
	check(d.state=="failed" and d.reason=="left_well" and GameManager.player_stats.xp==xp and GameManager.player_stats.materials==wallet and GameManager.player_stats.hp==before,"actual walking out forfeits only bonus; no extra tax")

	check(await fresh() and await at_warning() and arm(),"transition fixture arms")
	d=director.daring
	xp=GameManager.player_stats.xp
	wallet=GameManager.player_stats.materials
	main._on_wave_ended()
	await tick(3)
	check(d.state=="failed" and GameManager.game_state=="interlude" and GameManager.player_stats.xp==xp and GameManager.player_stats.materials==wallet,"controlled native wave-end handler cancels stale vigil with no reward")

	check(await fresh() and await at_warning() and arm(),"stale authority control arms")
	d=director.daring
	xp=GameManager.player_stats.xp
	wallet=GameManager.player_stats.materials
	# Explicit controlled invalidation without a natural wave victory.
	# Drive the actual production intent dispatcher; stale authority is
	# not allowed to continue paying XP even before its next wave begins.
	GameManager.wave_id+=1
	director.advance_vigil()
	check(d.state=="failed" and d.reason=="stale_generation" and GameManager.player_stats.xp==xp and GameManager.player_stats.materials==wallet,"stale wave generation fails without reward")

	check(await fresh() and await at_warning(),"Cloister warning for explicit legacy guard control")
	GameManager.fidelity_mode=false
	check(director._vigil_site()<0 and director.daring.state=="available","legacy flag never offers the campaign vigil even at eligible Cloister shrine")
	GameManager.fidelity_mode=true

	check(await fresh("foundry") and await at_warning(),"actual Foundry warning")
	check(director._vigil_site()<0 and director.daring.state=="available","Foundry not offered Cloister-only vigil")
	# Fixture unlock prerequisites for testing the Observatory gate, not a
	# purported natural defeat. Isolated user profile is required regardless.
	GameManager.completed_maps=["cloister","foundry"]
	check(await fresh("observatory") and await at_warning(),"actual Observatory warning")
	check(director._vigil_site()<0 and director.daring.state=="available","Observatory not offered Cloister-only vigil")

func _run()->void:
	Ui.large=false
	GameManager.completed_maps=[]
	GameManager.hard_completed_maps=[]
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	main.shop.prayer.session.configure(preload("res://scripts/prayer/ModelAdapter.gd").new())
	await baseline()
	await success()
	await negative_controls()
	release_inputs()
	Ui.large=false
	if is_instance_valid(main):
		if GameManager.game_state=="fight":main._leave_fight("gameover")
		main.queue_free()
		await get_tree().process_frame
	print("RESULT daring vigil native checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
