extends Node
## Native owner integration proof. The actual title, pause, altar, and
## exit modal receive synthetic input, with no user GUI/OS close and no
## paid provider. The delayed offline scripted transport tests genuine
## session-ticket cancellation and stale-response handling.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Inert:=preload("res://scripts/prayer/ModelAdapter.gd")
const Scripted:=preload("res://tests/ScriptedTransport.gd")
var main
var checks:=0
var failures:=0
var mode:=""
var chronicle_before:Dictionary
var normal_before:Array
var hard_before:Array

func check(ok:bool,msg:String)->bool:
	checks+=1
	print(("PASS " if ok else "FAIL ")+mode+" "+msg)
	if not ok:failures+=1
	return ok

func frames(n:=3)->void:
	for i in n:await get_tree().process_frame

func ticks(n:=1)->void:
	for i in n:await get_tree().physics_frame

func press(code:int)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(2)

func click(b:Button)->bool:
	if not check(is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled,"native mouse target "+str(b.name if is_instance_valid(b) else "missing")):return false
	var at:=b.get_global_rect().get_center()
	var movement:=InputEventMouseMotion.new()
	movement.position=at
	movement.global_position=at
	Input.parse_input_event(movement)
	await frames(1)
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=at
	e.global_position=at
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(4)
	return true

func checkpoint()->Dictionary:
	return {"state":GameManager.game_state,"run":GameManager.run_id,"generation":GameManager.wave_id,"visit":GameManager.visit_id,"visit_open":GameManager.visit_open,"paused":get_tree().paused}

func saved_progress_unchanged()->bool:
	return GameManager.chronicle==chronicle_before and GameManager.completed_maps==normal_before and GameManager.hard_completed_maps==hard_before and GameManager._terminal_chronicle_receipt.is_empty()

func assert_buttons(items:Array,parent_rect:Rect2,what:String)->void:
	for i in items.size():
		var a:Control=items[i]
		if not check(is_instance_valid(a) and a.is_visible_in_tree(),what+" visible "+str(i)):continue
		var r:=a.get_global_rect()
		check(parent_rect.grow(1).encloses(r) and get_viewport().get_visible_rect().grow(1).encloses(r) and r.size.x>0 and r.size.y>0,what+" contained "+str(a.name))
		for j in range(i+1,items.size()):
			if is_instance_valid(items[j]):
				check(not r.intersects(items[j].get_global_rect()),what+" nonoverlap "+str(a.name)+"/"+str(items[j].name))

func title_buttons()->void:
	if main.front.campaign_page!="home":
		var back:Button=main.title_screen.find_child("BackToHome",true,false)
		check(is_instance_valid(back) and back.is_visible_in_tree() and not back.disabled,"realm Back leads to main menu")
		return
	var home:Control=main.front.home_page
	var quit:Button=home.find_child("QuitGame",true,false)
	var settings:Button=home.find_child("OpenOptions",true,false)
	var begin_button:Button=home.find_child("OfflinePractice",true,false)
	assert_buttons([begin_button,settings,quit],home.get_global_rect(),"title")
	if is_instance_valid(quit):
		check(not quit.disabled and quit.focus_mode!=Control.FOCUS_NONE,"title Quit is actual enabled secondary control")

func pause_buttons()->void:
	var p:Control=main.pause_screen.get_node("Panel")
	var resume:Button=main.pause_screen.find_child("ResumeBtn",true,false)
	var home:Button=main.pause_screen.find_child("ReturnRealms",true,false)
	var quit:Button=main.pause_screen.find_child("ExitGame",true,false)
	assert_buttons([resume,home,quit],p.get_global_rect(),"pause")
	check(get_viewport().gui_get_focus_owner()==resume,"pause defaults to Resume")

func boot(large:bool)->void:
	mode="150%" if large else "100%"
	Ui.large=large
	Ui.language="en"
	GameManager.selected_map="cloister"
	GameManager.selected_character="pilgrim"
	GameManager.selected_difficulty="normal"
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames(5)
	# If saved settings restore a different scale, set this fixture's
	# explicit mode and refresh the actual title controls.
	Ui.large=large
	main.front.refresh()
	await frames(3)
	main.shop.prayer.session.configure(Inert.new())
	check(GameManager.fidelity_mode and is_instance_valid(main.exit_dialog) and not get_tree().auto_accept_quit,"actual Main owns custom OS-close handler")
	title_buttons()

func begin()->bool:
	if main.front.campaign_page=="home":
		if not await click(main.title_screen.find_child("OfflinePractice",true,false)):return false
	if not check(main.title_screen.visible and main.front.campaign_page=="realm","actual title realm page"):return false
	if not await click(main.title_screen.find_child("MapCard_cloister",true,false)):return false
	if not await click(main.front.choose_pilgrim):return false
	if not await click(main.title_screen.find_child("CharCard_pilgrim",true,false)):return false
	if not await click(main.front.start):return false
	await ticks(2)
	return check(GameManager.game_state=="interlude" and GameManager.wave==0 and not get_tree().paused,"actual title/pilgrim starts initial peaceful interlude")

func pause_and_return(expect_state:String)->void:
	get_viewport().gui_release_focus()
	await press(KEY_ESCAPE)
	if not check(GameManager.game_state==expect_state and get_tree().paused and main.pause_screen.visible,"Escape pauses actual "+expect_state):return
	pause_buttons()
	var state:=checkpoint()
	var old_magic=main.wave_manager.magic
	var scene_objects:int=main.get_node("GameObjects").get_child_count()
	var home:Button=main.pause_screen.find_child("ReturnRealms",true,false)
	if not await click(home):return
	check(main.exit_dialog.is_open() and get_tree().paused and main.exit_dialog._kind=="realms","pause ReturnRealms opens actual confirmation")
	await press(KEY_ESCAPE)
	check(not main.exit_dialog.is_open() and main.pause_screen.visible and checkpoint()==state and main.wave_manager.magic==old_magic and main.get_node("GameObjects").get_child_count()==scene_objects,"cancel preserves paused "+expect_state+", precise run/visit/generation and live objects")
	check(saved_progress_unchanged(),"cancel cannot change Chronicle or realm clears")
	if not await click(home):return
	if not await click(main.exit_dialog.abandon_button):return
	await frames(4)
	check(not main.exit_dialog.is_open() and GameManager.game_state=="title" and main.title_screen.visible and main.front.campaign_page=="realm" and not main.pause_screen.visible and not get_tree().paused,"confirm safely abandons "+expect_state+" to actual realm title")
	check(GameManager.wave_id>int(state.generation) and not GameManager.live(state.generation) and not GameManager.visit_open and not GameManager.book.open,"abandon retires generation and closes visit/authority")
	check(main.wave_manager.magic==null and GameManager.book.all_spells().is_empty() and main.shop.prayer.session.phase=="closed","no stale runtime, bound prayers or prayer session after abandonment")
	if old_magic!=null:check(old_magic.stopped,"actual old runtime was stopped")
	check(main.get_node("GameObjects").get_child_count()==1 and saved_progress_unchanged(),"combat nodes retired; no fabricated Chronicle or completion")
	title_buttons()

func enter_altar()->bool:
	get_viewport().gui_release_focus()
	Input.action_press("move_up")
	await ticks(51)
	Input.action_release("move_up")
	await press(KEY_E)
	return check(GameManager.game_state=="shop" and main.shop.visible and GameManager.visit_open,"actual movement plus physical E opens altar")

func combat_abandon()->void:
	if not await begin():return
	if not await enter_altar():return
	var starter:Button=main.shop.find_child("AuthoredSunshard",true,false)
	if not await click(starter):return
	check(GameManager.book.has_attack() and GameManager.book.all_spells().size()==1,"real authored Sunshard bound offline")
	if not await click(main.shop.continue_btn):return
	await ticks(3)
	if not check(GameManager.game_state=="fight" and main.wave_manager.magic!=null,"real native prayer runtime started"):return
	await pause_and_return("fight")

func pending_exit()->void:
	if not await begin():return
	if not await enter_altar():return
	var session=main.shop.prayer.session
	var adapter:=Scripted.new()
	adapter.script_calls=[["weave",{}]]
	adapter.delayed=true
	session.configure(adapter)
	session.enable(true)
	check(session.submit("A test spark toward nearby foes"),"controlled offline scripted transport receives actual PrayerSession submission")
	for i in 20:
		if adapter.requests>0:break
		await frames(1)
	if not check(adapter.requests==1 and not adapter.issued.is_empty() and main.shop.prayer.waiting() and not session._ticket.is_empty(),"offline delayed request leaves actual pending ticket"):return
	var state:=checkpoint()
	var ticket:Dictionary=session._ticket.duplicate(true)
	var attempt:int=session.attempt
	var cancelled:int=adapter.cancelled
	# Synthetic OS window-close notification delivered to the real owner.
	# Never confirm Quit; the test process only quits at fixture completion.
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await frames(4)
	check(main.exit_dialog.is_open() and main.exit_dialog._kind=="quit" and get_tree().paused and main.exit_dialog.body_label.text.contains("pending prayer") and main.exit_dialog.body_label.text.contains("charges"),"OS-close enters safe quit modal with pending request notice")
	check(session._ticket==ticket and adapter.cancelled==cancelled and GameManager.visit_open,"unconfirmed window close does not cancel pending request or abandon")
	main.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await frames(2)
	check(main.exit_dialog.is_open() and main.exit_dialog._kind=="quit" and session._ticket==ticket,"repeated OS close cannot bypass confirmation")
	await press(KEY_ESCAPE)
	check(not main.exit_dialog.is_open() and checkpoint()==state and main.shop.visible and main.shop.prayer.waiting() and session._ticket==ticket and session.attempt==attempt and adapter.cancelled==cancelled,"Escape restores unpaused altar with intact delayed request")
	check(main.request_exit("realms"),"explicit return request can abandon active altar without OS quit")
	await frames(3)
	if not await click(main.exit_dialog.abandon_button):return
	await frames(4)
	check(GameManager.game_state=="title" and main.title_screen.visible and not main.shop.visible and not get_tree().paused,"explicit return from pending altar safely returns to realms")
	check(adapter.cancelled==cancelled+1 and session.phase=="closed" and session._ticket.is_empty() and session.attempt>attempt and session._visit==-1,"actual session invalidation cancels delayed adapter request exactly once")
	check(not GameManager.visit_open and not GameManager.book.open and GameManager.wave_id>int(state.generation),"abandon invalidates visit authority and active generation")
	adapter.replay()
	await frames(4)
	check(session.phase=="closed" and session._ticket.is_empty() and session.offers.is_empty() and GameManager.book.all_spells().is_empty() and adapter.requests==1 and adapter.cancelled==cancelled+1,"late cancelled scripted response cannot resurrect prayer or spend a call")
	check(saved_progress_unchanged(),"pending prayer abandonment and late response cannot fabricate Chronicle or clears")

func _ready()->void:_run.call_deferred()

func _run()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(1280,720)
	chronicle_before=GameManager.chronicle.duplicate(true)
	normal_before=GameManager.completed_maps.duplicate()
	hard_before=GameManager.hard_completed_maps.duplicate()
	for large in [false,true]:
		await boot(large)
		if await begin():await pause_and_return("interlude")
		# One real compiler/runtime path, plus one actual pending offline
		# transport path; avoid redundant proof workloads at both scales.
		if not large:await combat_abandon()
		else:await pending_exit()
		get_tree().paused=false
		main.queue_free()
		await frames(5)
	Ui.large=false
	Ui.language="en"
	get_tree().auto_accept_quit=true
	print("RESULT native exit vigil checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
