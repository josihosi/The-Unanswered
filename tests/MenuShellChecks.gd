extends Node
## Native shell/geometry/focus acceptance only, no graphical quality claim.
## Expected invocation: clean isolated user profile, --fidelity-test.
## Never activate QuitGame, never enable a live provider, never start combat.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Adapter:=preload("res://scripts/prayer/ModelAdapter.gd")
const EPS:=2.0
const HOME_ACTIONS:=["BeginCampaign","OpenChronicle","OpenOptions","QuitGame"]
var main
var checks:=0
var failures:=0
var context:=""
var offline_seen:=false

func _ready()->void:_run.call_deferred()
func frames(n:=6)->void:
	for i in n:await get_tree().process_frame
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",context," ",what)
func _find(id:String)->Control:
	return main.title_screen.find_child(id,true,false) as Control
func _button(id:String)->Button:
	return _find(id) as Button
func _visible(id:String)->bool:
	var n:=_find(id)
	return is_instance_valid(n) and n.is_visible_in_tree()
func _fit(n:Control,outer:Rect2,what:String,horizontal_only:=false)->void:
	if not is_instance_valid(n):
		check(false,what+" exists")
		return
	var r:=n.get_global_rect()
	var box:=outer.grow(EPS)
	var fit:=r.position.x>=box.position.x and r.end.x<=box.end.x
	if not horizontal_only:fit=fit and r.position.y>=box.position.y and r.end.y<=box.end.y
	check(n.is_visible_in_tree() and r.size.x>0 and r.size.y>0 and fit,what+" fits "+str(r)+" in "+str(outer))
func _key(k:int)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=true
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(4)

func _activate(id:String)->bool:
	var b:=_button(id)
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
		check(false,"keyboard action available "+id)
		return false
	b.grab_focus()
	await frames()
	check(get_viewport().gui_get_focus_owner()==b,"actual focus "+id)
	await _key(KEY_ENTER)
	return true

func _mouse(id:String)->bool:
	var b:=_button(id)
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:return false
	var p:=b.get_global_rect().get_center()
	var movement:=InputEventMouseMotion.new()
	movement.position=p
	movement.global_position=p
	Input.parse_input_event(movement)
	await frames(1)
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	Input.parse_input_event(e)
	await frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await frames(6)
	return true

func _offline_presence()->void:
	if _visible("OfflinePractice"):
		offline_seen=true
		var b:=_button("OfflinePractice")
		check(is_instance_valid(b) and not b.disabled and b.focus_mode!=Control.FOCUS_NONE,"explicit Offline Practice action is accessible")

func _page(label:String)->void:
	check(main.title_screen.visible and main.front.campaign_page==label,"actual campaign page "+label)
	check(GameManager.game_state=="title","navigation cannot start combat")

func _home()->void:
	_page("home")
	check(_visible("HomePage") and not _visible("RealmPage") and not _visible("PilgrimPage"),"home is distinct from focused realm/pilgrim pages")
	check(not main.front.start.is_visible_in_tree(),"Start belongs only to Pilgrim")
	var viewport:=get_viewport().get_visible_rect()
	var buttons:Array[Button]=[]
	for id in HOME_ACTIONS:
		var b:=_button(id)
		_fit(b,viewport,"home "+id)
		if is_instance_valid(b):
			check(not b.disabled and b.focus_mode!=Control.FOCUS_NONE,id+" keyboard accessible")
			buttons.append(b)
	for i in buttons.size():
		for j in range(i+1,buttons.size()):
			var r:=buttons[i].get_global_rect().intersection(buttons[j].get_global_rect())
			check(r.size.x<=EPS or r.size.y<=EPS,"home primary buttons do not overlap")
	_offline_presence()
	var first:=_button("BeginCampaign")
	if first!=null:
		first.grab_focus()
		await frames()
		var reached:Array[String]=["BeginCampaign"]
		# Allow an explicit secondary action in the Tab traversal without
		# demanding it be hidden or changing the relative primary order.
		for i in 12:
			await _key(KEY_TAB)
			var focused:=get_viewport().gui_get_focus_owner()
			if focused==null:continue
			var id:=String(focused.name)
			if id in HOME_ACTIONS and id not in reached:reached.append(id)
			if reached.size()==HOME_ACTIONS.size():break
		check(reached==HOME_ACTIONS,"native Tab reaches Begin, Chronicle, Options, Quit in order")
		# Do not activate Quit even when testing focus.
		first.grab_focus()
	main.start_game()
	check(GameManager.game_state=="title","native Start guard refuses Home page")

func _chronicle()->void:
	if not await _activate("OpenChronicle"):return
	_page("chronicle")
	check(not _visible("HomePage") and not _visible("RealmPage") and not _visible("PilgrimPage"),"Chronicle isolated from other pages")
	check(GameManager.chronicle.discoveries.is_empty(),"clean fixture has no observed phenomena")
	var discoveries:=_find("ChronicleDiscoveries") as Label
	check(discoveries==null or not discoveries.is_visible_in_tree() or not ("Moon Ferry" in discoveries.text or "Last Address" in discoveries.text),"unobserved phenomena not revealed")
	_fit(_button("BackFromChronicle"),get_viewport().get_visible_rect(),"Chronicle Back")
	await _activate("BackFromChronicle")
	_page("home")

func _options(large:bool)->void:
	if not await _activate("OpenOptions"):return
	check(main.front.options.visible,"native options panel opens")
	_offline_presence()
	var viewport:=get_viewport().get_visible_rect()
	var font:Button=main.front.options.find_child("Text",true,false)
	_fit(font,viewport,"type size control")
	if is_instance_valid(font) and Ui.large!=large:
		font.grab_focus()
		await frames()
		await _key(KEY_ENTER)
		check(Ui.large==large,"actual type size control applies preference")
	check(main.front.options.visible,"options remain visible after changing typography")
	await _key(KEY_ESCAPE)
	_page("home")

func _realm_pilgrim()->void:
	if not await _activate("BeginCampaign"):return
	_page("realm")
	check(_visible("RealmPage") and not _visible("PilgrimPage") and not _visible("HomePage"),"only realm page visible")
	check(not main.front.start.is_visible_in_tree(),"realm cannot start directly")
	var viewport:=get_viewport().get_visible_rect()
	var scroll:ScrollContainer=main.front.scroll
	_fit(main.front.choose_pilgrim,viewport,"realm primary")
	_fit(_button("BackToHome"),viewport,"realm Back")
	for realm in GameManager.Campaign.MAPS:
		var b:=_button("MapCard_"+realm.id)
		_fit(b,scroll.get_global_rect(),"realm choice "+realm.id,true)
		if is_instance_valid(b):check(b.disabled==(not GameManager.map_unlocked(realm.id)),"realm lock follows native authority "+realm.id)
	_offline_presence()
	var foundry:=_button("MapCard_foundry")
	if is_instance_valid(foundry):
		scroll.ensure_control_visible(foundry)
		await frames()
		check(await _mouse("MapCard_foundry"),"actual pointer click on Foundry")
		check(GameManager.selected_map=="foundry","pointer selection reaches native realm state")
	var hard:=_button("HardMode")
	check(is_instance_valid(hard) and hard.disabled,"fresh Foundry Hard visibly locked")
	if not await _activate("ChoosePilgrim"):return
	_page("pilgrim")
	check(_visible("PilgrimPage") and not _visible("RealmPage") and not _visible("HomePage"),"specific pilgrim page only")
	_fit(main.front.start,viewport,"pinned Start")
	_fit(main.front.back_to_realms,viewport,"pinned Back to realms")
	var roles:=GameManager.character_roster()
	check(roles.size()==11,"eleven actual pilgrim cards expected")
	var last:Button=null
	for role in roles:
		var b:=_button("CharCard_"+role.id)
		_fit(b,scroll.get_global_rect(),"pilgrim card "+role.id,true)
		if is_instance_valid(b):
			check(b.disabled==(not GameManager.character_unlocked(role.id)),"pilgrim lock follows authority "+role.id)
			if not b.disabled:last=b
	if last!=null:
		last.grab_focus()
		await frames()
		check(get_viewport().gui_get_focus_owner()==last,"last available role receives keyboard focus")
		check(scroll.get_global_rect().grow(EPS).encloses(last.get_global_rect()),"last available role automatically scrolled into view")
		_fit(main.front.start,viewport,"Start stays pinned after scrolling")
	await _key(KEY_ESCAPE)
	_page("realm")
	check(GameManager.selected_map=="foundry","back preserves selected realm")
	await _activate("BackToHome")
	_page("home")

func _run()->void:
	Ui.language="en"
	Ui.large=false
	get_tree().root.size=Vector2i(1280,720)
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames(10)
	check(GameManager.fidelity_mode,"fidelity scene mode")
	if not GameManager.fidelity_mode:
		await _finish()
		return
	main.shop.prayer.session.configure(Adapter.new())
	for requested in [Vector2i(1280,720),Vector2i(1680,720)]:
		for large in [false,true]:
			context=str(requested)+" type="+("150%" if large else "100%")
			get_tree().root.size=requested
			await frames(10)
			await _options(large)
			# Some headless stretch modes hold a 1280x720 logical canvas even
			# on wide physical windows. Check both actual physical request and
			# actual visible viewport geometry; don't fake an expanded canvas.
			check(get_tree().root.size==requested,"requested window geometry applied")
			check(get_viewport().get_visible_rect().size.x>=1280-EPS and get_viewport().get_visible_rect().size.y>=720-EPS,"native logical viewport at least 1280x720")
			await _home()
			await _chronicle()
			await _realm_pilgrim()
	check(offline_seen,"offline practice is an explicit user-facing action")
	await _finish()

func _finish()->void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	Ui.large=false
	print("RESULT menu shell checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
