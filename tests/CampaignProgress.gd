extends Node
## Isolated user:// fixture: validates authority and real title controls.
## Final-state setup is controlled, not a purported natural full victory.
var failures:=0
var main
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _ready()->void: call_deferred("_run")
func record_final(map_id:String,mode:String)->bool:
	GameManager.game_state="title"
	if not GameManager.select_campaign_map(map_id) or not GameManager.select_campaign_difficulty(mode): return false
	GameManager.reset()
	GameManager.wave=20
	GameManager.game_state="win"
	return GameManager.complete_map()
func _run()->void:
	var old:=ConfigFile.new()
	old.set_value("campaign","completed",["cloister","cloister","bogus",19])
	old.save(GameManager.CAMPAIGN_PROGRESS_PATH)
	GameManager.load_campaign_progress()
	check(GameManager.completed_maps==["cloister"] and GameManager.hard_completed_maps.is_empty(),"old normal save migrates without fake hard clears")
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	check(GameManager.hard_unlocked("cloister") and not GameManager.hard_unlocked("foundry"),"hard only unlocked by matching normal clear")
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	var mode:Button=main.title_screen.find_child("HardMode",true,false)
	var foundry:Button=main.title_screen.find_child("MapCard_foundry",true,false)
	var moonward:Button=main.title_screen.find_child("CharCard_moonward",true,false)
	var courier:Button=main.title_screen.find_child("CharCard_ash_courier",true,false)
	check(is_instance_valid(mode) and not mode.disabled and mode.is_visible_in_tree(),"real Realm page shows available hard mode")
	main.front.choose_pilgrim.pressed.emit()
	check(is_instance_valid(moonward) and moonward.is_visible_in_tree() and not moonward.disabled and courier.disabled,"real Pilgrim page shows earned/locked classes")
	check(not GameManager.select_campaign_character("ash_courier"),"locked role cannot be selected through authority")
	main.front.back_to_realms.pressed.emit()
	check(mode.is_visible_in_tree(),"back returns to focused realm difficulty controls")
	mode.pressed.emit()
	check(GameManager.selected_difficulty=="hard","real hard button selects opt-in difficulty")
	foundry.pressed.emit()
	check(GameManager.selected_map=="foundry" and GameManager.selected_difficulty=="normal" and mode.disabled,"switch to uncleared realm resets hard selection")
	check(not GameManager.select_campaign_difficulty("hard"),"locked hard route refused")
	GameManager.reset()
	GameManager.game_state="fight"
	GameManager.wave=20
	check(not GameManager.complete_map() and not GameManager.hard_unlocked("foundry"),"fight without victory cannot unlock")
	GameManager.game_state="gameover"
	check(not GameManager.complete_map(),"loss cannot unlock")
	GameManager.game_state="win"
	GameManager.run_difficulty="hard"
	check(not GameManager.complete_map() and "foundry" not in GameManager.completed_maps,"hard final state cannot backfill missing normal")
	check(record_final("foundry","normal"),"controlled normal final-state record")
	check(GameManager.map_unlocked("observatory") and GameManager.character_unlocked("ash_courier"),"real normal marks unlock realm and role")
	check(not GameManager.complete_map(),"duplicate final signal rejected")
	check(record_final("cloister","hard"),"controlled hard final-state record")
	check(GameManager.completed_maps==["cloister","foundry"] and GameManager.hard_completed_maps==["cloister"],"normal and hard marks independent")
	GameManager.game_state="title"
	check(GameManager.select_campaign_map("foundry") and GameManager.selected_difficulty=="normal" and GameManager.hard_unlocked("foundry"),"switch to another cleared realm requires a fresh hard opt-in")
	GameManager.completed_maps=[]
	GameManager.hard_completed_maps=[]
	GameManager.load_campaign_progress()
	check(GameManager.completed_maps==["cloister","foundry"] and GameManager.hard_completed_maps==["cloister"],"hard and normal progress persist across reload")
	check(record_final("observatory","normal") and GameManager.character_unlocked("starbound"),"Observatory normal earns unique third class")
	GameManager.game_state="title"
	check(GameManager.select_campaign_character("starbound") and GameManager.select_campaign_map("observatory") and GameManager.select_campaign_difficulty("hard"),"earned class and hard selection accepted")
	GameManager.reset()
	check(GameManager.is_hard_mode() and GameManager.run_map=="observatory" and GameManager.player_stats.max_hp==70 and is_equal_approx(GameManager.player_stats.materials_pct,0.35),"run commits mode, map and real class stat tradeoffs")
	GameManager.game_state="fight"
	check(not GameManager.select_campaign_difficulty("normal") and GameManager.is_hard_mode(),"active run cannot toggle difficulty")
	GameManager.fidelity_mode=false
	check(not GameManager.is_hard_mode(),"legacy is never hard campaign")
	get_tree().quit(1 if failures else 0)
