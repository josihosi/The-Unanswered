extends Node
## Controlled native UI and feedback proof. No provider, no purported natural
## victory; actual first hit/XP/loot and real pause/loss/win view handlers.
const Ui:=preload("res://scripts/ui/Ui.gd")
var main
var checks:=0
var failures:=0
var mode:=""
func _ready()->void:_run.call_deferred()
func check(ok:bool,message:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+mode+" "+message)
	if not ok:failures+=1
func frames(n:int=3)->void:
	for i in n:await get_tree().process_frame
func physics(n:int)->void:
	for i in n:await get_tree().physics_frame
func key(code:int)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate();e.pressed=false
	Input.parse_input_event(e)
	await frames(2)
func in_view(control:Control)->bool:
	return is_instance_valid(control) and control.is_visible_in_tree() and get_viewport().get_visible_rect().grow(1.0).encloses(control.get_global_rect())
func boot(large:bool)->void:
	mode="150%" if large else "100%"
	Ui.large=large
	GameManager.completed_maps=[]
	GameManager.hard_completed_maps=[]
	GameManager.selected_map="cloister"
	GameManager.selected_character="pilgrim"
	GameManager.selected_difficulty="normal"
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames(4)
	Ui.large=large
	main.front.refresh()
	main.shop.prayer.session.configure(preload("res://scripts/prayer/ModelAdapter.gd").new())
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await frames(3)
	var role:Button=main.title_screen.find_child("CharCard_pilgrim",true,false)
	if is_instance_valid(role):role.pressed.emit()
	main.front.start.pressed.emit()
	await frames(4)
func enter_altar()->void:
	var fallback:ColorRect=main.get_node("ArenaBg")
	var floor:Node2D=main.director.floor_view
	var floor_layer:int=floor.z_index+(main.director.z_index if floor.z_as_relative else 0)
	check(main.director.is_visible_in_tree() and floor.is_visible_in_tree() and fallback.z_index<floor_layer and floor_layer<main.director.z_index,"opaque fallback lies below actual floor, altar, shrines and actors")
	check(main.director._tutorial and "follow gold arrow" in main.director.hint.text,"first campaign offers actual movement cue")
	Input.action_press("move_up")
	await physics(51)
	Input.action_release("move_up")
	await key(KEY_E)
	check(GameManager.game_state=="shop","walk and actual E opens altar")
	if GameManager.game_state!="shop":return
	var starter:Button=main.shop.prayer.find_child("AuthoredSunshard",true,false)
	check(is_instance_valid(starter),"clearly authored free offline starter in styled prayer")
	if not is_instance_valid(starter):return
	starter.pressed.emit()
	await frames(5)
	check(GameManager.book.has_attack() and not main.shop.continue_btn.disabled,"real starter binding enables start")
	await market()
	await frames(6)
	main.shop.continue_btn.pressed.emit()
	await physics(2)
func market()->void:
	# Actual market tabs are separate task surfaces. All costs remain explicit
	# even when the new pilgrim has insufficient offerings.
	main.shop.cancel_btn.pressed.emit()
	await frames(5)
	check(main.shop._current_tab=="weapon" and main.shop.weapon_section.visible and not main.shop.prayer.visible and not main.shop.deity.visible,"Market action opens prayer inventory only")
	check(main.shop.slots_label.text.begins_with("Bound prayers") and main.shop.slots_grid.get_child_count()==6,"actual inventory has six clear prayer slots")
	for tab in [1,2]:
		main.shop.tabs[tab].pressed.emit()
		await frames(5)
		var section:Control=main.shop.sections[tab]
		var others:Array=main.shop.sections.filter(func(s):return s!=section and s.visible)
		check(section.visible and others.is_empty(),"one focused body/relic market task "+str(tab))
		var purchases:Array=section.find_children("GiftPurchase_*" if tab==2 else "Purchase","Button",true,false)
		check(not purchases.is_empty(),"actual market purchase controls "+str(tab))
		for button in purchases:
			check("offerings" in button.text and button.disabled,"real visible cost and unavailable buy state "+str(tab))
			if tab==2:
				var box:Rect2=button.get_global_rect()
				var area:Rect2=section.get_global_rect()
				check(box.position.x>=area.position.x-1.0 and box.end.x<=area.end.x+1.0,"gift price button fits actual scroll viewport horizontally")
		if tab==2:
			check(purchases.size()==3 and main.shop._gift_header.visible and "One run-only gift" in main.shop._gift_header.text,"three stable gift offers and visible one-choice chapter limit")
		check(in_view(main.shop.continue_btn),"pinned next trial remains visible in market "+str(tab))
	main.shop.tabs[3].pressed.emit()
	await frames(5)
	check(main.shop.prayer.visible and main.shop.deity.visible and not main.shop.weapon_section.visible and not main.shop.body_section.visible and not main.shop.item_section.visible,"Altar returns to intimate prayer-only surface")
	check("another prayer" in Ui.trigger("weapon_hit"),"campaign trigger labels accurately describe peer-prayer damage, never ordinary guns")
func feedback()->void:
	if GameManager.game_state!="fight":
		check(false,"fixture requires native first fight")
		return
	check(main.director._first_hit_wave<0 and float(GameManager.player_stats.total_damage)==0,"no tutorial claim before actual first paid hit")
	# Real enemy from actual spawn path at a controlled position, so the
	# first prayer can reach it. This is not a claim about a natural wave.
	main.wave_manager._do_spawn(main.player.global_position+Vector2(88,0),main.wave_manager.ENEMY_TYPES[0])
	for i in 240:
		if float(GameManager.player_stats.total_damage)>0:break
		await physics(1)
	await physics(2)
	check(float(GameManager.player_stats.total_damage)>0 and main.director._first_hit_wave==1,"actual independent prayer damage triggers first-hit tutorial")
	check(AudioBus._feedback_ticks.keys().any(func(id):return String(id).begins_with("impact_")) and AudioBus._fixture_events.any(func(e):return String(e.id).begins_with("impact_")),"actual paid spell hit produced payload-specific throttled feedback event")
	check("Prayer hit" in main.director.hint.text,"single live context message confirms first paid hit")
	# Native claim path pays only once and emits feedback only for the real
	# collected material; two same-tick pickups share a throttled cue.
	var at:Vector2=main.player.global_position
	var before:int=GameManager.player_stats.materials
	var drop_scene:=preload("res://scenes/Drop.tscn")
	var a:=drop_scene.instantiate()
	main.get_node("GameObjects").add_child(a);a.global_position=at
	check(a.claim() and not a.claim() and GameManager.player_stats.materials==before+1,"actual crystal claim pays once")
	var feedback_tick:int=AudioBus._feedback_ticks.get("chime",-1)
	var b:=drop_scene.instantiate()
	main.get_node("GameObjects").add_child(b);b.global_position=at
	check(b.claim() and GameManager.player_stats.materials==before+2 and feedback_tick>=0 and AudioBus._feedback_ticks.chime==feedback_tick,"two actual pickups pay two offerings, only one same-tick cue")
	if GameManager.book.pending()==0:GameManager.add_xp(GameManager.player_stats.xp_next)
	await frames(4)
	check(GameManager.book.pending()>0 and main.combat_blessing.visible and get_tree().paused,"real XP threshold immediately opens dedicated combat reward")
	var deadline:=Time.get_ticks_msec()+60000
	while main.combat_blessing.blocks_input() and Time.get_ticks_msec()<deadline:
		if GameManager.book.choices.size()==3:
			var choice=main.combat_blessing.find_child("CombatChoose0",true,false)
			if choice!=null:choice.pressed.emit()
		await frames(1)
		OS.delay_msec(2)
	check(GameManager.book.pending()==0 and not get_tree().paused,"actual earned reward settled and same fight resumed")
func pause_and_loss()->void:
	if GameManager.game_state!="fight":return
	main._toggle_pause()
	await frames(5)
	var pause=main.pause_screen
	var resume:Button=pause.get_node("Panel/VBox/ResumeBtn")
	var context:Label=pause.find_child("CampaignSummary",true,false)
	check(pause.visible and in_view(resume) and get_viewport().gui_get_focus_owner()==resume,"actual pause one visible and keyboard-focused resume action")
	check(in_view(context) and "Normal" in context.text and not pause.get_node("Panel/VBox/Hint").visible,"pause uses one real run context rather than redundant subtitle")
	main._toggle_pause()
	await frames(2)
	var completed:int=GameManager.wave-1
	GameManager.player_stats.hp=1.0
	GameManager.player_stats.dodge=0.0
	main.player.take_damage(1000)
	await frames(6)
	var screen=main.gameover_screen
	var stats:GridContainer=screen.get_node("Panel/VBox/Stats")
	check(GameManager.game_state=="gameover" and screen.visible,"actual fatal damage opens result")
	check(in_view(stats) and in_view(screen.get_node("Panel/VBox/RestartBtn")),"result stat grid and single action fit native viewport")
	check(stats.get_node("TrialsVal").text=="%d/20"%completed and stats.get_node("PrayersVal").text=="1/6","actual completed trials and bound prayers shown without imaginary win")
	check(stats.get_node("MatsVal").text==str(GameManager.player_stats.materials) and not screen.get_node("Panel/VBox/WaveLabel").visible,"actual offerings, no duplicate decorative subtitle")
	var next:Button=screen.get_node("Panel/VBox/RestartBtn")
	check(get_viewport().gui_get_focus_owner()==next,"result primary action focused")
func controlled_win()->void:
	# Explicit controlled final-state fixture for the win/reward UI only.
	# Natural all-realm wins and Hard trials are separate telemetry runs.
	GameManager.game_state="title"
	GameManager.selected_map="cloister"
	GameManager.selected_difficulty="normal"
	GameManager.reset()
	GameManager.wave=20
	GameManager.begin_fight()
	main._show_win()
	await frames(8)
	var screen=main.win_screen
	var stats:GridContainer=screen.get_node("Panel/VBox/Stats")
	var reward:Label=screen.get_node("Panel/VBox/Sub")
	check(GameManager.game_state=="win" and screen.visible and in_view(stats) and in_view(screen.get_node("Panel/VBox/RestartBtn")),"controlled win result fits native viewport")
	check(stats.get_node("TrialsVal").text=="20/20" and reward.visible and "Moonward unlocked" in reward.text and "Hard mode unlocked" in reward.text,"actual final-state authority populates relevant unlock notice and result")
	check(screen.get_node("Panel/VBox/Title").text=="Realm consecrated" and in_view(reward),"one outcome title plus actionable earned rewards fits")
func _run()->void:
	get_tree().root.size=Vector2i(1280,720)
	for large in [false,true]:
		await boot(large)
		await enter_altar()
		await feedback()
		await pause_and_loss()
		await controlled_win()
		get_tree().paused=false
		main.queue_free()
		await frames(5)
	Ui.large=false
	print("RESULT presentation checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
