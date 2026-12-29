# Main.gd
extends Node2D
const Ui := preload("res://scripts/ui/Ui.gd")
var front := preload("res://scripts/ui/FrontDoor.gd").new()
var reserve_button: Button
var director
var combat_fx:Node2D
const CombatEffects:=preload("res://scripts/campaign/CombatEffects.gd")
var combat_blessing:CanvasLayer
const CombatBlessing:=preload("res://scripts/ui/CombatBlessing.gd")
var exit_dialog:CanvasLayer
const ExitDialog:=preload("res://scripts/ui/ExitVigilDialog.gd")
const Director := preload("res://scripts/campaign/MapDirector.gd")
const PlayerSettings:=preload("res://scripts/campaign/PlayerSettings.gd")
var player_settings

@onready var player: CharacterBody2D       = $GameObjects/Player
@onready var wave_manager: Node            = $WaveManager
@onready var hud: CanvasLayer              = $HUD
@onready var shop: CanvasLayer             = $Shop
@onready var title_screen: CanvasLayer     = $TitleScreen
@onready var gameover_screen: CanvasLayer  = $GameOverScreen
@onready var win_screen: CanvasLayer       = $WinScreen
@onready var pause_screen: CanvasLayer     = $PauseScreen

# Арена 1300x1300, центр (640, 390)
const ARENA_RECT := Rect2(Vector2(-10, -260), Vector2(1300, 1300))

# Screen shake
var _shake_amount: float = 0.0
const SHAKE_DECAY := 12.0
const SHAKE_MAX   := 14.0

func _ready() -> void:
	var args := OS.get_cmdline_args()
	var user_args := OS.get_cmdline_user_args()
	GameManager.fidelity_mode = "--fidelity-test" in user_args or "--offline-test" in user_args or ("--legacy" not in user_args and not Array(args).any(func(a):return "res://tests/" in String(a)))
	get_tree().auto_accept_quit=not GameManager.fidelity_mode
	if GameManager.fidelity_mode:
		GameManager.validate_campaign_selection()
		if not InputMap.has_action("interact_world"):
			InputMap.add_action("interact_world")
			var e := InputEventKey.new()
			e.physical_keycode=KEY_E
			InputMap.action_add_event("interact_world",e)
		InputMap.action_erase_events("switch_spell")
		var r := InputEventKey.new()
		r.physical_keycode=KEY_R
		InputMap.action_add_event("switch_spell",r)
		# Only the campaign profile owns these preferences. Apply after the
		# campaign's E/R defaults exist and before constructing any menu.
		player_settings=PlayerSettings.new()
		player_settings.load_profile()
		player_settings.apply_bindings()
		Ui.muted=player_settings.values.muted
		Ui.large=player_settings.values.large_text
		Ui.language=player_settings.values.language
		GameManager.reduced_motion=player_settings.values.reduced_motion
		AudioBus.set_muted(Ui.muted)
		apply_display_mode()
		$Arena.hide()
		# The opaque legacy fallback belongs below the campaign floor (-3)
		# and in-world altar/shrines (-1), never over their draw commands.
		$ArenaBg.z_index=-4
		combat_fx=CombatEffects.new()
		combat_fx.name="CombatEffects"
		add_child(combat_fx)
		director=Director.new()
		add_child(director)
		director.setup(self)
		wave_manager.campaign_director=director
		director.hide()
	else:
		$Arena.add_child(preload("res://scripts/ui/ArenaFloor.gd").new())
	title_screen.get_node("Panel/VBox/StartBtn").pressed.connect(start_game)
	gameover_screen.get_node("Panel/VBox/RestartBtn").pressed.connect(_restart)
	win_screen.get_node("Panel/VBox/RestartBtn").pressed.connect(_restart)
	pause_screen.get_node("Panel/VBox/ResumeBtn").pressed.connect(_toggle_pause)
	reserve_button = Ui.button(pause_screen.get_node("Panel/VBox"),"LoanPistol","",_toggle_loan)
	reserve_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reserve_button.hide()
	shop.continue_pressed.connect(_on_shop_continue)
	shop.leave_visit_pressed.connect(return_from_altar)
	if GameManager.fidelity_mode:
		combat_blessing=CombatBlessing.new()
		add_child(combat_blessing)
		combat_blessing.setup(self)
		GameManager.upgrade_earned.connect(combat_blessing.enqueue)
	else: GameManager.upgrade_earned.connect(shop.prayer.session.prepare_upgrade)
	GameManager.player_died.connect(_on_player_died)
	GameManager.game_won.connect(_show_win)
	GameManager.request_shake.connect(_on_request_shake)
	wave_manager.wave_ended.connect(_on_wave_ended)
	set_process_unhandled_input(true)
	GameManager.game_state = "title"
	front.setup(self,GameManager)
	if GameManager.fidelity_mode:
		exit_dialog=ExitDialog.new()
		add_child(exit_dialog)
		shop.exit_blocker=exit_dialog
	_show_title()

func _exit_tree()->void:
	if is_instance_valid(AudioBus) and GameManager.fidelity_mode:AudioBus.room("title")

func apply_display_mode()->void:
	if not GameManager.fidelity_mode or player_settings==null or DisplayServer.get_name()=="headless":return
	# The ordinary desktop fullscreen mode is borderless, not exclusive.
	# Keep the current monitor and let the OS manage alt-tab and restoration.
	var window:=get_window()
	var mode:=Window.MODE_FULLSCREEN if player_settings.values.display_mode=="borderless" else Window.MODE_WINDOWED
	if window.mode!=mode:window.mode=mode

func _process(delta: float) -> void:
	if GameManager.game_state == "fight" and not get_tree().paused:
		hud.update_hud(wave_manager.seconds_left())
		_update_shake(delta)

func _physics_process(delta: float) -> void:
	if director==null or get_tree().paused: return
	if GameManager.game_state=="interlude":
		player.advance(delta)
		hud.update_hud(0)
	director.tick(delta)

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(combat_blessing) and combat_blessing.blocks_input():return
	if is_instance_valid(exit_dialog) and exit_dialog.is_open():return
	if director!=null and event.is_action_pressed("interact_world") and director.interact():
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and (GameManager.game_state=="fight" or (GameManager.fidelity_mode and GameManager.game_state=="interlude")):
		_toggle_pause()
		get_viewport().set_input_as_handled()

func _toggle_pause() -> void:
	if is_instance_valid(combat_blessing) and combat_blessing.blocks_input():return
	if is_instance_valid(exit_dialog) and exit_dialog.is_open():return
	if GameManager.game_state!="fight" and not (GameManager.fidelity_mode and GameManager.game_state=="interlude"):
		return
	get_tree().paused = not get_tree().paused
	pause_screen.visible = get_tree().paused
	if GameManager.fidelity_mode:AudioBus.room("pause" if get_tree().paused else GameManager.game_state)
	if get_tree().paused:
		if GameManager.fidelity_mode:
			_shake_amount=0.0
			player.camera.offset=Vector2.ZERO
		_refresh_loan()
		if director!=null:
			var note:Label=pause_screen.find_child("CampaignSummary",true,false)
			if note!=null:
				note.text="%s · %s · %d/20 · %s\n%s"%[director.map.name,"Hard" if GameManager.is_hard_mode() else "Normal",GameManager.wave,"Interlude" if GameManager.game_state=="interlude" else GameManager.Campaign.phase(GameManager.wave),director.hint.text]
		pause_screen.get_node("Panel/VBox/ResumeBtn").grab_focus()
	else: get_viewport().gui_release_focus()

func request_exit(kind:String)->bool:
	if not GameManager.fidelity_mode or kind not in ["realms","quit"] or not is_instance_valid(exit_dialog) or exit_dialog.is_open():return false
	if GameManager.game_state not in ["fight","interlude","shop"]:
		if kind=="quit":
			get_tree().quit()
			return true
		return false
	return exit_dialog.request(kind,_confirm_exit,shop.visible and shop.prayer.waiting())

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and GameManager.fidelity_mode and is_instance_valid(exit_dialog):request_exit("quit")

func _confirm_exit(kind:String)->void:
	if kind not in ["realms","quit"]:return
	if GameManager.game_state in ["fight","interlude","shop"]:
		# Retire prayer request/visit tickets before invalidating campaign
		# generation. Abandonment is deliberately not a kill or victory.
		if is_instance_valid(combat_blessing):combat_blessing.cancel()
		if GameManager.visit_open:GameManager.close_visit()
		shop.close_shop()
		if director!=null:director.cancel_vigil("abandoned")
		GameManager.leave_fight("title")
		wave_manager.stop_wave()
		GameManager.book.reset(GameManager.run_id,GameManager.run_seed)
		for node in $GameObjects.get_children():
			if node!=player:node.queue_free()
		_shake_amount=0.0
		player.camera.offset=Vector2.ZERO
	get_tree().paused=false
	if kind=="quit":
		AudioBus.room("title")
		get_tree().quit()
		return
	GameManager.game_state="title"
	front.refresh()
	_show_title()
	front._show_realm_page()

func _refresh_loan() -> void:
	reserve_button.visible = player.loan_available and not GameManager.fidelity_mode
	reserve_button.text = Ui.lang("Holster borrowed pistol","Убрать запасной пистолет") if player.loan_active else Ui.lang("Draw borrowed pistol","Взять запасной пистолет")
	Ui.decor(reserve_button,"normal",17)

func _toggle_loan() -> void:
	if not get_tree().paused or GameManager.game_state!="fight" or not player.loan_available: return
	player.loan_active = not player.loan_active
	_refresh_loan()

func _on_request_shake(amount: float) -> void:
	if GameManager.reduced_motion:return
	if GameManager.fidelity_mode:amount=minf(amount,3.0)
	_shake_amount = clampf(maxf(_shake_amount, amount), 0.0, SHAKE_MAX)

func _update_shake(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	if GameManager.reduced_motion:
		_shake_amount=0.0
		cam.offset=Vector2.ZERO
		return
	if _shake_amount > 0.05:
		cam.offset = Vector2(GameManager.visual_rng.randf_range(-1, 1), GameManager.visual_rng.randf_range(-1, 1)) * _shake_amount
		_shake_amount = maxf(0.0, _shake_amount - SHAKE_DECAY * delta)
	else:
		cam.offset = Vector2.ZERO

func _restart() -> void:
	if GameManager.fidelity_mode:
		GameManager.game_state="title"
		front.refresh()
		_show_title()
		front._show_realm_page()
	else: start_game()

func start_game() -> void:
	if GameManager.game_state == "fight" or (GameManager.fidelity_mode and GameManager.game_state in ["interlude","shop"]):
		return
	if GameManager.fidelity_mode and front.campaign_page!="pilgrim":return
	get_tree().paused = false
	if GameManager.fidelity_mode:
		front.title_visibility(false)
		get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	GameManager.reset()
	if combat_fx!=null:combat_fx.leave(false)
	if director!=null:
		GameManager.wave=0
		GameManager.game_state="interlude"
		player.global_position=ARENA_RECT.get_center()
		player._sync_stats()
		player.camera.reset_smoothing()
		_character_sprite()
		director.start_run()
		AudioBus.realm_ambience(GameManager.run_map)
		AudioBus.room("interlude")
		AudioBus.play_campaign("menu_confirm")
		title_screen.hide(); gameover_screen.hide(); win_screen.hide(); shop.hide(); pause_screen.hide(); hud.show()
	else: _start_wave()

func open_altar() -> bool:
	if not GameManager.campaign_prayer_available() or not GameManager.open_altar_visit():return false
	hud.hide()
	shop.open_shop("combined" if GameManager.is_offline_practice() else "prayer")
	AudioBus.room("prayer")
	AudioBus.play_campaign("altar_open")
	return true

func open_market()->bool:
	if GameManager.is_offline_practice() or not GameManager.campaign_market_available() or not GameManager.open_altar_visit():return false
	hud.hide()
	shop.open_shop("market")
	AudioBus.room("market")
	AudioBus.play_campaign("market_open")
	return true

func return_from_altar()->bool:
	if shop.prayer.can_cancel() or not GameManager.return_from_altar():return false
	shop.close_shop()
	AudioBus.room("interlude")
	AudioBus.play_campaign("menu_cancel")
	hud.show()
	if director!=null:director.interlude()
	get_viewport().gui_release_focus()
	return true

func begin_next_trial()->bool:
	if not GameManager.fidelity_mode or GameManager.is_offline_practice() or GameManager.game_state!="interlude" or GameManager.visit_open or not GameManager.book.has_attack() or GameManager.book.pending()>0:return false
	_advance_trial()
	return true

func _character_sprite() -> void:
	var ch := GameManager.get_selected_character()
	var pspr := player.get_node_or_null("Sprite") as Sprite2D
	if pspr:
		pspr.modulate=ch.get("tint",Color.WHITE)
		if GameManager.fidelity_mode:
			var path: String="res://assets/sprites/player_"+String(ch.get("art",ch.id))+".png"
			if ResourceLoader.exists(path): pspr.texture=load(path)

func _start_wave() -> void:
	GameManager.begin_fight()
	if GameManager.fidelity_mode:
		AudioBus.room("fight")
		AudioBus.play_campaign("trial_begin")
	get_viewport().gui_release_focus()
	if director==null: player.global_position = ARENA_RECT.get_center()
	player._sync_stats()
	player.camera.reset_smoothing()
	hud.begin_wave()
	_character_sprite()
	if director!=null: director.begin_wave()
	wave_manager.start_wave(ARENA_RECT)
	if is_instance_valid(combat_blessing):combat_blessing.prewarm()
	title_screen.hide(); gameover_screen.hide(); win_screen.hide(); shop.hide(); pause_screen.hide(); hud.show()

func _leave_fight(state: String) -> bool:
	if GameManager.game_state != "fight":
		return false
	if is_instance_valid(combat_blessing):combat_blessing.cancel()
	# Death can arrive synchronously from inside an attack. Invalidate first,
	# and retire nodes after physics rather than mutating a live iteration.
	if director!=null:director.cancel_vigil("death" if state=="gameover" else "transition")
	GameManager.leave_fight(state)
	if combat_fx!=null:combat_fx.leave(state in ["interlude","win"])
	if GameManager.fidelity_mode:AudioBus.room("interlude" if state=="interlude" else "result" if state in ["gameover","win"] else "title")
	if state not in ["shop","interlude"]: shop.prayer.session.close()
	wave_manager.stop_wave()
	for node in $GameObjects.get_children():
		if node != player:
			node.queue_free()
	_shake_amount = 0.0
	player.camera.offset = Vector2.ZERO
	hud.hide()
	return true

func _on_wave_ended() -> void:
	if director!=null:
		if _leave_fight("interlude"):
			hud.show()
			director.interlude()
	elif _leave_fight("shop"):
		shop.open_shop()

func _on_shop_continue() -> void:
	if not GameManager.close_visit():
		return
	shop.close_shop()
	_advance_trial()

func _advance_trial()->void:
	GameManager.wave += 1
	GameManager.wave_changed.emit(GameManager.wave)
	_start_wave()

func _result_summary(screen: CanvasLayer, slots: int) -> void:
	if director==null: return
	var note:Label=screen.find_child("CampaignSummary",true,false)
	if note==null: return
	var pilgrim:=GameManager.get_selected_character()
	note.text="%s · %s · %s"%[director.map.name,"Hard" if GameManager.is_hard_mode() else "Normal",pilgrim.name]
	front.show_chronicle_marks(screen)
	var stats:GridContainer=screen.get_node("Panel/VBox/Stats")
	var values:={"Trials":"%d/20"%maxi(0,GameManager.wave-int(GameManager.game_state!="win")),
		"Kills":str(GameManager.player_stats.total_kills),"Dmg":str(int(GameManager.player_stats.total_damage)),
		"Mats":str(GameManager.player_stats.materials),"Lvl":str(GameManager.player_stats.level),
		"Prayers":"%d/6"%slots,"Shrines":"%d/3"%director.captured.size(),"Secret":"Found" if director.secret_claimed else "Not found"}
	for key in values:
		if stats.has_node(key+"Val"):stats.get_node(key+"Val").text=values[key]

func _on_player_died() -> void:
	var slots: int=GameManager.book.all_spells().size() if director!=null else 0
	if not _leave_fight("gameover"):
		return
	if director!=null:GameManager.record_chronicle(director.secret_claimed)
	gameover_screen.get_node("Panel/VBox/WaveLabel").text        = Ui.word("reached") % GameManager.wave
	gameover_screen.get_node("Panel/VBox/Stats/KillsVal").text  = str(GameManager.player_stats["total_kills"])
	gameover_screen.get_node("Panel/VBox/Stats/DmgVal").text    = str(int(GameManager.player_stats["total_damage"]))
	gameover_screen.get_node("Panel/VBox/Stats/MatsVal").text   = str(GameManager.player_stats["materials"])
	gameover_screen.get_node("Panel/VBox/Stats/LvlVal").text    = str(GameManager.player_stats["level"])
	_result_summary(gameover_screen,slots)
	hud.hide(); gameover_screen.show()
	gameover_screen.get_node("Panel/VBox/RestartBtn").grab_focus()

func _show_title() -> void:
	if combat_fx!=null:combat_fx.leave(false)
	if GameManager.fidelity_mode:AudioBus.room("title")
	if director!=null:
		director.hide()
		get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	hud.hide(); shop.hide(); gameover_screen.hide(); win_screen.hide(); pause_screen.hide(); title_screen.show()
	front.title_visibility(true)

func _show_win() -> void:
	var slots:int=GameManager.book.all_spells().size() if director!=null else 0
	if not _leave_fight("win"):
		return
	if director!=null:
		# One validated terminal save records both completion and actual
		# Chronicle receipt together. Direct legacy fixture callers may
		# still use complete_map() with its default immediate persistence.
		var recorded:=GameManager.complete_map(false)
		if recorded and not GameManager.record_chronicle(director.secret_claimed):
			if not GameManager._save_campaign_progress():GameManager.last_unlock+=" Progress could not be saved."
		win_screen.get_node("Panel/VBox/Title").text="Hard vigil mastered" if GameManager.is_hard_mode() else "Realm consecrated"
		var reward:Label=win_screen.get_node("Panel/VBox/Sub")
		reward.text=GameManager.last_unlock if recorded else "Victory progress could not be recorded."
		reward.visible=reward.text!=""
		_result_summary(win_screen,slots)
	win_screen.get_node("Panel/VBox/Stats/KillsVal").text = str(GameManager.player_stats["total_kills"])
	win_screen.get_node("Panel/VBox/Stats/DmgVal").text   = str(int(GameManager.player_stats["total_damage"]))
	hud.hide(); win_screen.show()
	win_screen.get_node("Panel/VBox/RestartBtn").grab_focus()

func selection_sound() -> void:
	AudioBus.play("buy")

func _input(event: InputEvent) -> void:
	if director!=null and GameManager.game_state in ["fight","interlude"] and not get_tree().paused and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F3:
		director.toggle_minimap()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(exit_dialog) and exit_dialog.is_open():return
	if GameManager.game_state=="title" and front.input(event):
		get_viewport().set_input_as_handled()
