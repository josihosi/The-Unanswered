extends Node
## Isolated-profile native Chronicle fixture.
## The first early loss uses actual title/altar/fight and Player.take_damage.
## Later explicitly controlled terminal receipts test save/UI authority; they
## do not represent naturally played trials, guardian kills, or synergy effects.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Adapter:=preload("res://scripts/prayer/ModelAdapter.gd")
const Journal:=preload("res://scripts/campaign/PilgrimChronicle.gd")
var main
var checks:=0
var failures:=0
const EPS:=2.0

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:print("PASS "+what)
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func _ready()->void: _run.call_deferred()
func frames(n:=6)->void:
	for i in n: await get_tree().process_frame

func _fits(node:Control,outer:Control,what:String)->void:
	if not is_instance_valid(node) or not is_instance_valid(outer):
		check(false,what+" exists")
		return
	var r:=node.get_global_rect()
	var box:=outer.get_global_rect().grow(EPS)
	check(node.is_visible_in_tree() and r.size.x>0 and r.size.y>0 and box.encloses(r),what+" fits: "+str(r)+" in "+str(box))
	# Compare visible siblings in the same actual layout container, not
	# ancestor rectangles (a parent's background intentionally contains it).
	for sibling in node.get_parent().get_children():
		if sibling==node or not sibling is Control or not sibling.is_visible_in_tree():continue
		var shared:=r.intersection(sibling.get_global_rect())
		check(shared.size.x<=EPS or shared.size.y<=EPS,what+" does not overlap "+str(sibling.name))

func _card_label(id:String) -> Label:
	return main.title_screen.find_child("Chronicle_"+id,true,false) as Label

func _record(id:String,mode:="normal") -> Dictionary:
	return Journal.record_for(GameManager.chronicle,id,mode)

func _marks(screen:CanvasLayer,wanted:bool) -> void:
	var label:Label=screen.find_child("ChronicleMarks",true,false)
	if not wanted:
		check(label==null or not label.is_visible_in_tree(),"no unearned terminal marks")
		return
	check(is_instance_valid(label) and label.is_visible_in_tree() and not label.text.is_empty(),"new terminal marks shown")
	if is_instance_valid(label):_fits(label,screen.get_node("Panel"),"terminal marks")
	var panel:Control=screen.get_node("Panel")
	var rect:=panel.get_global_rect()
	check(get_viewport().get_visible_rect().grow(EPS).encloses(rect),"terminal panel within 1280x720")
	var return_button:Control=screen.get_node("Panel/VBox/RestartBtn")
	_fits(return_button,panel,"terminal return action")

func _title_card(id:String,wanted:bool)->void:
	var label:=_card_label(id)
	if not wanted:
		check(label==null or not label.is_visible_in_tree(),"no Chronicle tag for unplayed realm "+id)
	else:
		var card:Control=main.title_screen.find_child("MapCard_"+id,true,false)
		_fits(label,card,"realm Chronicle "+id)
		if is_instance_valid(label):check(not label.text.is_empty(),"meaningful visible record "+id)

func _return_to_title()->void:
	var screen:CanvasLayer=main.win_screen if GameManager.game_state=="win" else main.gameover_screen
	screen.get_node("Panel/VBox/RestartBtn").pressed.emit()
	await frames()
	check(GameManager.game_state=="title" and main.front.campaign_page=="realm","return uses actual title Realm page")

func _font(large:bool)->void:
	if Ui.large==large:return
	main.front.show_options()
	await frames()
	var toggle:Button=main.front.options.find_child("Text",true,false)
	if is_instance_valid(toggle):toggle.pressed.emit()
	await frames()
	check(Ui.large==large,"actual typography option applied")
	var back:Button=main.front.options.find_child("Return",true,false)
	if is_instance_valid(back):back.pressed.emit()
	await frames()

func _begin(realm:String,hard:=false)->bool:
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	var map_button:Button=main.title_screen.find_child("MapCard_"+realm,true,false)
	if not is_instance_valid(map_button) or map_button.disabled:return false
	map_button.pressed.emit()
	if hard:
		var mode:Button=main.title_screen.find_child("HardMode",true,false)
		if not is_instance_valid(mode) or mode.disabled:return false
		mode.pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await frames()
	var role:Button=main.title_screen.find_child("CharCard_pilgrim",true,false)
	if not is_instance_valid(role) or role.disabled:return false
	role.pressed.emit()
	main.front.start.pressed.emit()
	await frames()
	if GameManager.game_state!="interlude":return false
	# Controlled position for actual E-equivalent world interaction: no fake
	# reward, no wave skip from the altar, normal native starter and continue.
	main.player.global_position=main.director.CENTER+main.director.altar
	if not main.director.interact():return false
	await frames()
	var starter:Button=main.shop.find_child("AuthoredSunshard",true,false)
	if not is_instance_valid(starter) or starter.disabled:return false
	starter.pressed.emit()
	await frames()
	if main.shop.continue_btn.disabled:return false
	main.shop.continue_btn.pressed.emit()
	await frames()
	return GameManager.game_state=="fight" and GameManager.wave==1

func _run()->void:
	get_tree().root.size=Vector2i(1280,720)
	Ui.large=false
	Ui.language="en"
	# Native test runner must supply an isolated profile. Controlled legacy
	# config represents existing bona fide clears, not a played test victory.
	var old:=ConfigFile.new()
	old.set_value("campaign","completed",["cloister"])
	old.set_value("campaign","hard_completed",["cloister"])
	check(old.save(GameManager.CAMPAIGN_PROGRESS_PATH)==OK,"isolated old-format progress fixture saved")
	GameManager.load_campaign_progress()
	check(GameManager.completed_maps==["cloister"] and GameManager.hard_completed_maps==["cloister"],"existing normal/hard authoritative clear lists unchanged")
	check(_record("cloister").cleared and _record("cloister","hard").cleared,"existing known clears migrated")
	check(_record("cloister").clear_roles.is_empty() and not _record("cloister").relic and GameManager.chronicle.discoveries.is_empty(),"no invented identity, relic, or phenomenon")
	check(not GameManager.record_chronicle(false),"title cannot submit terminal receipt")
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	check(GameManager.fidelity_mode,"campaign native mode")
	if not GameManager.fidelity_mode:
		await finish()
		return
	main.shop.prayer.session.configure(Adapter.new())
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	await frames()
	_title_card("cloister",true)
	_title_card("foundry",false)
	_title_card("observatory",false)
	check(await _begin("foundry"),"native title, altar and actual starter open first Trial")
	if GameManager.game_state!="fight":
		await finish()
		return
	# Genuine player damage/death path (controlled lethal damage; no state
	# assignment, fake victory or manually executed result-screen callback).
	main.player.take_damage(9999.0)
	await frames()
	check(GameManager.game_state=="gameover" and main.gameover_screen.visible,"ordinary native take_damage reaches real loss")
	check(_record("foundry").best_trials==0 and not _record("foundry").cleared,"trial-one loss does not invent completed trial or clear")
	check(not GameManager.hard_unlocked("foundry") and not GameManager.character_unlocked("ash_courier") and not GameManager.map_unlocked("observatory"),"loss cannot unlock realm, role, or Hard")
	check(GameManager.chronicle.discoveries.is_empty(),"no discovery recorded without observed event")
	check(not GameManager.record_chronicle(false),"duplicate loss rejected by run guard")
	_marks(main.gameover_screen,false)
	await _return_to_title()
	_title_card("foundry",false)

	# Separately controlled terminal test: simulate a known completed-trial
	# count and call the native resonance ledger endpoint. This does not claim
	# that a physical resonance occurred; consequence tests own that proof.
	await _font(true)
	check(await _begin("foundry"),"native new run for controlled Chronicle receipt")
	if GameManager.game_state!="fight":
		await finish()
		return
	GameManager.wave=4
	check(not GameManager.record_resonance("moon_ferry",GameManager.run_id-1,GameManager.wave_id),"stale observation denied")
	check(GameManager.chronicle.discoveries.is_empty(),"no persistent discovery before actual ledger input")
	check(GameManager.record_resonance("moon_ferry",GameManager.run_id,GameManager.wave_id),"controlled valid registry observation accepted")
	check(GameManager.chronicle.discoveries.is_empty(),"run discovery held until terminal record")
	main.player.take_damage(9999.0)
	await frames()
	check(GameManager.game_state=="gameover","controlled progress receipt still uses real damage death")
	check(_record("foundry").best_trials==3 and not _record("foundry").cleared and _record("foundry").clear_roles.is_empty(),"loss records exact completed trial count and no role clear")
	check(GameManager.chronicle.discoveries==["moon_ferry"],"known observed ID persisted, no inferred counterpart")
	check(not GameManager.hard_unlocked("foundry"),"incomplete progress and observation do not unlock Hard")
	_marks(main.gameover_screen,true)
	check(not GameManager.record_chronicle(false),"duplicate controlled loss refused")
	await _return_to_title()
	_title_card("foundry",true)
	_title_card("cloister",true)

	# Controlled terminal verification, explicitly NOT a natural victory:
	# exercise the actual final signal/handler/complete_map authority at
	# trial20 and the subsequent Chronicle's native win record.
	await _font(false)
	check(await _begin("foundry"),"native run for controlled final terminal")
	if GameManager.game_state!="fight":
		await finish()
		return
	GameManager.wave=20
	GameManager.game_won.emit()
	await frames()
	check(GameManager.game_state=="win" and _record("foundry").cleared and _record("foundry").best_trials==20,"controlled final receipt records normal win")
	check(_record("foundry").clear_roles==["pilgrim"],"controlled win records actual selected pilgrim only")
	check(GameManager.hard_unlocked("foundry") and GameManager.map_unlocked("observatory") and GameManager.character_unlocked("ash_courier"),"existing victory authority retains unlocks")
	check(not GameManager.record_chronicle(false),"duplicate controlled victory refused")
	_marks(main.win_screen,true)
	await _return_to_title()
	_title_card("foundry",true)
	await _font(true)
	check(await _begin("foundry",true),"native unlocked Hard selection")
	if GameManager.game_state!="fight":
		await finish()
		return
	GameManager.wave=20
	GameManager.game_won.emit()
	await frames()
	check(_record("foundry","hard").cleared and _record("foundry","hard").clear_roles==["pilgrim"],"controlled Hard victory independent of normal")
	_marks(main.win_screen,true)
	var before:Dictionary=GameManager.chronicle.duplicate(true)
	var old_normal:Array=GameManager.completed_maps.duplicate()
	var old_hard:Array=GameManager.hard_completed_maps.duplicate()
	GameManager.chronicle=Journal.empty()
	GameManager.load_campaign_progress()
	check(GameManager.chronicle==before,"versioned progress persists across actual config reload")
	check(GameManager.completed_maps==old_normal and GameManager.hard_completed_maps==old_hard,"old clear arrays persist independently")
	await _return_to_title()
	_title_card("foundry",true)
	await finish()

func finish()->void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	Ui.large=false
	print("RESULT Pilgrim Chronicle native checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
