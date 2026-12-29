extends Node
## Native title/options UI roundtrip. Run ONLY in a new disposable Linux
## XDG profile with -- --fidelity-test. No provider is configured or queried.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Settings:=preload("res://scripts/campaign/PlayerSettings.gd")
var main
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1

func _ready()->void: _run.call_deferred()

func frames(n:=2)->void:
	for i in n:await get_tree().process_frame

func ticks(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame

func physical(code:int,pressed:bool,modified:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	event.ctrl_pressed=modified
	Input.parse_input_event(event)

func tap(code:int,modified:=false)->void:
	physical(code,true,modified)
	await frames()
	physical(code,false,modified)
	await frames()

func boot()->bool:
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames(4)
	return GameManager.fidelity_mode and main.player_settings!=null and GameManager.game_state=="title"

func close_main()->void:
	if is_instance_valid(main):
		main.queue_free()
		await frames(4)
	main=null

func button(name:String)->Button:
	return main.front.options.find_child(name,true,false) as Button

func click(name:String)->bool:
	var b:=button(name)
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:return false
	b.pressed.emit()
	await frames(3)
	return true

func open_options()->bool:
	var b:=main.title_screen.find_child("OpenOptions",true,false) as Button
	if not is_instance_valid(b) or not b.is_visible_in_tree():return false
	b.pressed.emit()
	await frames(3)
	return main.front.options.visible

func layout(label:String)->void:
	var viewport:=get_viewport().get_visible_rect()
	var options:PanelContainer=main.front.options
	var rect:=options.get_global_rect()
	check(options.is_visible_in_tree() and viewport.grow(2).encloses(rect),"actual options panel contained at "+label)
	for name in ["Language","Text","Volume","Motion","Display","move_up","move_left","move_down","move_right","cast_spell","switch_spell","interact_world","Return"]:
		var b:=button(name)
		check(is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().size.x>0 and b.get_global_rect().size.y>0 and viewport.grow(2).encloses(b.get_global_rect()),"actual "+name+" control visible and within viewport at "+label)

func test_remap(action:String,code:int)->bool:
	if not await click(action):return false
	await tap(code)
	return main.front.changing=="" and main.player_settings.values.bindings[action]==code

func file_revision()->int:
	var cfg:=ConfigFile.new()
	if cfg.load(Settings.PATH)!=OK:return -1
	return int(cfg.get_value("settings","revision",-1))

func _run()->void:
	# Refuse to run on an ordinary existing settings profile, or without
	# an explicitly selected disposable XDG user-data environment.
	if "--fidelity-test" not in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists(Settings.PATH):
		printerr("Use a fresh disposable XDG_DATA_HOME and -- --fidelity-test")
		get_tree().quit(2)
		return
	check(await boot(),"real title starts with campaign settings authority")
	if main==null or main.player_settings==null:get_tree().quit(1);return
	var s=main.player_settings
	check(s.values==Settings.defaults() and not Ui.muted and not Ui.large and not GameManager.reduced_motion and Ui.language=="en" and s.values.display_mode=="borderless","missing profile preserves default real title/settings")
	check(await open_options(),"actual title Settings button opens options")
	layout("100%")
	check(await click("Language") and Ui.language=="ru" and s.values.language=="ru","actual Language click persists RU")
	check(await click("Text") and Ui.large and s.values.large_text,"actual Text click persists 150%")
	check(await click("Volume") and Ui.muted and AudioServer.is_bus_mute(0) and s.values.muted,"actual Volume click mutes actual audio bus and persists")
	check(await click("Motion") and GameManager.reduced_motion and s.values.reduced_motion,"actual Motion click persists reduced motion")
	check(await click("Display") and s.values.display_mode=="windowed","actual Display click persists windowed alternative")
	layout("150%")
	var before:int=s.revision
	check(await click("move_left") and main.front.changing=="move_left","actual remap opens key capture")
	await tap(KEY_1)
	check(main.front.changing=="move_left" and button("move_left").text==Ui.word("key_used") and s.revision==before,"reserved slot key refused with actual visible conflict message and no write")
	await tap(KEY_Q)
	check(main.front.changing=="move_left" and button("move_left").text==Ui.word("key_used") and s.revision==before,"duplicate existing cast key refused without write")
	await tap(KEY_J,true)
	check(main.front.changing=="move_left" and button("move_left").text==Ui.word("key_used"),"modifier keypress refused visibly")
	await tap(KEY_J)
	check(main.front.changing=="" and s.values.bindings.move_left==KEY_J and s.revision==before+1,"real physical remap J accepted and saved")
	check(await test_remap("move_up",KEY_I),"real physical remap I accepted and saved")
	check(await test_remap("cast_spell",KEY_K),"real physical remap K accepted and saved")
	check(InputMap.action_get_events("move_left").size()==2 and InputMap.action_get_events("move_up").size()==2,"actual movement arrow alternatives retained")
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_LEFT
	check(event.is_action("move_left") and not event.is_action("cast_spell"),"native Left arrow still recognizes movement only")
	event.physical_keycode=KEY_K
	check(event.is_action("cast_spell"),"native K recognizes cast")
	event.physical_keycode=KEY_Q
	check(not event.is_action("cast_spell"),"old Q no longer casts")
	var cfg:=ConfigFile.new()
	check(cfg.load(Settings.PATH)==OK,"actual options wrote profile")
	var allowed_sections:Array=["bindings","settings"]
	var sections:Array=Array(cfg.get_sections())
	sections.sort()
	var keys:Array=Array(cfg.get_section_keys("settings"))
	var allowed_keys:Array=["version","revision","checksum","muted","large_text","reduced_motion","language","display_mode"]
	keys.sort();allowed_keys.sort()
	var binds:Array=Array(cfg.get_section_keys("bindings"))
	var actions:Array=Settings.ACTIONS.duplicate()
	binds.sort();actions.sort()
	check(sections==allowed_sections and keys==allowed_keys and binds==actions,"actual settings profile contains exactly permitted sections and keys, no provider data")
	check(file_revision()==s.revision,"actual persisted revision matches UI actions")
	# Test-only forced read-only state, not actual filesystem sabotage.
	var saved_revision:int=s.revision
	s.writable=false
	check(await click("Motion") and not GameManager.reduced_motion,"UI may change local setting even if save is blocked")
	var warning:String=s.last_result.get("warning","")
	var found:=false
	for label in main.front.options.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and not warning.is_empty() and warning in label.text:found=true
	check(found and file_revision()==saved_revision,"actual save warning visible; previous valid profile unchanged")
	await close_main()
	check(await boot(),"new Main instance loads actual persisted profile")
	if main==null or main.player_settings==null:get_tree().quit(1);return
	check(Ui.language=="ru" and Ui.large and Ui.muted and AudioServer.is_bus_mute(0) and GameManager.reduced_motion and main.player_settings.values.display_mode=="windowed","real reload restores language, large text, mute/audio and saved motion, not unsaved failed change")
	check(Ui.action("move_left")=="J" and Ui.action("move_up")=="I" and Ui.action("cast_spell")=="K","real reload restores native primary bindings")
	check(await open_options(),"real reloaded settings page opens")
	layout("reloaded 150%")
	# Controlled integration guard: actual legacy flag branch of options
	# does not write the campaign profile. A separate legacy launch is
	# exercised by the existing legacy regression suite.
	GameManager.fidelity_mode=false
	check(await click("Volume") and not Ui.muted and file_revision()==saved_revision,"controlled legacy option click does not overwrite campaign profile")
	GameManager.fidelity_mode=true
	await close_main()
	check(await boot() and Ui.muted and AudioServer.is_bus_mute(0),"campaign file unaffected by controlled legacy setting")
	# Actual movement through reloaded InputMap in normal peaceful world,
	# not an injected velocity; no combat or generated provider needed.
	main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front._show_pilgrim_page()
	main.start_game()
	await ticks(3)
	check(GameManager.game_state=="interlude","real campaign begins for keyboard movement")
	var start:Vector2=main.player.global_position
	physical(KEY_J,true)
	await ticks(12)
	physical(KEY_J,false)
	await ticks(2)
	var after_j:Vector2=main.player.global_position
	check(after_j.x<start.x-20 and is_equal_approx(after_j.y,start.y),"actual remapped J moves player left")
	physical(KEY_LEFT,true)
	await ticks(12)
	physical(KEY_LEFT,false)
	await ticks(2)
	var after_arrow:Vector2=main.player.global_position
	check(after_arrow.x<after_j.x-20,"actual alternate Left arrow still moves player")
	physical(KEY_I,true)
	await ticks(12)
	physical(KEY_I,false)
	await ticks(2)
	check(main.player.global_position.y<after_arrow.y-20,"actual remapped I moves player up")
	await close_main()
	print("RESULT native player settings checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
