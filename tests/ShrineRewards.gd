extends Node
## Controlled native map-consecration proof, no natural campaign clear claim.
## Disable the spawn clock only so no kills confound exact reward deltas.
const Adapter:=preload("res://scripts/prayer/ModelAdapter.gd")
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func step_director(d,n:int)->void:
	for i in n:d.tick(1.0/60.0)
func frames(n:=3)->void:
	for i in n:await get_tree().process_frame
func _run()->void:
	var main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	main.shop.prayer.session.configure(Adapter.new())
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await frames()
	main.front.start.pressed.emit()
	await frames()
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.director.interact(),"actual spatial altar opens for shrine fixture")
	await frames()
	check(main.shop.prayer.session.authored_starter(),"native starter opens actual battle authority")
	main.shop.continue_btn.pressed.emit()
	await frames()
	check(GameManager.game_state=="fight","native first trial in progress")
	main.wave_manager.set_physics_process(false)
	main.set_physics_process(false)
	AudioBus.fixture_reset()
	var d=main.director
	var wallet:int=GameManager.player_stats.materials
	var xp:int=GameManager.player_stats.xp
	var origin:Vector2=d.CENTER+d.map.shrines[0]
	main.player.global_position=origin
	step_director(d,120)
	check(AudioBus._fixture_events.filter(func(e):return e.id=="shrine_awake").is_empty(),"partial shrine produces no consecration cue")
	check(d.captured.is_empty() and GameManager.player_stats.materials==wallet and GameManager.player_stats.xp==xp,"two-second partial vigil pays nothing")
	main.player.global_position=d.CENTER
	step_director(d,1)
	main.player.global_position=origin
	step_director(d,120)
	check(d.captured.is_empty() and GameManager.player_stats.xp==xp,"leaving resets incomplete actual vigil")
	step_director(d,65)
	check(d.captured==[0] and GameManager.player_stats.materials==wallet+12 and GameManager.player_stats.xp==xp+18,"complete first shrine pays exactly twelve offerings and eighteen actual XP")
	check(AudioBus._fixture_events.filter(func(e):return e.id=="shrine_awake").size()==1,"actual completed shrine requests one consecration cue")
	step_director(d,240)
	check(AudioBus._fixture_events.filter(func(e):return e.id=="shrine_awake").size()==1,"completed shrine cannot repeat audio cue")
	check(d.captured==[0] and GameManager.player_stats.materials==wallet+12 and GameManager.player_stats.xp==xp+18,"same completed shrine cannot pay again")
	main.player.global_position=d.CENTER+d.map.shrines[1]
	step_director(d,240)
	check(d.captured==[0] and GameManager.player_stats.xp==xp+18,"second shrine in same chapter cannot farm XP")
	# Controlled chapter transition tests actual next valid shrine, not a
	# claimed natural clear or inferred win.
	GameManager.wave=6
	step_director(d,185)
	check(d.captured==[0,1] and GameManager.player_stats.xp==xp+24 and GameManager.player_stats.materials==wallet+27,"next-chapter shrine pays only six XP and actual chapter offerings")
	step_director(d,240)
	check(GameManager.player_stats.xp==xp+24,"no repeat after second consecration")
	check(GameManager.book.pending()==0,"bounded shrine rewards alone did not award an unearned level")
	main.queue_free()
	await frames()
	print("RESULT shrine reward checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
