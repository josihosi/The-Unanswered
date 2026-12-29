extends Node
## Controlled native layout integration fixture, not a natural run or a
## victory claim. The actual director and UI receive exact run seeds. Phase
## and actor placement are controlled so no prayer compiler/model or wave
## controller work is needed to verify the real dwell, heat and E reward paths.
const Layouts:=preload("res://scripts/campaign/RealmLayouts.gd")
const Rules:=preload("res://scripts/campaign/MapRules.gd")
const Adapter:=preload("res://scripts/prayer/ModelAdapter.gd")
var main
var director
var checks:=0
var failures:=0
var mode:=""
var layouts_seen:={}

func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+mode+" "+what)
	if not ok:failures+=1

func frames(n:=2)->void:
	for i in n:await get_tree().process_frame

func key_e()->void:
	get_viewport().gui_release_focus()
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_E
	e.keycode=KEY_E
	e.pressed=true
	Input.parse_input_event(e)
	await frames(1)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(2)

func advance(n:int)->void:
	# Production director tick, exact 60 Hz simulation interval; only
	# the foe/spawn controller is intentionally not started by this fixture.
	for i in n:director.tick(1.0/60.0)

func boot(id:String,run_seed:int)->void:
	GameManager.game_state="title"
	GameManager.selected_map=id
	GameManager.selected_character="pilgrim"
	GameManager.selected_difficulty="normal"
	GameManager.reset()
	# Controlled seed injection after the real reset; the layout uses the
	# persisted run map/seed pair, not a new random roll on redraw or interlude.
	GameManager.run_seed=run_seed
	GameManager.wave=0
	GameManager.game_state="interlude"
	main.player.global_position=director.CENTER
	main.player._sync_stats()
	main.title_screen.hide()
	main.shop.hide()
	main.hud.show()
	director.start_run()
	await frames(3)
	var resolved:Dictionary=Layouts.resolve(Rules.get_map(id),run_seed)
	mode=id+" seed="+str(run_seed)+" "+str(resolved.layout_id)
	check(GameManager.run_map==id and director.map==resolved,"actual start_run resolves exact map/seed")
	layouts_seen[director.map.layout_id]=true
	check(director.floor_view.map==director.map and director.floor_view.is_visible_in_tree(),"visible actual floor uses resolved layout")
	check(not director.panel.visible,"objective map is optional by default")
	director.toggle_minimap();await frames(3)
	check(director.minimap.director==director and director.minimap.is_visible_in_tree() and not director._map_details.visible,"actual toggled compact map reads exact same director without dashboard")
	director.toggle_minimap()
	check(director.altar==Rules.get_map(id).altars[0] and director.altar==resolved.altars[0],"unchanged initial altar anchor")
	var snapshot:Dictionary=director.map.duplicate(true)
	# Simulate a later selection changing, which must not reroll the run.
	GameManager.selected_map="foundry" if id=="cloister" else "cloister"
	director.start_run()
	await frames(2)
	check(director.map==snapshot and director.floor_view.map==snapshot,"same run retains layout despite title selection")
	GameManager.selected_map=id

func altar_path()->void:
	main.player.global_position=director.CENTER
	await key_e()
	check(GameManager.game_state=="interlude" and not main.shop.visible,"E outside actual altar does not open shop")
	main.player.global_position=director.CENTER+director.altar
	await key_e()
	check(GameManager.game_state=="shop" and main.shop.visible and GameManager.visit_open,"physical E at actual first altar opens native prayer surface")
	# Fixture closes visit without selecting/binding any prayer. Ordinary
	# shrine/valve/relic authority does not depend on a compiled attack.
	if GameManager.visit_open:GameManager.close_visit()
	main.shop.close_shop()
	main.hud.show()
	GameManager.wave=1
	GameManager.begin_fight()
	director.begin_wave()
	await frames(2)

func collect_shrine(index:int,expected_mats:int,expected_xp:int)->void:
	main.player.global_position=director.CENTER+director.map.shrines[index]
	var before_mats:int=GameManager.player_stats.materials
	var before_xp:int=GameManager.player_stats.xp
	var before_next:int=GameManager.player_stats.xp_next
	var before_level:int=GameManager.player_stats.level
	check(director.shrine_available(index),"resolved shrine is eligible")
	advance(179)
	check(index not in director.captured and GameManager.player_stats.materials==before_mats,"full three-second vigil required")
	advance(4)
	check(index in director.captured and GameManager.player_stats.materials==before_mats+expected_mats,"real dwell pays exact chapter offerings once")
	var level_gain:=int(before_xp+expected_xp>=before_next)
	var xp_after:=before_xp+expected_xp-(before_next if level_gain>0 else 0)
	check(GameManager.player_stats.xp==xp_after and GameManager.player_stats.level==before_level+level_gain,"real XP authority credits exact shrine XP")
	var after:int=GameManager.player_stats.materials
	var xp:int=GameManager.player_stats.xp
	var level:int=GameManager.player_stats.level
	advance(185)
	check(GameManager.player_stats.materials==after and GameManager.player_stats.xp==xp and GameManager.player_stats.level==level,"same shrine cannot pay again")

func secret_claims()->void:
	main.player.global_position=director.CENTER
	var mats:int=GameManager.player_stats.materials
	await key_e()
	check(director.secret_revealed and not director.secret_claimed and GameManager.player_stats.materials==mats,"revealed relic does not pay remotely")
	# An intentional controlled low-HP condition to verify actual +20 heal.
	GameManager.player_stats.hp=float(GameManager.player_stats.max_hp)-30.0
	var hp:float=GameManager.player_stats.hp
	main.player.global_position=director.CENTER+director.map.secret
	await key_e()
	check(director.secret_claimed and GameManager.player_stats.materials==mats+35 and is_equal_approx(float(GameManager.player_stats.hp),hp+20.0),"E at resolved revealed relic pays exact +35 offerings / +20 HP")
	await key_e()
	check(GameManager.player_stats.materials==mats+35 and is_equal_approx(float(GameManager.player_stats.hp),hp+20.0),"repeated E cannot pay or heal again")

func hidden_relic()->void:
	var mats:int=GameManager.player_stats.materials
	main.player.global_position=director.CENTER+director.map.secret
	await key_e()
	check(not director.secret_revealed and not director.secret_claimed and GameManager.player_stats.materials==mats,"hidden relic cannot be claimed even at exact position")

func cloister()->void:
	await hidden_relic()
	collect_shrine(0,12,18)
	check(not director.secret_revealed,"one true moonwell does not reveal reliquary")
	GameManager.wave=6
	director.begin_wave()
	collect_shrine(1,15,6)
	check(director.secret_revealed and director.captured_chapters==[0,1],"two actual moonwells in different chapters reveal reliquary")
	await secret_claims()

func foundry()->void:
	await hidden_relic()
	collect_shrine(0,12,18)
	check(not director.secret_revealed,"ordinary furnace shrine does not bypass quench objective")
	# Safe off-lane approach lies inside E radius but outside heated band.
	var approach:Vector2=director.CENTER+director.map.valve+Vector2(68,0)
	main.player.global_position=approach
	director.clock=6.7
	var hp:float=GameManager.player_stats.hp
	advance(1)
	check(director.heat_warning_at(director.CENTER+director.map.valve) and not director.heat_warning_at(approach) and is_equal_approx(float(GameManager.player_stats.hp),hp),"actual hot warning at valve and safe off-lane approach")
	await key_e()
	check(director.suppression>0.0 and director.valve_chapters==[0] and not director.secret_revealed,"real first E quench earns one chapter")
	await key_e()
	check(director.valve_chapters==[0],"repeat E while recharging cannot earn duplicate")
	GameManager.wave=6
	director.begin_wave()
	# Advance production suppression timer at a safe position; remaining
	# phase setup intentionally selects a real subsequent red-warning time.
	advance(665)
	director.clock=15.8
	check(director.can_earn_valve_credit() and director.heat_warning_at(director.CENTER+director.map.valve),"next chapter real red warning is eligible")
	await key_e()
	check(director.suppression>0.0 and director.valve_chapters==[0,1] and director.secret_revealed,"second real E quench reveals Cinder Seal")
	await secret_claims()

func observatory()->void:
	await hidden_relic()
	var first:int=director.beacon
	main.player.global_position=director.CENTER+director.map.shrines[first]
	check(director.beacon_for_moth(main.player.global_position)==main.player.global_position,"moth and star use actual selected shrine world position")
	director.clock=10.8
	advance(20)
	var next:int=director.beacon
	check(next==(first+1)%director.map.shrines.size() and director.dwell==0.0 and director.active_shrine<0,"real star shift invalidates incomplete vigil")
	check(director.beacon_for_moth(main.player.global_position)==Vector2.INF,"previous star anchor no longer active")
	main.player.global_position=director.CENTER+director.map.shrines[next]
	check(director.beacon_for_moth(main.player.global_position)==main.player.global_position and director.star_label.visible,"new star target and live context follow resolved anchor")
	# Start standard chapter states and use normal rotating-beacon index
	# (wave 1→0, wave 6→2, wave 11→1) to earn all three actual shrine credits.
	director.begin_wave()
	collect_shrine(director.beacon,12,18)
	GameManager.wave=6
	director.begin_wave()
	collect_shrine(director.beacon,15,6)
	check(not director.secret_revealed,"two stars do not reveal observatory relic")
	GameManager.wave=11
	director.begin_wave()
	collect_shrine(director.beacon,18,6)
	check(director.captured.size()==3 and director.captured_chapters==[0,1,2] and director.secret_revealed,"three actual active stars expose missing vertex")
	await secret_claims()

func _ready()->void:_run.call_deferred()

func _run()->void:
	get_tree().root.size=Vector2i(1280,720)
	# Isolated fixture unlocks map selection in memory only; never calls
	# complete_map, saves, provider submission or binds a starter.
	GameManager.completed_maps=["cloister","foundry"]
	GameManager.hard_completed_maps=[]
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames(4)
	check(GameManager.fidelity_mode and is_instance_valid(main.director),"native campaign fixture initialized")
	if not is_instance_valid(main.director):
		get_tree().quit(1)
		return
	director=main.director
	main.shop.prayer.session.configure(Adapter.new())
	# The real director receives controlled 60 Hz ticks instead of the
	# frame loop; its input path and UI remain active.
	main.set_process(false)
	main.set_physics_process(false)
	main.wave_manager.set_physics_process(false)
	for id in ["cloister","foundry","observatory"]:
		for run_seed in [0,1,2]:
			await boot(id,run_seed)
			await altar_path()
			if GameManager.game_state=="fight":
				match id:
					"cloister": await cloister()
					"foundry": await foundry()
					"observatory": await observatory()
			# Actual interlude rotates into each layout's next altar.
			GameManager.game_state="interlude"
			director.interlude()
			check(director.altar==director.map.altars[posmod(GameManager.wave,director.map.altars.size())],"later altar follows resolved layout")
	check(layouts_seen.size()==9,"all nine native variant IDs exercised")
	main.queue_free()
	await frames(3)
	print("RESULT realm layout native variants=",layouts_seen.size()," checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
