extends Node
## Native Main + GameManager persistence integration. Run in a fresh isolated
## user profile. Explicitly controlled final signals exercise terminal authority;
## they are NOT naturally won campaigns or model-generation evidence.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Adapter:=preload("res://scripts/prayer/ModelAdapter.gd")
const Store:=preload("res://scripts/campaign/CampaignProgressStore.gd")
var main
var checks:=0
var failures:=0
var path:String
const EPS:=2.0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func _ready()->void: _run.call_deferred()
func frames(n:=6)->void:
	for i in n:await get_tree().process_frame
func _bytes(file:String)->String:
	return FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
func _put(file:String,content:String)->bool:
	var dst:=FileAccess.open(file,FileAccess.WRITE)
	if dst==null:return false
	dst.store_string(content)
	dst.close()
	return true

func _notice(wanted:bool)->void:
	var note:Label=main.title_screen.find_child("ProgressNotice",true,false)
	if not wanted:
		check(note==null or not note.is_visible_in_tree(),"no title warning after successful known-good load")
		return
	check(is_instance_valid(note) and note.is_visible_in_tree() and not note.text.is_empty(),"visible ProgressNotice for recovered/read-only profile")
	if is_instance_valid(note):
		# Notice is inside the realm scroll; vertical scroll is intentional.
		var r:=note.get_global_rect()
		var scroll:Rect2=main.front.scroll.get_global_rect()
		check(r.size.y>0 and r.position.x>=scroll.position.x-EPS and r.end.x<=scroll.end.x+EPS,"notice has readable horizontal bounds")
		main.front.scroll.ensure_control_visible(note)
		await frames()
		check(main.front.scroll.get_global_rect().grow(EPS).encloses(note.get_global_rect()),"notice scrolls into actual viewport")

func _terminal_warning()->void:
	var note:Label=main.win_screen.find_child("ChronicleMarks",true,false) if GameManager.game_state=="win" else main.gameover_screen.find_child("ChronicleMarks",true,false)
	check(GameManager.last_chronicle_save_failed,"actual terminal reports save failure")
	check(is_instance_valid(note) and note.is_visible_in_tree() and "could not be saved" in note.text,"visible result save warning")

func _return_title()->void:
	var result:CanvasLayer=main.win_screen if GameManager.game_state=="win" else main.gameover_screen
	result.get_node("Panel/VBox/RestartBtn").pressed.emit()
	await frames()
	check(GameManager.game_state=="title" and main.front.campaign_page=="realm","actual result returns to realm selection")

func _begin(realm:String)->bool:
	var map_button:Button=main.title_screen.find_child("MapCard_"+realm,true,false)
	if not is_instance_valid(map_button) or map_button.disabled:return false
	map_button.pressed.emit()
	var normal:Button=main.title_screen.find_child("NormalMode",true,false)
	if is_instance_valid(normal):normal.pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await frames()
	var role:Button=main.title_screen.find_child("CharCard_pilgrim",true,false)
	if not is_instance_valid(role) or role.disabled:return false
	role.pressed.emit()
	main.front.start.pressed.emit()
	await frames()
	if GameManager.game_state!="interlude":return false
	# Only world position is controlled for this integration setup; actual
	# director interaction, authored UI binding & next-trial signal are native.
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

func _controlled_win()->void:
	# Explicit test fixture: call real final signal at a controlled wave index,
	# exercising the exact native terminal handler but not a natural victory.
	GameManager.wave=20
	GameManager.game_won.emit()
	await frames()
	check(GameManager.game_state=="win" and main.win_screen.visible,"controlled final signal reaches actual victory handler")

func _real_loss()->void:
	# Controlled lethal amount; actual Player.take_damage and death signal,
	# never a direct assignment of gameover state.
	main.player.take_damage(9999.0)
	await frames()
	check(GameManager.game_state=="gameover" and main.gameover_screen.visible,"actual player damage reaches native defeat")

func _archive_exists(text:String)->bool:
	var folder:=path.get_base_dir()
	for file in DirAccess.get_files_at(folder):
		if file.begins_with(path.get_file()+".corrupt.") and _bytes(folder.path_join(file))==text:return true
	return false

func _future(file:String)->bool:
	var cfg:=ConfigFile.new()
	cfg.set_value("campaign","version",99)
	cfg.set_value("campaign","future_format","opaque future save")
	return cfg.save(file)==OK

func _run()->void:
	Ui.language="en"
	Ui.large=false
	get_tree().root.size=Vector2i(1280,720)
	path=GameManager.CAMPAIGN_PROGRESS_PATH
	# Runner must provide clean isolated user data. Never overwrite an
	# unrelated existing profile even if the command is used incorrectly.
	if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") or FileAccess.file_exists(path+".bak.1"):
		check(false,"clean isolated campaign profile required")
		await finish()
		return
	var old:=ConfigFile.new()
	old.set_value("campaign","completed",["cloister","cloister","bogus",19])
	old.set_value("campaign","hard_completed",["cloister","foundry","bogus",8])
	old.set_value("display","fixture_setting","preserve")
	check(old.save(path)==OK,"controlled mixed old v1 profile")
	var old_bytes:=_bytes(path)
	GameManager.load_campaign_progress()
	check(GameManager.completed_maps==["cloister"] and GameManager.hard_completed_maps==["cloister"],"legacy known-only completion migration through actual manager")
	check(_bytes(path)==old_bytes and GameManager._campaign_revision==0,"startup migration does not rewrite legacy file")
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	if not GameManager.fidelity_mode:
		check(false,"native fidelity mode required")
		await finish()
		return
	main.shop.prayer.session.configure(Adapter.new())
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	check(not main.title_screen.find_child("HardMode",true,false).disabled,"legacy Cloister Hard visibly remains unlocked")
	check(main.title_screen.find_child("MapCard_observatory",true,false).disabled,"legacy Observatory stays locked")
	check(GameManager.character_unlocked("moonward") and not GameManager.character_unlocked("ash_courier"),"legacy role unlocks unchanged")
	await _notice(false)

	check(await _begin("foundry"),"native title and starter open Trial 1")
	if GameManager.game_state!="fight":
		await finish()
		return
	await _controlled_win()
	var saved:=Store.load_progress(path,false)
	check(saved.ok and saved.revision==1 and GameManager._campaign_revision==1,"one joint v2 revision from native terminal handler, not two")
	check(saved.normal==["cloister","foundry"] and saved.hard==["cloister"],"actual controlled completion arrays")
	check(saved.chronicle.realms.foundry.normal.cleared and saved.chronicle.realms.foundry.normal.clear_roles==["pilgrim"],"joint revision contains actual controlled terminal Chronicle role")
	check(not GameManager.last_chronicle_save_failed and not GameManager.last_chronicle_marks.is_empty(),"successful terminal reports real Chronicle marks")
	check(not GameManager.record_chronicle(false) and Store.load_progress(path,false).revision==1,"duplicate terminal cannot save again")
	var journal:Dictionary=saved.chronicle.duplicate(true)
	GameManager.load_campaign_progress()
	check(GameManager.chronicle==journal and GameManager.completed_maps==saved.normal and GameManager.hard_completed_maps==saved.hard,"actual reload preserves exact joint record")
	await _return_title()
	check(not main.title_screen.find_child("MapCard_observatory",true,false).disabled,"actual returned title shows earned realm unlock")
	await _notice(false)

	# Real early loss using native damage supplies a second revision and
	# demonstrates that loss cannot invent a new realm win or a finished trial.
	check(await _begin("foundry"),"native run for actual early loss")
	if GameManager.game_state!="fight":
		await finish()
		return
	await _real_loss()
	var loss:=Store.load_progress(path,false)
	check(loss.ok and loss.revision==2 and loss.normal==saved.normal and loss.hard==saved.hard,"real loss writes chronology once, never a new victory")
	check(loss.chronicle==journal,"trial-one loss invents no progress or discovery")
	await _return_title()
	# Controlled corruption of isolated primary: newest retained backup rev1
	# is validated. Manager startup must recover in-memory, not write any bytes.
	var bad:="[campaign]\ncompleted=["
	check(_put(path,bad),"controlled truncated primary fixture")
	GameManager.load_campaign_progress()
	main.front.refresh()
	await frames()
	check(GameManager._campaign_revision==1 and GameManager._campaign_writable and GameManager.completed_maps==saved.normal and GameManager.chronicle==journal,"actual manager recovers validated prior joint record")
	check(_bytes(path)==bad,"read-only recovery leaves original corrupt bytes untouched")
	await _notice(true)
	check(await _begin("foundry"),"native run after backup recovery")
	if GameManager.game_state!="fight":
		await finish()
		return
	await _real_loss()
	var repaired:=Store.load_progress(path,false)
	check(repaired.ok and repaired.revision==2 and repaired.normal==saved.normal and repaired.chronicle==journal,"actual authorized terminal repairs and publishes recovered record")
	check(_archive_exists(bad),"corrupted original archived byte-for-byte")
	check(not GameManager.last_chronicle_save_failed,"repaired terminal reports successful save")
	var repaired_bytes:=_bytes(path)
	await _return_title()

	# Unknown future primary cannot be overwritten by a new current-game
	# outcome, including a controlled new in-memory victory.
	check(_future(path),"controlled future primary schema")
	var future_bytes:=_bytes(path)
	GameManager.load_campaign_progress()
	main.front.refresh()
	await frames()
	check(not GameManager._campaign_writable and GameManager.completed_maps.is_empty(),"future primary blocks writes and does not fabricate current unlocks")
	await _notice(true)
	check(await _begin("cloister"),"native playable run despite read-only future profile")
	if GameManager.game_state!="fight":
		await finish()
		return
	await _controlled_win()
	check("cloister" in GameManager.completed_maps,"controlled outcome may update session-only progress")
	await _terminal_warning()
	check(_bytes(path)==future_bytes,"actual terminal cannot overwrite untouched future primary")
	await _return_title()
	await _notice(true)

	# Use the known repaired bytes from this fixture as current primary, then
	# introduce a future backup. Both files are read-only to current executable.
	check(_put(path,repaired_bytes) and _future(path+".bak.1"),"controlled valid primary with future backup")
	var backup_bytes:=_bytes(path+".bak.1")
	GameManager.load_campaign_progress()
	main.front.refresh()
	await frames()
	check(not GameManager._campaign_writable and GameManager.completed_maps==saved.normal and GameManager.hard_completed_maps==saved.hard,"future backup permits valid primary read but blocks write")
	await _notice(true)
	check(await _begin("observatory"),"native read-only profile retains earned Observatory access")
	if GameManager.game_state!="fight":
		await finish()
		return
	await _controlled_win()
	check("observatory" in GameManager.completed_maps,"controlled new outcome remains session-only")
	await _terminal_warning()
	check(_bytes(path)==repaired_bytes and _bytes(path+".bak.1")==backup_bytes,"actual terminal preserves both known primary and future backup bytes")
	await _return_title()
	await _notice(true)
	await finish()

func finish()->void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	print("RESULT campaign progress native store checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
