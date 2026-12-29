extends SceneTree
## Pure allowlist and real isolated persistence/InputMap checks.
## Does not write or read the player's ordinary settings profile.
const Settings:=preload("res://scripts/campaign/PlayerSettings.gd")
const Store:=preload("res://scripts/campaign/AtomicConfigStore.gd")
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1

func _initialize()->void:
	var p:="user://settings-fixture-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	var s:=Settings.new(p)
	check(s.load_profile().get("status")=="new" and s.values==Settings.defaults(),"old missing settings profile defaults unchanged")
	var raw:Dictionary={"muted":true,"large_text":"yes","reduced_motion":false,"language":"xx","display_mode":"exclusive","provider":{"api_key":"never persist this"},"bindings":{"move_up":KEY_J,"cast_spell":0,"unknown":KEY_Z}}
	var clean:=Settings.sanitize(raw)
	check(clean.muted and not clean.large_text and not clean.reduced_motion and clean.language=="en" and clean.display_mode=="borderless" and clean.bindings.move_up==KEY_J and clean.bindings.cast_spell==KEY_Q and not clean.has("provider") and not clean.bindings.has("unknown"),"strict actual bools, invalid unbound resets, unknown provider/config dropped")
	clean=Settings.sanitize({"bindings":{"move_up":KEY_Q,"move_right":KEY_Q}})
	check(clean.bindings==Settings.PRIMARY,"duplicate or conflicting bindings restore usable complete defaults")
	for key in [0,KEY_ESCAPE,KEY_TAB,KEY_ENTER,KEY_SPACE,KEY_CTRL,KEY_ALT,KEY_SHIFT,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_LEFT,KEY_HOME,KEY_PAGEUP,99999999]:
		check(not s.set_binding("cast_spell",key),"reserved/invalid/foreign movement alternate rejected "+str(key))
	check(not s.set_binding("fake_action",KEY_J),"unknown action rejected")
	check(s.set_binding("cast_spell",KEY_F5) and s.set_binding("cast_spell",KEY_J),"safe unused function and letter remaps")
	check(not s.set_binding("move_up",KEY_J) and s.values.bindings.move_up==KEY_W,"duplicate remap does not mutate usable actions")
	check(not s.set_binding("cast_spell",KEY_E),"interaction key conflict rejected")
	check(s.set_binding("move_up",KEY_UP) and s.binding_codes("move_up")==[KEY_UP],"own arrow alternate deduplicated")
	check(s.set_binding("move_up",KEY_I) and s.binding_codes("move_up")==[KEY_I,KEY_UP],"native movement alternative preserved")
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=KEY_K
	event.ctrl_pressed=true
	check(not s.bind_event("switch_spell",event),"modified keypress cannot become plain remap")
	event.ctrl_pressed=false
	check(s.bind_event("switch_spell",event),"physical native unmodified keypress accepted")
	check(s.set_language("ru") and not s.set_language("xx") and s.values.language=="ru","only actual supported language settings accepted")
	check(s.values.display_mode=="borderless" and s.set_display_mode("windowed") and not s.set_display_mode("exclusive") and s.values.display_mode=="windowed","borderless default and only explicit windowed alternative accepted")
	s.set_flags(true,true,true)
	var saved:=s.save_profile()
	check(saved.get("ok",false) and s.revision==1,"actual v1 profile saved at revision one")
	var reload:=Settings.new(p)
	check(reload.load_profile().get("ok",false) and reload.values==s.values and reload.revision==1,"actual persisted flags and remapped physical keys reload unchanged")
	var loaded:=ConfigFile.new()
	check(loaded.load(p)==OK and loaded.get_sections().size()==2 and loaded.has_section("settings") and loaded.has_section("bindings") and loaded.get_section_keys("bindings").size()==7,"only allowed preference and binding sections written")
	# Actual InputMap state and native key matching, then restore original
	# events in this fixture process. The supported alternate still works.
	var original:Dictionary={}
	for action in Settings.ACTIONS:
		original[action]=InputMap.action_get_events(action) if InputMap.has_action(action) else null
	reload.apply_bindings()
	check(InputMap.action_get_events("move_up").size()==2 and InputMap.action_get_events("cast_spell").size()==1,"real InputMap events rebuilt with movement alternate")
	event=InputEventKey.new()
	event.physical_keycode=KEY_J
	check(event.is_action("cast_spell"),"native remapped cast key recognized")
	event.physical_keycode=KEY_UP
	check(event.is_action("move_up") and not event.is_action("cast_spell"),"native arrow still works without duplicate cast")
	event.physical_keycode=KEY_Q
	check(not event.is_action("cast_spell"),"old primary no longer casts")
	for action in Settings.ACTIONS:
		if original[action]==null:InputMap.erase_action(action)
		else:
			InputMap.action_erase_events(action)
			for old in original[action]:InputMap.action_add_event(action,old)
	# A valid earlier v1 record lacks the optional display field, but keeps
	# every other preference and loads the new safe borderless default.
	var prior:=ConfigFile.new()
	prior.load(p)
	prior.erase_section_key("settings","display_mode")
	prior.set_value("settings","checksum",Store.digest_config(prior,"settings","checksum"))
	var old_path:=p+".older"
	check(prior.save(old_path)==OK,"fixture writes earlier v1 without display mode")
	var migrated:=Settings.new(old_path)
	check(migrated.load_profile().get("ok",false) and migrated.values.display_mode=="borderless" and migrated.values.muted and migrated.values.language=="ru" and migrated.values.bindings==reload.values.bindings,"older valid v1 loads borderless while preserving existing preferences")
	# An unsupported future record may not be overwritten by this client.
	var future:=ConfigFile.new()
	future.set_value("settings","version",2)
	future.set_value("settings","revision",5)
	future.set_value("settings","checksum",Store.digest_config(future,"settings","checksum"))
	var fpath:=p+".future"
	check(future.save(fpath)==OK,"fixture writes unknown future version")
	var blocked:=Settings.new(fpath)
	var result:=blocked.load_profile()
	check(not result.get("writable",true) and blocked.values==Settings.defaults(),"unknown future version remains read-only with safe defaults")
	blocked.set_flags(true,true,true)
	check(not blocked.save_profile().get("ok",false),"cannot overwrite unsupported version")
	var intact:=ConfigFile.new()
	check(intact.load(fpath)==OK and intact.get_value("settings","version")==2,"future record preserved")
	# No normal profile or provider metadata is accessed by these tests.
	for test_path in [p,fpath,old_path]:
		for suffix in ["",".bak",".tmp",".backup",".temp"]:
			var file:String=test_path+suffix
			if FileAccess.file_exists(file):DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("RESULT player settings checks=",checks," failures=",failures)
	quit(1 if failures else 0)
