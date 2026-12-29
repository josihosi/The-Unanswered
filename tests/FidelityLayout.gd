extends Node
## Native layout geometry and focus smoke test. Not pixel/render verification.
## Use --fidelity-test with an isolated user profile and 1280x720 viewport.
const Ui := preload("res://scripts/ui/Ui.gd")
const Adapter := preload("res://scripts/prayer/ModelAdapter.gd")
const EPS := 2.0
var main
var checks := 0
var failures := 0
var mode := ""

func _ready() -> void:
	_run.call_deferred()

func _check(ok:bool, what:String, evidence:Dictionary={}) -> void:
	checks+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+mode+" "+what+" "+JSON.stringify(evidence))

func _frames(n:=5) -> void:
	for i in n: await get_tree().process_frame

func _rect(c:Control) -> Rect2:
	return c.get_global_rect()

func _horizontal(r:Rect2, outer:Rect2) -> bool:
	return r.position.x>=outer.position.x-EPS and r.end.x<=outer.end.x+EPS

func _contains(r:Rect2, outer:Rect2) -> bool:
	return _horizontal(r,outer) and r.position.y>=outer.position.y-EPS and r.end.y<=outer.end.y+EPS

func _usable(c:Control, outer:Rect2, label:String, require_full:=true) -> void:
	if not is_instance_valid(c):
		_check(false,label+" exists")
		return
	var r:=_rect(c)
	var ok:=_contains(r,outer) if require_full else _horizontal(r,outer)
	_check(c.is_visible_in_tree() and r.size.x>0 and r.size.y>0 and ok,label,{"rect":str(r),"container":str(outer)})

func _key(k:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=true
	Input.parse_input_event(e)
	await _frames(2)
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	await _frames(2)

func _boot(large:bool) -> void:
	mode="150%" if large else "100%"
	Ui.large=large
	Ui.language="en"
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await _frames(8)
	Ui.large=large
	Ui.language="en"
	main.front.refresh()
	main.shop.prayer.session.configure(Adapter.new())
	await _frames(4)

func _title() -> void:
	var viewport:=get_viewport().get_visible_rect()
	var front=main.front
	var scroll:ScrollContainer=front.scroll
	_check(main.title_screen.visible and GameManager.fidelity_mode,"campaign title visible")
	_check(front.campaign_page=="home","actual home first")
	main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	await _frames(8)
	_usable(front.panel,viewport,"title panel")
	_check(front.campaign_page=="realm" and front.realm_page.visible and not front.pilgrim_page.visible,"focused realm page first")
	_check(not front.start.visible and not front.back_to_realms.visible,"Start and Back hidden on realm page")
	_usable(front.choose_pilgrim,viewport,"pinned Choose pilgrim")
	_usable(front.run_summary,viewport,"pinned realm summary")
	_usable(scroll,viewport,"selection scrolling region")
	_check(_rect(front.choose_pilgrim).position.y>=_rect(scroll).end.y-EPS and _rect(front.run_summary).position.y>=_rect(scroll).end.y-EPS,"realm footer outside vertical scroll")
	_check(scroll.follow_focus and scroll.horizontal_scroll_mode==ScrollContainer.SCROLL_MODE_DISABLED,"focus follows vertical scroll; no horizontal scrolling")
	var map_cards:Array=front.map_cards.get_children()
	_check(map_cards.size()==3,"three map cards")
	for realm in GameManager.Campaign.MAPS:
		var b:Button=main.title_screen.find_child("MapCard_"+realm.id,true,false)
		_usable(b,_rect(scroll),"map card fits width "+realm.id,false)
		if is_instance_valid(b): _check(b.disabled==(realm.id=="observatory"),"correct lock "+realm.id)
	front.choose_pilgrim.pressed.emit()
	await _frames(8)
	_check(front.campaign_page=="pilgrim" and front.pilgrim_page.visible and not front.realm_page.visible,"focused pilgrim page after primary navigation")
	_check(not front.choose_pilgrim.visible,"realm primary hidden on pilgrim page")
	_usable(front.start,viewport,"pinned Start")
	_usable(front.back_to_realms,viewport,"pinned Back to realms")
	_usable(front.run_summary,viewport,"pinned pilgrim summary")
	_check(_rect(front.start).position.y>=_rect(scroll).end.y-EPS and _rect(front.run_summary).position.y>=_rect(scroll).end.y-EPS,"pilgrim footer outside vertical scroll")
	var roles:Array=front.cards.get_children()
	_check(roles.size()==11,"eight available roles and three earnable roles")
	for role in GameManager.character_roster():
		var b:Button=main.title_screen.find_child("CharCard_"+role.id,true,false)
		_usable(b,_rect(scroll),"role fits width "+role.id,false)
		if is_instance_valid(b):
			_check(b.disabled==(not GameManager.character_unlocked(role.id)),"correct role unlock "+role.id)
			if not b.disabled: _check(b.focus_mode!=Control.FOCUS_NONE,"role keyboard-focusable "+role.id)
			# Native card content must fit its button. Vertical clipping from the
			# enclosing scroll is intentional, but inside-card text must fit.
			for child in b.get_children():
				if child is Control and child.is_visible_in_tree():
					_check(_contains(_rect(child),_rect(b)),"role inner content "+role.id,{"rect":str(_rect(child)),"card":str(_rect(b))})
	if roles.size()>=8:
		var first:Button=roles[0]
		var last:Button=roles[7]
		first.grab_focus()
		await _frames(6)
		_check(get_viewport().gui_get_focus_owner()==first,"first role receives focus")
		await _key(KEY_TAB)
		_check(get_viewport().gui_get_focus_owner()==roles[1],"native Tab advances role focus")
		last.grab_focus()
		await _frames(8)
		_check(get_viewport().gui_get_focus_owner()==last,"last role receives focus")
		_check(_contains(_rect(last),_rect(scroll)),"last role automatically scrolled into view",{"scroll_y":scroll.scroll_vertical,"role_rect":str(_rect(last)),"scroll_rect":str(_rect(scroll))})
		_usable(front.start,viewport,"Start still visible after scrolling")
		_usable(front.run_summary,viewport,"summary still visible after scrolling")
		last.pressed.emit()
		_check(GameManager.selected_character==String(last.name).trim_prefix("CharCard_"),"focused role selection updates game")
		_check(not front.run_summary.text.is_empty(),"selection summary live")
	front.back_to_realms.pressed.emit()
	await _frames(6)
	_check(front.campaign_page=="realm" and not front.start.visible,"Back returns to focused realm page")
	_usable(front.choose_pilgrim,viewport,"realm primary visible after Back")

func _altar() -> void:
	var viewport:=get_viewport().get_visible_rect()
	var map_button:Button=main.title_screen.find_child("MapCard_cloister",true,false)
	if is_instance_valid(map_button): map_button.pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await _frames(4)
	var role:Button=main.title_screen.find_child("CharCard_warden",true,false)
	if is_instance_valid(role): role.pressed.emit()
	main.front.start.pressed.emit()
	await _frames(3)
	_check(GameManager.game_state=="interlude","first peaceful altar world")
	# Walk with genuine inputs to the initial altar, then dispatch native E.
	Input.action_press("move_up")
	for i in 51: await get_tree().physics_frame
	Input.action_release("move_up")
	await _key(KEY_E)
	await _frames(8)
	_check(GameManager.game_state=="shop" and main.shop.visible,"spatial altar opens")
	if GameManager.game_state!="shop": return
	var prayer:Control=main.shop.prayer
	var starter:Button=prayer.find_child("AuthoredSunshard",true,false)
	_usable(main.shop.get_node("Panel"),viewport,"altar panel")
	_usable(prayer,viewport,"prayer panel")
	_usable(main.shop.continue_btn,viewport,"pinned continue")
	_check(main.shop.continue_btn.disabled,"continue requires first attack")
	_usable(starter,_rect(prayer),"starter fits horizontal prayer panel",false)
	for name in ["AuthoredMoonring","AuthoredThornWisp"]:
		var alternative:Button=prayer.find_child(name,true,false)
		_usable(alternative,_rect(prayer),"distinct authored starter fits prayer panel "+name,false)
		if is_instance_valid(alternative):
			alternative.grab_focus()
			await _frames(6)
			_check(get_viewport().gui_get_focus_owner()==alternative and _contains(_rect(alternative),_rect(prayer)),"distinct authored starter scrolls into actual keyboard focus "+name)
			if name=="AuthoredThornWisp":_check(Ui.action("cast_spell") in alternative.text,"manual starter uses actual mapped key")
	if is_instance_valid(starter):
		starter.grab_focus()
		await _frames(6)
		_check(get_viewport().gui_get_focus_owner()==starter,"starter keyboard focus")
		_check(_contains(_rect(starter),_rect(prayer)),"starter visible within prayer scroll",{"rect":str(_rect(starter)),"prayer":str(_rect(prayer))})
		starter.pressed.emit()
		await _frames(8)
		_check(GameManager.book.has_attack() and not main.shop.continue_btn.disabled,"native starter enables continue")
		_usable(main.shop.continue_btn,viewport,"continue still visible after binding")

func _blessing() -> void:
	var viewport:=get_viewport().get_visible_rect()
	var prayer=main.shop.prayer
	if main.shop.continue_btn.disabled or not GameManager.book.has_attack():
		_check(false,"blessing fixture requires bound starter")
		return
	# Install a second differently compiled prayer through the real authority;
	# this is an explicit offline layout fixture, never a provider response.
	_check(prayer.session.another_prayer(),"second prayer visit opens")
	var source:Dictionary=preload("res://scripts/spells/StarterPrayer.gd").compile().spell.data.source.duplicate(true)
	source.cast.cooldown=108
	source.payloads[0].effects[0].amount=16
	source.drawings[0].palette="jade"
	var second:=preload("res://scripts/spells/SpellCompiler.gd").compile(source)
	if not second.has("spell"):
		_check(false,"second fixture prayer compiles")
		return
	var book=GameManager.book
	var offer:Dictionary=book.issue(second.spell,1,preload("res://scripts/spells/SpellBalancer.gd").new().evaluate(second.spell))
	_check(not offer.is_empty() and book.bind_slot(offer.id,1,false,GameManager.player_stats),"second distinct prayer binds via real proof")
	prayer.session._upgrades()
	await _frames(4)
	_check(book.all_spells().size()==2 and book.selected_slot==1,"two distinct equipped prayer slots before first earned pick")
	main.shop.continue_btn.pressed.emit()
	await _frames(3)
	_check(GameManager.game_state=="fight","first trial started for blessing layout")
	if GameManager.game_state!="fight": return
	# Controlled integration fixture: earn exactly one XP threshold through
	# production authority, then invoke normal wave-finish handler and position
	# by the next altar. This tests UI, not a naturally completed fight.
	GameManager.add_xp(GameManager.player_stats.xp_next)
	_check(GameManager.book.pending()==1,"native XP grants one pending credit")
	main._on_wave_ended()
	await _frames(4)
	_check(GameManager.game_state=="interlude","native wave-end handler reaches world interlude")
	if GameManager.game_state!="interlude": return
	main.player.global_position=main.director.CENTER+main.director.altar
	await _key(KEY_E)
	await _frames(4)
	_check(GameManager.game_state=="shop","next spatial altar reached for blessing")
	if GameManager.game_state!="shop": return
	_check(main.shop.continue_btn.disabled,"continue disabled while earned pick pending")
	var deadline:=Time.get_ticks_msec()+30000
	while prayer.session.phase!="choosing" and Time.get_ticks_msec()<deadline:
		await get_tree().process_frame
		OS.delay_msec(2)
	_check(prayer.session.phase=="choosing","native proof worker exposes choices")
	_check(GameManager.book.choices.size()==3,"authority issues three real choices")
	if prayer.session.phase!="choosing" or GameManager.book.choices.size()!=3: return
	_check(main.shop.hint.text.is_empty(),"choice heading and skip control make duplicate prayer footer hint unnecessary")
	await _frames(4)
	var footer:Control=main.shop.continue_btn.get_parent()
	var previous_end:=_rect(footer).position.x
	for c in footer.get_children():
		if c is Control and c.visible:
			_check(_rect(c).position.x>=previous_end-EPS and _horizontal(_rect(c),_rect(footer)),"visible footer item is inside its row without overlap: "+str(c.name),{"rect":str(_rect(c)),"row":str(_rect(footer))})
			previous_end=_rect(c).end.x
	var conversation:ScrollContainer=prayer.find_child("Conversation",true,false)
	if not is_instance_valid(conversation):
		_check(false,"choice conversation scroll exists")
		return
	var target:Button=prayer.find_child("Slot1",true,false)
	var current:Button=prayer.find_child("Slot2",true,false)
	_usable(target,_rect(conversation),"explicit alternate upgrade target",false)
	_check(is_instance_valid(current) and current.disabled and book.selected_slot==1,"current target highlighted and alternative is selectable")
	if not is_instance_valid(target): return
	var stale:String=book.choices[0].id
	target.grab_focus()
	await _frames(6)
	_check(get_viewport().gui_get_focus_owner()==target,"upgrade target keyboard focus")
	_check(_contains(_rect(target),_rect(conversation)),"alternate target scrolls into view")
	target.pressed.emit()
	await _frames(3)
	_check(book.selected_slot==0 and book.pending()==1,"actual target button switches only unspent blessing")
	deadline=Time.get_ticks_msec()+30000
	while prayer.session.phase!="choosing" and Time.get_ticks_msec()<deadline:
		await get_tree().process_frame
		OS.delay_msec(2)
	_check(prayer.session.phase=="choosing" and book.choices.size()==3 and not prayer.session.choose(stale,GameManager.player_stats),"new target gets three real cards and stale card cannot spend")
	if prayer.session.phase!="choosing" or book.choices.size()!=3: return
	var before_spells:Array=book.all_spells().map(func(s):return s.data.id)
	var buttons:Array[Button]=[]
	for i in 3:
		var b:Button=prayer.find_child("Choose"+str(i),true,false)
		_usable(b,_rect(conversation),"choice button fits conversation width "+str(i),false)
		if not is_instance_valid(b): continue
		buttons.append(b)
		_check(not b.disabled and b.focus_mode!=Control.FOCUS_NONE,"choice focusable "+str(i))
		var row:Control=b.get_parent()
		_check(_horizontal(_rect(row),_rect(conversation)),"choice row not horizontally clipped "+str(i),{"row":str(_rect(row)),"conversation":str(_rect(conversation))})
		for child in row.get_children():
			if child is VBoxContainer:
				for label in child.get_children():
					if label is Label:
						_check(not label.text.is_empty() and _horizontal(_rect(label),_rect(row)) and _horizontal(_rect(label),_rect(conversation)),"choice description/delta width "+str(i),{"rect":str(_rect(label)),"text":label.text})
		b.grab_focus()
		await _frames(8)
		_check(get_viewport().gui_get_focus_owner()==b,"choice receives keyboard focus "+str(i))
		_check(_contains(_rect(b),_rect(conversation)) and _contains(_rect(b),_rect(prayer)),"focused choice visible after native scroll "+str(i),{"rect":str(_rect(b)),"conversation":str(_rect(conversation))})
		_usable(main.shop.continue_btn,viewport,"continue pinned during choice "+str(i))
		_check(main.shop.continue_btn.disabled,"continue remains disabled before choosing "+str(i))
	if buttons.size()!=3:
		_check(false,"all three choice buttons exist")
		return
	var before:int=GameManager.book.pending()
	var upgrades:int=GameManager.book.upgrades.size()
	var chosen_index:=-1
	for i in 3:
		if book.choices[i].change.id>=0:
			chosen_index=i
			break
	_check(chosen_index>=0,"targeted hand includes a genuine spell improvement")
	if chosen_index<0:return
	buttons[chosen_index].pressed.emit()
	await _frames(8)
	_check(GameManager.book.pending()==before-1 and GameManager.book.upgrades.size()==upgrades+1,"one native choice spends exactly one credit")
	var after_spells:Array=book.all_spells().map(func(s):return s.data.id)
	_check(after_spells[0]!=before_spells[0] and after_spells[1]==before_spells[1],"native chosen card modifies only explicit target spell")
	_check(prayer.session.phase=="settled" and not main.shop.continue_btn.disabled,"continue enabled after single choice")
	_usable(main.shop.continue_btn,viewport,"continue remains visible after choosing")

func _dispose() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await _frames(5)

func _run() -> void:
	get_tree().root.size=Vector2i(1280,720)
	# Intentionally use the native campaign setting, not a fake unlock.
	# Isolated test user directory must be clean to represent the initial title.
	await _boot(false)
	_check(not GameManager.map_unlocked("observatory"),"clean profile required")
	_check(get_viewport().get_visible_rect().size==Vector2(1280,720),"1280x720 logical viewport",{"viewport":str(get_viewport().get_visible_rect())})
	await _title()
	await _altar()
	await _blessing()
	await _dispose()
	await _boot(false)
	mode="150% toggle"
	main.front.show_options()
	await _frames(6)
	var toggle:Button=main.front.options.find_child("Text",true,false)
	_usable(toggle,get_viewport().get_visible_rect(),"font toggle")
	if is_instance_valid(toggle): toggle.pressed.emit()
	await _frames(6)
	_check(Ui.large,"large typography enabled via native options")
	var back:Button=main.front.options.find_child("Return",true,false)
	_usable(back,get_viewport().get_visible_rect(),"options return at large font")
	if is_instance_valid(back): back.pressed.emit()
	await _frames(8)
	mode="150%"
	await _title()
	await _altar()
	await _blessing()
	await _dispose()
	Ui.large=false
	print("RESULT fidelity layout checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
