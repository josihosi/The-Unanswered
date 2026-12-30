extends ScrollContainer
## A visit owns the transcript and editor. Only an intentional Send can leave
## the game. The independent shop footer stays reachable throughout the visit.
signal committed
signal prompt_changed
signal try_spell(id: String)
const Ui := preload("res://scripts/ui/Ui.gd")
const Session := preload("res://scripts/prayer/PrayerSession.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Icons:=preload("res://scripts/ui/PrayerIconStrip.gd")
const Ritual:=preload("res://scripts/ui/PrayerRitualArt.gd")
const Cinematic:=preload("res://scripts/ui/PrayerCinematic.gd")
const AMBER := Color("ffd18e")
const INK := Color("f8ecfa")
const FAINT := Color("c1aeca")
const RIM := Color("594165")
const TILE := Color("291c35")
var session := Session.new()
var confirm_id := ""
var expanded := false
var editor: TextEdit
var audience: VBoxContainer
var action_row: HBoxContainer
var modes := {}
var connect_btn: Button
var send_btn: Button
var pass_btn: Button
var status: Label
var count: Label
var portrait: Array = []
var next_preview := 0
var preview_id := 0
var _phase := ""
var _choice_widgets := []
var _stripped := false
var _focus_fallback: Control
var _menu: Button
var _messages := []
var _scroll: ScrollContainer
var _composer: HBoxContainer
var _disclosure: VBoxContainer
var _wallet_amount:Label
var _price_amount:Label
var _price_row:Control
var _cinematic:Control
var _revealed_offers:Dictionary={}
func _normal_campaign()->bool:return _campaign() and not GameManager.is_offline_practice()
func _deity_name()->String:return Ui.lang("Vesper","Веспер") if _campaign() else Ui.lang("Luna","Луна")
func _system_message(code:String)->String:
	var msg:=Lines.system_error(code)
	return msg.replace("Luna","Vesper").replace("Луна","Веспер").replace("Луны","Веспера") if _campaign() else msg

# Campaign surfaces share the game's semantic palette. The independent
# legacy prayer benchmark keeps its own colors and exact UI wording.
func _campaign() -> bool:
	return GameManager.fidelity_mode
func _accent() -> Color:
	return Ui.GOLD if _campaign() else AMBER
func _ink() -> Color:
	return Ui.PALE if _campaign() else INK
func _muted() -> Color:
	return Ui.MUTED if _campaign() else FAINT
func _rim() -> Color:
	return Ui.EDGE if _campaign() else RIM
func _tile() -> Color:
	return Ui.TILE if _campaign() else TILE

func _ready() -> void:
	session.name = "Session"
	add_child(session)
	session.changed.connect(_refresh)
	session.trials_completed.connect(_progress)
	set_process(false)

func attach_actions(footer: HBoxContainer) -> void:
	pass_btn = Ui.button(footer,"Pass","",_pass,"quiet",15)
	pass_btn.size_flags_vertical = SIZE_SHRINK_CENTER
	footer.move_child(pass_btn,footer.get_child_count()-2)

func open() -> void:
	_park_cinematic(true)
	_revealed_offers.clear()
	_phase = ""
	confirm_id = ""
	expanded = false
	preview_id = 0
	_choice_widgets.clear()
	portrait.clear()
	_messages.clear()
	for child in get_children():
		if child is Control:
			remove_child(child)
			child.queue_free()
	var page := Ui.column(self,8 if _campaign() else 12)
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.size_flags_vertical = SIZE_EXPAND_FILL
	var top := Ui.row(page,10)
	var title := Ui.label(top,_deity_name(),24 if _campaign() else 30,_accent())
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	status = Ui.label(top,"",13 if _campaign() else 15,_muted())
	if _campaign():
		var wallet:=Icons.crystal_row(top,str(int(GameManager.player_stats.materials)),18)
		wallet.name="PrayerWallet"
		_wallet_amount=wallet.get_node("Amount")
	connect_btn = Ui.button(top,"Connect","",_enable,"quiet",15)
	_menu = Ui.button(top,"Options",Ui.lang("Options","Выбор"),_toggle_menu,"quiet",15)
	_separator(page)
	action_row = Ui.row(page,8)
	action_row.hide()
	modes = {}
	for id in ["new","reshape","counter"]:
		modes[id] = Ui.button(action_row,"Mode_"+id,Ui.sentence(id),_mode.bind(id),"quiet",15)
		modes[id].size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.name = "Conversation"
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.focus_mode = FOCUS_CLICK
	_scroll.tooltip_text = Ui.lang("Read with Page Up and Page Down","Прокрутка клавишами Page Up и Page Down")
	if "accessibility_name" in _scroll: _scroll.accessibility_name = _scroll.tooltip_text
	page.add_child(_scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = SIZE_EXPAND_FILL
	inset.size_flags_vertical = SIZE_EXPAND_FILL
	for edge in ["left","top","right","bottom"]: inset.add_theme_constant_override("margin_"+edge,6)
	_scroll.add_child(inset)
	audience = Ui.column(inset,8 if _campaign() else 14)
	_disclosure = Ui.column(page,4)
	_disclosure.name = "Disclosure"
	Ui.label(_disclosure,Ui.sentence("privacy"),16,_ink(),true)
	Ui.label(_disclosure,Ui.lang("Provider charges separately. Up to 20 calls per message. Storage request disabled; provider retention rules apply.","Вызовы оплачиваются отдельно. До 20 запросов на сообщение. Хранение отключено в запросе; действуют правила провайдера.") if _campaign() else Ui.sentence("fees"),14,_muted(),true)
	_build_editor(page)
	Ui.decor(pass_btn,"quiet",15)
	session.enter(GameManager.book,GameManager.wave+1,Ui.language)

func _separator(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Ui.EDGE if _campaign() else Color("533c5d")
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func _build_editor(page: Control) -> void:
	count = Ui.label(page,"",14,_muted(),true)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_composer = Ui.row(page,12)
	editor = TextEdit.new()
	editor.name = "Prayer"
	editor.custom_minimum_size = Vector2(0,Ui.font(64 if _campaign() else 78))
	editor.size_flags_horizontal = SIZE_EXPAND_FILL
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.scroll_fit_content_height = false
	editor.virtual_keyboard_enabled = false
	editor.add_theme_stylebox_override("normal",Ui.box(_tile(),_rim(),14,12))
	editor.add_theme_stylebox_override("read_only",Ui.box(Ui.BG if _campaign() else Color("21182b"),_rim(),14,12))
	editor.add_theme_stylebox_override("focus",Ui.box(Color.TRANSPARENT,Ui.LAVENDER if _campaign() else Color("d4a8ec"),0,12,2))
	editor.add_theme_color_override("font_color",_ink())
	editor.add_theme_color_override("font_placeholder_color",_muted())
	editor.add_theme_color_override("caret_color",_accent())
	editor.add_theme_font_size_override("font_size",Ui.font(18))
	editor.text_changed.connect(_type)
	editor.tooltip_text = Ui.sentence("submit")+"   Ctrl+Enter"
	if "accessibility_name" in editor: editor.accessibility_name = Ui.word("pray")
	_composer.add_child(editor)
	if _campaign():
		_price_row=Icons.crystal_row(_composer,"0",16)
		_price_row.name="PrayerPriceBadge"
		_price_row.tooltip_text=Ui.lang("Binding price in offerings. Provider usage is separate.","Цена молитвы. Вызовы провайдера оплачиваются отдельно.")
		_price_amount=_price_row.get_node("Amount")
	send_btn = Ui.button(_composer,"Submit",Ui.lang("Pray","Молиться") if _campaign() else Ui.sentence("submit"),send,"gold",18)
	send_btn.custom_minimum_size = Vector2(Ui.font(106),Ui.font(52))
	send_btn.size_flags_vertical = SIZE_SHRINK_CENTER
	send_btn.tooltip_text = "Ctrl+Enter"
	send_btn.add_theme_stylebox_override("disabled",Ui.box(Ui.RAISED if _campaign() else Color("392945"),_rim(),12,10))
	send_btn.add_theme_color_override("font_disabled_color",_muted())

func _clear_editor() -> void:
	if is_instance_valid(editor):
		editor.clear()
		editor.clear_undo_history()

func close() -> void:
	if _normal_campaign():AudioBus.ritual_end(false)
	_park_cinematic(true)
	_revealed_offers.clear()
	_clear_editor()
	_messages.clear()
	if is_instance_valid(audience): Ui.clear(audience)
	session.close()
	confirm_id = ""
	portrait.clear()
	_choice_widgets.clear()
	set_process(false)

func _type() -> void:
	if _stripped: return
	var raw := editor.text
	var safe := Session.filter_controls(raw)
	if raw!=safe:
		_stripped = true
		editor.text = safe
		editor.set_caret_column(safe.length())
		_stripped = false
	var n := Session.clean(safe).length()
	var invalid := n==0 or n>session.limit() or safe.length()>4096
	count.visible = _composer.visible and n>session.limit()-40
	count.text = "%d / %d"%[n,session.limit()]
	count.add_theme_color_override("font_color",Ui.WARN if n>session.limit() else _muted())
	send_btn.disabled = invalid or not session.provider.enabled or waiting() or not editor.editable or confirm_id!="" or not session.can_afford_request()
	if n>session.limit(): count.text += "    "+Ui.sentence("shorten")
	var suggest := audience.find_child("Suggest",true,false) as Button
	if suggest!=null: suggest.disabled = n>0 or not editor.editable

func _enable() -> void:
	if not connect_btn.disabled:
		session.enable(not session.provider.enabled)
		focus_place("editor")

func _toggle_menu() -> void:
	action_row.visible = not action_row.visible
	if action_row.visible: Ui.focus(modes.new)

func _mode(id: String) -> void:
	if session.pick_mode(id):
		if id=="new":
			_messages.clear()
			_redraw_audience()
		action_row.hide()
		_clear_editor()
		_type()
		focus_place("editor")

func _suggest() -> void:
	if session.mode!="reply" or not editor.editable or Session.clean(editor.text)!="": return
	editor.text = Lines.suggestion(session.axis)
	editor.set_caret_column(editor.text.length())
	_type()
	focus_place("editor")

func send() -> void:
	if not is_visible_in_tree() or send_btn.disabled or not send_btn.is_visible_in_tree(): return
	var message := Session.clean(editor.text)
	if session.submit(editor.text):
		_remember(true,message)
		_clear_editor()
		_redraw_audience()
		_type()

func waiting() -> bool:
	return session.phase in Session.WAIT

func can_cancel() -> bool:
	return waiting() or confirm_id!=""

func cancel() -> void:
	if waiting():
		session.cancel()
	elif confirm_id!="":
		confirm_id = ""
		if _normal_campaign():AudioBus.play_campaign("menu_cancel")
		_refresh()
		prompt_changed.emit()
		focus_place("offer")

func _pass() -> void:
	confirm_id = ""
	if session.keep():
		_clear_editor()
		committed.emit()

func _remember(player: bool, content: String) -> void:
	_messages.append([player,content])
	if _messages.size()>10: _messages.pop_front()

func _refresh() -> void:
	if session.phase=="closed" or not is_instance_valid(editor): return
	var settled: bool = session.book.settled
	var details: Dictionary = session.provider.capabilities()
	var mock: bool = details.get("test_double",false)
	var can_edit := not waiting() and not settled and confirm_id==""
	if _phase!=session.phase:
		expanded = false
		action_row.hide()
		match session.phase:
			"offered":
				preview_id = 0
				if _phase=="checking" and not _campaign():
					_remember(false,Lines.speak(session.current_offer().spell.data,session.book.run_seed,session.book.visit))
			"clarify":
				if session.notice=="": _remember(false,Lines.question(session.axis))
			"declined":
				if session.notice=="scope": _messages.clear()
				_remember(false,Lines.refuse(session.notice))
			"failed":
				if session.notice=="REFUSED": _messages.clear()
		_phase = session.phase
	if _normal_campaign():
		var facts:Dictionary=session.cinematic_facts()
		var token:String=session.current_offer().get("id","") if session.showing_offer() else ""
		AudioBus.ritual_state(session.book.run,session.book.visit,session.turn,session.phase,facts.stage,token,session.notice=="CANCELLED")
	status.text = Ui.word("scripted") if mock else ("" if details.configured else Ui.lang("Offline","Без сети"))
	if details.enabled and not settled:
		var meter := Ui.lang("%d calls left","Осталось %d выз.")%session.calls_left()
		status.text = (status.text if mock else Ui.lang("Paid API","Платный API"))+" · "+meter
	status.visible = status.text!="" and (not _campaign() or not settled)
	connect_btn.text = (Ui.lang("Disconnect","Отключить") if details.enabled else Ui.lang("Connect","Подключить")) if _campaign() else Ui.sentence("disconnect" if details.enabled else "connect")
	if _campaign():connect_btn.tooltip_text=Ui.lang("Connect the configured OpenAI provider. Provider usage is separate.","Подключить настроенный OpenAI. Вызовы оплачиваются отдельно.")
	if mock: connect_btn.text = Ui.lang("Disconnect","Отключить") if details.enabled else Ui.lang("Begin chat","Начать диалог")
	connect_btn.visible = details.configured and not settled and session.provider_access_allowed()
	connect_btn.disabled = not connect_btn.visible or waiting()
	Ui.decor(connect_btn,"quiet" if details.enabled else "gold",15)
	_disclosure.visible = details.configured and not details.enabled and not mock and not settled and session.provider_access_allowed()
	_menu.visible = can_edit and (details.enabled or session.book.equipped!=null or session.selected>=0 or session.mode in ["continue","reply"])
	if not _menu.visible: action_row.hide()
	modes.reshape.visible = session.book.equipped!=null
	modes.counter.visible = session.selected>=0
	for id in modes:
		modes[id].disabled = not can_edit or (id=="reshape" and session.book.equipped==null)
		Ui.decor(modes[id],"selected" if id==session.mode else "quiet",15)
	var exhausted: bool = can_edit and details.enabled and session.calls_left()==0
	editor.editable = can_edit and not session.awaiting_delivery() and not exhausted and session.can_afford_request()
	editor.placeholder_text = Ui.lang("Write a prayer…","Напиши молитву…") if session.mode=="new" else Ui.sentence(session.mode+"_context")
	if waiting(): editor.placeholder_text = Ui.lang("Listening…","Слушаю…")
	if _campaign() and session.showing_offer() and not waiting():
		editor.placeholder_text=Ui.lang("Revise this prayer…","Уточни эту молитву…")
	_composer.visible = not settled and confirm_id=="" and not session.awaiting_delivery() and not exhausted
	if _campaign():
		# Put editing actions on the editing screen, not behind a second
		# header menu. Provider disclosures still precede enabling it.
		_menu.hide()
		action_row.visible=can_edit and details.enabled
		modes.new.text=Ui.lang("New prayer","Новая молитва")
		modes.reshape.text=Ui.lang("Reshape slot %d","Изменить ячейку %d")%(session.book.selected_slot+1)
		modes.counter.text=Ui.lang("Revise offer","Уточнить")
		_composer.visible=_composer.visible and details.enabled
	if _normal_campaign():
		action_row.visible=can_edit and details.enabled and (not session.book.all_spells().is_empty() or session.showing_offer()) and session.can_afford_request()
		modes.new.visible=session.mode!="new" or session.showing_offer()
		modes.reshape.text=Ui.lang("Reshape","Изменить")
		modes.counter.text=Ui.lang("Refine","Уточнить")
		_composer.visible=_composer.visible and session.can_afford_request() and not waiting()
		if is_instance_valid(_price_row):_price_row.visible=_composer.visible
	if _campaign() and is_instance_valid(_price_amount):_price_amount.text=str(session.book.binding_price())
	editor.visible = _composer.visible
	send_btn.visible = _composer.visible
	pass_btn.disabled = not can_edit
	if _campaign():
		pass_btn.text="Choose blessings" if session.book.pending()>0 else "Keep prayers"
	elif session.book.pending()>0:
		pass_btn.text = Ui.sentence("pass" if session.book.equipped==null else "keep")+" ×"+str(session.book.pending())
	else:
		pass_btn.text = Ui.lang("Pass","Пропустить") if session.book.equipped==null else Ui.lang("Keep spell","Оставить своё")
	if session.phase=="failed" and session.mode!="continue" and session.notice not in ["ALLOWANCE","STALE"] and editor.text=="":
		editor.text = session.retry_text()
		editor.set_caret_column(editor.text.length())
	_redraw_audience()
	_type()

func _return_to_realms()->void:
	var main=get_tree().current_scene
	if is_instance_valid(main) and main.has_method("request_exit"):main.request_exit("realms")

func _bubble(player: bool, content: String) -> void:
	var line := MarginContainer.new()
	line.add_theme_constant_override("margin_left" if player else "margin_right",32 if Ui.large else 72)
	audience.add_child(line)
	var block := Ui.column(line,4)
	var who := Ui.label(block,Ui.lang("You","Ты") if player else _deity_name(),15,Ui.LAVENDER if player else _accent())
	var message := Ui.label(block,content,19,_ink(),true)
	if player:
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		message.add_theme_color_override("font_color",Ui.LAVENDER if _campaign() else Color("e1cfee"))

# Park the stage under the visit owner before rebuilding the transcript.
# Reparenting preserves the animation clock across genuine repeated callbacks.
func _park_cinematic(clear_stage:bool=false)->void:
	if not is_instance_valid(_cinematic):return
	if _cinematic.get_parent()!=session:_cinematic.reparent(session,false)
	_cinematic.set_animation_active(false)
	if clear_stage:_cinematic.set_phase("")

func _show_cinematic(host:Control,phase:String,token:String="")->void:
	if not is_instance_valid(_cinematic):
		_cinematic=Cinematic.new()
		_cinematic.name="PrayerCinematic"
		session.add_child(_cinematic)
	_cinematic.reparent(host,false)
	_cinematic.set_reduced_motion(GameManager.reduced_motion)
	var facts:Dictionary=session.cinematic_facts()
	var art:Dictionary=session.cinematic_art()
	var texture:Texture2D=null if art.is_empty() else Art.atlas(art).idle[0].texture
	var already_seen:=phase=="offered" and _revealed_offers.has(token)
	var continuing:bool=_cinematic.ritual_phase=="offered" and _cinematic.reveal_token==token
	var visual_phase:="tested" if phase=="composing" and facts.stage=="tested" else phase
	_cinematic.set_phase(visual_phase,texture,token)
	_cinematic.set_ingredients(facts)
	if phase=="offered":
		# Old comparisons show their real art but do not replay a ceremony.
		if already_seen and not continuing:_cinematic.finish_reveal()
		if not token.is_empty():_revealed_offers[token]=true
		_cinematic.custom_minimum_size=Vector2(224,126) if Ui.large else Vector2(288,162)
		_cinematic.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		_cinematic.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	else:
		_cinematic.custom_minimum_size=Vector2(240,304 if Ui.large else 368)
		_cinematic.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_cinematic.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_cinematic.set_animation_active(true)

func _redraw_audience() -> void:
	_park_cinematic(not _normal_campaign() or (not waiting() and not session.showing_offer()) or session.book.settled)
	portrait.clear()
	_choice_widgets.clear()
	_focus_fallback = null
	Ui.clear(audience)
	audience.alignment = BoxContainer.ALIGNMENT_BEGIN
	if _campaign():
		_campaign_audience()
		set_process(not portrait.is_empty() and not GameManager.reduced_motion)
		if not expanded: _scroll_latest.call_deferred(weakref(audience))
		return
	if session.book.settled:
		_upgrade_view()
	else:
		if _messages.is_empty() and not session.showing_offer():
			audience.alignment = BoxContainer.ALIGNMENT_CENTER
			if session.provider.capabilities().configured:
				Ui.label(audience,Lines.greeting(),24,_ink(),true)
			else:
				var welcome := Ui.lang("Level up in battle to earn upgrades.","Повышай уровень в бою, чтобы получать улучшения.")
				if session.book.pending()>0: welcome = Ui.lang("You can spend your level picks offline.","Улучшения за уровни доступны и без сети.")
				Ui.label(audience,welcome,22,_ink(),true)
				Ui.label(audience,Ui.lang("Connect OpenAI outside the game to send a prayer.","Чтобы отправить молитву, настрой OpenAI вне игры."),17,_muted(),true)
		for entry in _messages: _bubble(entry[0],entry[1])
		if session.notice!="" and session.phase!="declined":
			Ui.label(audience,_system_message(session.notice),16,Ui.WARN,true)
		if waiting():
			Ui.label(audience,Ui.lang("Luna is listening…","Луна слушает…"),19,_accent(),true)
		else:
			if session.mode=="reply" and Lines.suggestion(session.axis)!="":
				var suggest := Ui.button(audience,"Suggest",Ui.lang("Suggest a reply","Подсказать ответ"),_suggest,"quiet",16)
				suggest.size_flags_horizontal = SIZE_SHRINK_BEGIN
			if session.awaiting_delivery():
				var recovery := Ui.row(audience,10)
				var retry := Ui.button(recovery,"RetryDraft",Ui.lang("Retry tested draft","Запросить снова"),session.retry_delivery,"gold",17)
				retry.disabled = not session.provider.enabled or session.calls_left()==0
				var restart := Ui.button(recovery,"StartOver",Ui.lang("New wish","Новая просьба"),_mode.bind("new"),"quiet",16)
				_focus_fallback = restart if retry.disabled else retry
			elif session.showing_offer(): _offer()
			elif session.calls_left()==0 and session.provider.enabled:
				if session.provider.remaining(1)>0:
					_focus_fallback = Ui.button(audience,"FreshWish",Ui.lang("New wish","Новая просьба"),_mode.bind("new"),"quiet",16)
				else:
					Ui.label(audience,Ui.lang("No calls left in this session.","В этой сессии не осталось вызовов."),16,Ui.WARN,true)
			elif session.selected<0 and session.book.equipped!=null and session.mode!="reply":
				Ui.label(audience,Ui.sentence("bound"),16,_accent(),true)
				_card(session.book.equipped.data,false)
			if session.selected>=0 and not session.showing_offer():
				var previous := Ui.button(audience,"PreviousWish",Ui.lang("Review previous wish","Предыдущая просьба"),_select.bind(session.selected),"quiet",16)
				previous.size_flags_horizontal = SIZE_SHRINK_BEGIN
				if _focus_fallback==null: _focus_fallback = previous
	set_process(not portrait.is_empty() and not GameManager.reduced_motion)
	if not expanded:
		_scroll_latest.call_deferred(weakref(audience))

# Each campaign altar phase has just one visual task. Dialogue remains
# in the conversation while composing; offer and blessing screens replace
# it with the real executable actions, not a second explanatory transcript.
func _slot_target(spells:Array,blessing:bool) -> void:
	if _normal_campaign():
		var strip:=Icons.new()
		audience.add_child(strip)
		strip.bind_book(session.book,session.select_loadout if session.can_select_loadout() else Callable(),session.book.selected_slot,42)
		return
	if spells.is_empty(): return
	var selected:int=session.book.selected_slot
	var target:String=Lines.spell_name(spells[selected].data)
	var text:=Ui.lang("Upgrade target: slot %d · %s","Цель улучшения: ячейка %d · %s") if blessing else Ui.lang("Selected slot %d · %s","Выбрана ячейка %d · %s")
	var label:=Ui.label(audience,text%[selected+1,target],16,Ui.PALE,true)
	label.name="PrayerTarget"
	if spells.size()<2: return
	var slots:=Ui.row(audience,5)
	slots.name="PrayerSlotSelector"
	for i in spells.size():
		var btn:=Ui.button(slots,"Slot"+str(i+1),str(i+1),session.select_loadout.bind(i),"selected" if i==selected else "quiet",16)
		btn.tooltip_text=Lines.spell_name(spells[i].data)
		btn.disabled=i==selected

func _wallet_summary() -> String:
	var book=session.book
	var price:int=book.binding_price()
	var quote:=Ui.lang("%d offerings · %d/6 slots · New: %d","%d подношений · %d/6 ячеек · Новая: %d")
	if book.needs_replacement(): quote=Ui.lang("%d offerings · %d/6 slots · Replace: %d","%d подношений · %d/6 ячеек · Замена: %d")
	return quote%[int(GameManager.player_stats.materials),book.all_spells().size(),price]

func _offer_wallet_text() -> String:
	var available:=int(GameManager.player_stats.materials)
	var shortfall:=maxi(0,session.book.binding_price()-available)
	var text:=Ui.lang("%d offerings available","Доступно %d подношений")%available
	if shortfall>0: text+=Ui.lang(" · Need %d more"," · Нужно ещё %d")%shortfall
	return text

const AUTHORED_NAMES:={"sunshard":"AuthoredSunshard","moonring":"AuthoredMoonring","thorn_wisp":"AuthoredThornWisp"}

func _authored_choices(available:Array) -> void:
	var book=session.book
	var price:int=book.authored_price()
	Ui.label(audience,Ui.lang("Choose a free authored starter","Выбери бесплатную готовую молитву") if price==0 else Ui.lang("Add an authored prayer · %d offerings","Добавить готовую молитву · %d подношений")%price,16,Ui.GOLD,true)
	var names:={"sunshard":Ui.lang("Sunshard · Automatic ranged shot","Солнечный осколок · Автоматический выстрел"),
		"moonring":Ui.lang("Moonring · Automatic close-area burst","Лунное кольцо · Автоматическая волна"),
		"thorn_wisp":Ui.lang("Thorn Wisp · %s: pursuing familiar","Терновый дух · %s: преследующий спутник")%Ui.action("cast_spell")}
	for id in available:
		var quote:Dictionary=book.authored_quote(id)
		if quote.is_empty(): continue
		var text:String=names[id]
		if price>0: text+=Ui.lang(" · %d offerings"," · %d подношений")%price
		var btn:=Ui.button(audience,AUTHORED_NAMES[id],text,_purchase_authored.bind(id,quote),"gold" if _focus_fallback==null else "normal",16)
		btn.disabled=GameManager.player_stats.materials<price
		btn.tooltip_text=Ui.lang("Hand-authored · no provider request · adds one slot","Готовая молитва · без запроса к провайдеру · добавляет ячейку")
		if _focus_fallback==null and not btn.disabled: _focus_fallback=btn

func _purchase_authored(id:String,quote:Dictionary) -> void:
	if session.authored_starter(id,quote):
		committed.emit()
		AudioBus.play("combine")

const COMPANION_NAMES:={"rain_bead":"AuthoredRainBead","knell":"AuthoredKnell"}

func _companion_choices(available:Array) -> void:
	var book=session.book
	Ui.label(audience,Ui.lang("One utility companion · %d offerings","Один спутник поддержки · %d подношений")%book.COMPANION_PRICE,16,Ui.GOLD,true)
	var names:={"rain_bead":Ui.lang("Rain Bead · Slows 30% for 0.8s","Капля дождя · Замедляет на 30% на 0,8 с"),
		"knell":Ui.lang("Knell · Repels nearby foes (30px)","Погребальный звон · Отталкивает врагов (30 пкс)")}
	for id in available:
		var quote:Dictionary=book.companion_quote(id)
		if quote.is_empty(): continue
		var text:String=names[id]+Ui.lang(" · %d offerings"," · %d подношений")%book.COMPANION_PRICE
		var btn:=Ui.button(audience,COMPANION_NAMES[id],text,_purchase_companion.bind(id,quote),"normal",16)
		btn.disabled=GameManager.player_stats.materials<book.COMPANION_PRICE
		btn.tooltip_text=Ui.lang("Hand-authored · no damage · adds one slot","Готовая молитва · без урона · добавляет ячейку")
		if _focus_fallback==null and not btn.disabled: _focus_fallback=btn

func _purchase_companion(id:String,quote:Dictionary) -> void:
	if session.authored_companion(id,quote):
		committed.emit()
		AudioBus.play("combine")

# Localized label codebook only. The session returns closed presentation
# categories, never raw request text. No dashboard or estimated progress.
func _ritual_word(code:String)->String:
	var names:Dictionary={"familiar":["Familiar","Спутник"],"projectile":["Projectile","Снаряд"],"field":["Field","Поле"],"blade":["Blade","Клинок"],"multi":["Several forms","Несколько форм"],"seek":["Seeking","Самонаведение"],"straight":["Straight","Прямой ход"],"orbit":["Orbiting","Орбита"],"follow":["Following","Следует"],"fixed":["Placed","На месте"],"reactive":["Reactive","Реакция"],"damage":["Damage","Урон"],"venom":["Poison","Яд"],"fire":["Fire","Огонь"],"shock":["Lightning","Молния"],"control":["Control","Контроль"],"heal":["Healing","Лечение"],"guard":["Protection","Защита"],"mixed":["Combined effects","Смешанные эффекты"],"other":["Other","Другое"]}
	var words:Array=names.get(code,["…","…"])
	return Ui.lang(words[0],words[1])

func _ritual_caption(facts:Dictionary)->String:
	match facts.stage:
		"proposed":return Ui.lang("Weaving a proposed prayer","Создание замысла")
		"checking":return Ui.lang("Testing the prayer in practice","Испытание молитвы")
		"tested":return Ui.lang("Candidate tested · preparing offer","Проверено · подготовка предложения")
		_:return Ui.lang("Vesper listens…","Веспер слушает…")

func _ritual_labels(parent:Control,facts:Dictionary)->void:
	var row:=Ui.row(parent,9)
	row.name="RitualIngredients"
	var headings:Array=[Ui.lang("Form","Форма"),Ui.lang("Motion","Ход"),Ui.lang("Effect","Эффект")]
	var colors:Array=[Ui.GOLD,Ui.LAVENDER,Ui.MINT]
	var keys:Array=["carrier","motion","effect"]
	for i in keys.size():
		var column:=Ui.column(row,1)
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var title:=Ui.label(column,headings[i],12,Ui.MUTED,true)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var code:String=facts.get(keys[i],"")
		var value:=_ritual_word(code)
		if i==0 and code=="multi" and facts.has("carriers"):
			value=" + ".join(facts.carriers.slice(0,2).map(func(k):return _ritual_word(k)))
			if facts.carriers.size()>2:value+=" +"
		if i==2 and code=="mixed" and facts.has("effects"):
			value=" + ".join(facts.effects.slice(0,2).map(func(k):return _ritual_word(k)))
			if facts.effects.size()>2:value+=" +"
		if i==1 and facts.get("trigger","")!="":
			value+=" · "+Ui.trigger(facts.trigger)
			if facts.get("cooldown",0)>0:value+=" "+Ui.seconds(facts.cooldown)
		var label:=Ui.label(column,value,15,colors[i] if code!="" else Ui.MUTED,true)
		label.name="Ingredient_"+keys[i]
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _campaign_audience() -> void:
	var book=session.book
	var spells:Array=book.all_spells()
	var phase:String=session.phase
	if book.settled:
		if _normal_campaign():
			_slot_target(spells,false)
			if book.equipped!=null:_card(book.equipped.data,false)
			if session.provider_access_allowed() and session.provider.capabilities().configured and session.can_afford_request():
				_focus_fallback=Ui.button(audience,"AnotherPrayer",Ui.lang("Another prayer","Новая молитва"),session.another_prayer,"normal",16)
			return
		if phase in ["upgrading","choosing"] and book.pending()>0: _slot_target(spells,true)
		_upgrade_view()
		if phase=="settled":
			var other_offline:bool=not book.authored_remaining().is_empty() or not book.companion_remaining().is_empty()
			if book.needs_replacement() and other_offline:
				Ui.label(audience,Ui.lang("All six slots occupied. Authored additions need an open slot.","Все шесть ячеек заняты. Для готовой молитвы нужна свободная ячейка."),15,Ui.MUTED,true)
			if session.provider.capabilities().configured or (not book.needs_replacement() and other_offline):
				var label:=Ui.lang("More prayers","Другие молитвы")
				if not session.provider.capabilities().configured:
					if book.authored_remaining().is_empty(): label=Ui.lang("Utility companion · %d offerings","Спутник поддержки · %d подношений")%book.COMPANION_PRICE
					elif book.companion_remaining().is_empty(): label=Ui.lang("More authored prayers · %d offerings","Готовые молитвы · %d подношений")%book.authored_price()
				var again:=Ui.button(audience,"AnotherPrayer",label,session.another_prayer,"quiet",16)
				again.size_flags_horizontal=SIZE_SHRINK_BEGIN
				if _focus_fallback==null: _focus_fallback=again
		return
	if session.showing_offer():
		if session.notice!="": Ui.label(audience,_system_message(session.notice),15,Ui.WARN,true)
		_offer()
		return
	if phase=="ready":
		if _normal_campaign():
			audience.alignment=BoxContainer.ALIGNMENT_CENTER
			_slot_target(spells,false)
			var affordability:Dictionary=session.request_affordability()
			if affordability.status=="unaffordable":
				Ui.label(audience,Ui.lang("Vesper awaits %d more offerings.","Веспер ждёт ещё %d подношений.")%affordability.shortfall,17,Ui.MUTED,true)
			elif session.provider.enabled and _messages.is_empty():
				Ui.label(audience,Ui.lang("What is your prayer?","Какова твоя молитва?"),24,Ui.PALE,true)
		else:
			var wallet:=Ui.label(audience,_wallet_summary(),15,Ui.GOLD,true)
			wallet.name="PrayerPrice"
			if session.can_select_loadout(): _slot_target(spells,false)
		var available:Array=book.authored_remaining()
		if session.mode=="new" and not available.is_empty():
			if book.needs_replacement():
				Ui.label(audience,Ui.lang("All six slots occupied. Authored prayers cannot replace a binding; custom replacement remains available.","Все шесть ячеек заняты. Готовые молитвы не заменяют связанные; замена своей молитвой доступна."),15,Ui.MUTED,true)
			else: _authored_choices(available)
		var companions:Array=book.companion_remaining()
		if session.mode=="new" and not companions.is_empty():
			if book.needs_replacement():
				if available.is_empty(): Ui.label(audience,Ui.lang("Utility companion needs an open slot.","Спутнику поддержки нужна свободная ячейка."),15,Ui.MUTED,true)
			else: _companion_choices(companions)
		if not session.provider.capabilities().configured or not session.provider_access_allowed():
			if GameManager.is_offline_practice():
				Ui.label(audience,Ui.lang("Offline practice · curated prayers","Учебный режим · готовые молитвы"),15,Ui.MUTED,true)
			elif not book.has_attack():
				Ui.label(audience,Ui.lang("Vesper is unavailable. Connect a configured provider, or return to choose Offline Practice.","Веспер недоступен. Подключи провайдера или вернись в учебный режим."),16,Ui.MUTED,true)
				Ui.button(audience,"ReturnToRealms",Ui.lang("Return to realms","К мирам"),_return_to_realms,"quiet",16)
		if not _normal_campaign() and session.provider.enabled and _messages.is_empty():
			Ui.label(audience,Ui.lang("What would you ask of Vesper?","О чём ты попросишь Веспера?"),18,Ui.PALE,true)
		# In this state the current target name and slot row are enough;
		# the large card belongs on the offer or settled screen.
	if _normal_campaign() and waiting():
		audience.alignment=BoxContainer.ALIGNMENT_CENTER
		_show_cinematic(audience,phase)
		var facts:Dictionary=session.cinematic_facts()
		_ritual_labels(audience,facts)
		var stage_message:=Ui.label(audience,_ritual_caption(facts),17,Ui.GOLD,true)
		stage_message.name="RitualCaption"
		stage_message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		return
	for entry in _messages: _bubble(entry[0],entry[1])
	if session.notice!="" and phase!="declined":
		Ui.label(audience,_system_message(session.notice),15,Ui.WARN,true)
	if waiting():
		var ritual:=Ritual.new()
		audience.add_child(ritual)
		ritual.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		ritual.set_reduced_motion(GameManager.reduced_motion)
		ritual.set_phase(session.phase)
		var phase_text:=Ui.lang("The prayer takes shape…","Молитва обретает форму…") if session.phase=="composing" else Ui.lang("Testing your prayer…","Проверка молитвы…")
		var message:=Ui.label(audience,phase_text,18,Ui.GOLD,true)
		message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		return
	if session.mode=="reply" and Lines.suggestion(session.axis)!="":
		var suggest:=Ui.button(audience,"Suggest",Ui.lang("Suggest a reply","Подсказать ответ"),_suggest,"quiet",16)
		suggest.size_flags_horizontal=SIZE_SHRINK_BEGIN
	if session.awaiting_delivery():
		var recovery:=Ui.row(audience,10)
		var retry:=Ui.button(recovery,"RetryDraft",Ui.lang("Retry tested draft","Запросить снова"),session.retry_delivery,"gold",17)
		retry.disabled=not session.provider.enabled or session.calls_left()==0 or not session.can_afford_request()
		var restart:=Ui.button(recovery,"StartOver",Ui.lang("New wish","Новая просьба"),_mode.bind("new"),"quiet",16)
		_focus_fallback=restart if retry.disabled else retry
	elif session.calls_left()==0 and session.provider.enabled:
		if session.provider.remaining(1)>0:
			_focus_fallback=Ui.button(audience,"FreshWish",Ui.lang("New wish","Новая просьба"),_mode.bind("new"),"quiet",16)
		else: Ui.label(audience,Ui.lang("No calls left in this session.","В этой сессии не осталось вызовов."),15,Ui.WARN,true)
	elif session.selected>=0:
		var previous:=Ui.button(audience,"PreviousWish",Ui.lang("Review previous wish","Предыдущая просьба"),_select.bind(session.selected),"quiet",16)
		previous.size_flags_horizontal=SIZE_SHRINK_BEGIN
		if _focus_fallback==null: _focus_fallback=previous

func _scroll_latest(ref: WeakRef) -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if ref.get_ref()==null or ref.get_ref()!=audience or expanded or session.phase=="closed": return
	if session.book.settled:
		_scroll.scroll_vertical = 0
		return
	var card := audience.get_node_or_null("SpellCard") as PanelContainer
	if card and confirm_id=="" and card.size.y>_scroll.size.y:
		# Never auto-focus an off-screen Accept on a long account. Start
		# at the spell and its trigger. Tab reaches the card's buttons.
		if is_instance_valid(_focus_fallback) and _focus_fallback.has_focus():
			_scroll.grab_focus()
		_scroll.scroll_vertical += roundi(card.global_position.y-_scroll.global_position.y)-3
	else:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func read_key(event: InputEventKey) -> bool:
	if not is_visible_in_tree() or not is_instance_valid(_scroll) or event.is_command_or_control_pressed() or event.alt_pressed: return false
	var focus := get_viewport().gui_get_focus_owner()
	# Shop calls this before TextEdit consumes Tab for indentation. Reverse
	# traversal returns to the last visible transcript action. Empty or
	# offline prayers skip the disabled Send button and reach Keep directly.
	if focus==editor and event.keycode==KEY_TAB:
		if _normal_campaign():
			var candidate:Control=editor.find_prev_valid_focus() if event.shift_pressed else editor.find_next_valid_focus()
			for i in 20:
				if candidate==null or candidate==editor:break
				if candidate.is_visible_in_tree() and candidate.focus_mode!=FOCUS_NONE and not (candidate is Button and candidate.disabled):
					candidate.grab_focus();return true
				candidate=candidate.find_prev_valid_focus() if event.shift_pressed else candidate.find_next_valid_focus()
			var back:Control=get_tree().current_scene.get_node_or_null("Shop/Panel/VBox/Footer/ContinueBtn") as Control if get_tree().current_scene!=null else null
			if is_instance_valid(back) and back.is_visible_in_tree() and not back.disabled:back.grab_focus()
			return true
		var target: Control = editor.find_prev_valid_focus() if event.shift_pressed else send_btn
		if target==null or target==editor or not target.is_visible_in_tree() or (target is Button and target.disabled):
			target = pass_btn
		if target.is_visible_in_tree() and not (target is Button and target.disabled):
			target.grab_focus()
		return true
	if event.shift_pressed: return false
	if focus==null or (focus!=_scroll and not _scroll.is_ancestor_of(focus)): return false
	var bar := _scroll.get_v_scroll_bar()
	if not bar.visible: return false
	var offset := _scroll.scroll_vertical
	var page := maxi(1,roundi(bar.page)-Ui.font(34))
	match event.keycode:
		KEY_PAGEUP: offset -= page
		KEY_PAGEDOWN: offset += page
		KEY_HOME: offset = 0
		KEY_END: offset = ceili(bar.max_value)
		KEY_UP,KEY_DOWN:
			if focus!=_scroll: return false
			offset += Ui.font(28)*(1 if event.keycode==KEY_DOWN else -1)
		_: return false
	# Scrolling a button out of view must never leave it ready to bind.
	if focus!=_scroll: _scroll.grab_focus()
	_scroll.scroll_vertical = offset
	return true

func _offer() -> void:
	var o := session.current_offer()
	if session.offers.size()>1 and confirm_id=="":
		var top := Ui.row(audience,8)
		for i in session.offers.size():
			var label := Ui.sentence("previous" if i==0 else "latest")
			Ui.button(top,"Compare"+str(i),label,_select.bind(i),"selected" if i==session.selected else "quiet",15)
	if session.previous_wish()!="" and (not _campaign() or expanded):
		_bubble(true,session.previous_wish())
	_card(o.spell.data,true)

func _card(s: Dictionary, proposal: bool) -> void:
	var paper := PanelContainer.new()
	paper.name = "SpellCard"
	paper.add_theme_stylebox_override("panel",Ui.box(_tile(),Ui.EDGE if _campaign() else Color("75546c"),14 if _campaign() else 17,10 if _campaign() else 14))
	audience.add_child(paper)
	var column := Ui.column(paper,6 if _campaign() else 8)
	var row := Ui.row(column,14)
	var first: Dictionary = s.art[0]
	var atlas := Art.atlas(first)
	if proposal and _normal_campaign():
		_show_cinematic(row,"offered",session.current_offer().id)
	else:
		var icon := Ui.icon(row,atlas.idle[0].texture,58 if _campaign() else 68)
		portrait = [icon,null,atlas,first]
	var labels := Ui.column(row,3)
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	if proposal and session.reviewing and not _campaign():
		Ui.label(labels,Ui.lang("Previous wish","Предыдущая просьба"),15,_muted(),true)
	Ui.label(labels,Lines.spell_name(s),19 if _campaign() else 20,_accent(),true)
	Ui.label(labels,Lines.cadence(s),16,_muted(),true)
	if _normal_campaign():
		var delivery:=Lines.compact_delivery(s)
		if delivery!="":Ui.label(column,delivery,15,Ui.GOLD,true)
	var summary := Lines.compact_effects(s) if _normal_campaign() else Lines.brief(s)
	if summary!="": Ui.label(column,summary,16 if _campaign() else 17,_ink(),true)
	var offer_report := session.current_offer() if proposal else {}
	var omitted := Lines.omission(s,offer_report.get("display_omissions"))
	if omitted!="" and not _normal_campaign(): Ui.label(column,omitted,17,Ui.WARN,true)
	if proposal and not _normal_campaign():
		var warning := Lines.caution(session.current_offer().report)
		if warning!="": Ui.label(column,warning,16,Ui.WARN,true)
	if proposal and session.requires_replacement():
		Ui.label(column,Lines.replacement(session.book.equipped.data),16,Ui.WARN,true)
		if confirm_id!="":
			Ui.label(column,Lines.differences(s,session.book.equipped),15,_ink(),true)
			if session.book.pending()>0:
				Ui.label(column,Ui.lang("Level picks with this spell · %d","Выборов для нового заклинания · %d")%session.book.pending(),15,_accent(),true)
	if proposal and _campaign() and not _normal_campaign():
		var wallet:=Ui.label(column,_offer_wallet_text(),15,Ui.WARN if GameManager.player_stats.materials<session.book.binding_price() else Ui.MUTED,true)
		wallet.name="OfferWallet"
	if proposal and _normal_campaign() and not session.book.can_bind_attack(session.current_offer().id,session.requires_replacement()):
		var blocked:=Ui.lang("Your first prayer must show actual damage in testing. Refine it or start again.","Первая молитва должна показать урон в испытании. Уточни её или начни новую.") if not session.book.has_attack() else Ui.lang("Keep at least one independently damaging prayer. Refine this offer or choose another slot.","Сохрани хотя бы одну молитву с подтверждённым уроном.")
		Ui.label(column,blocked,15,Ui.MUTED,true)
	var actions := Ui.row(column,8)
	var more := Ui.button(actions,"Timeline",Ui.lang("Hide details","Скрыть") if expanded else Ui.lang("Details","Подробнее"),_expand,"quiet",16)
	if proposal and confirm_id=="":
		var trial_id: String = session.current_offer().id
		Ui.button(actions,"TrySpell",Ui.lang("Try spell","Испытать"),try_spell.emit.bind(trial_id),"quiet",16)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(gap)
	if proposal:
		var o := session.current_offer()
		if session.book.loadout_mode and confirm_id=="":
			var price:int=session.book.binding_price()
			var action:=Ui.lang("Replace slot %d","Заменить ячейку %d")%(session.replacement_slot()+1) if session.requires_replacement() else Ui.lang("Bind prayer","Принять молитву")
			if _normal_campaign():Icons.crystal_row(actions,str(price),16)
			_focus_fallback=Ui.button(actions,"Bind",action+("" if _normal_campaign() else Ui.lang(" · %d offerings"," · %d подношений")%price),_bind.bind(o.id),"gold",17)
			_focus_fallback.disabled=not session.can_commit_offer() or GameManager.player_stats.materials<price
		elif confirm_id=="":
			_focus_fallback = Ui.button(actions,"Bind",Ui.lang("Accept spell","Принять"),_bind.bind(o.id),"gold",17)
		else:
			var replace_text:=Ui.sentence("replace")
			if _campaign(): replace_text=Ui.lang("Confirm · %d offerings","Подтвердить · %d подношений")%session.book.binding_price()
			_focus_fallback = Ui.button(actions,"Replace",replace_text,_confirm_replace.bind(o.id),"gold",16)
			if _campaign(): _focus_fallback.disabled=not session.can_commit_offer() or GameManager.player_stats.materials<session.book.binding_price()
			Ui.button(actions,"NeverMind",Ui.word("cancel"),cancel,"quiet",16)
	elif _focus_fallback==null:
		_focus_fallback = more
	if expanded: _details(s,proposal)

func _select(index: int) -> void:
	confirm_id = ""
	expanded = false
	preview_id = 0
	if session.select(index): focus_place("offer")

func _bind(id: String) -> void:
	if not session.showing_offer() or session.book.settled or session.current_offer().get("id","")!=id or not session.can_commit_offer(): return
	if session.requires_replacement():
		if confirm_id==id: return # Old Bind button cannot commit a queued second click.
		confirm_id = id
		_refresh()
		prompt_changed.emit()
		# A held key or second click must never replace without a separate choice.
		var back = audience.find_child("NeverMind",true,false)
		if back!=null: Ui.focus(back)
		return
	_commit_offer(id,false)

func _confirm_replace(id:String) -> void:
	if confirm_id!=id or not session.showing_offer() or session.current_offer().get("id","")!=id or not session.requires_replacement() or not session.can_commit_offer(): return
	_commit_offer(id,true)

func _commit_offer(_id:String,confirmed:bool) -> void:
	confirm_id = ""
	if session.bind(confirmed):
		_clear_editor()
		committed.emit()
		AudioBus.play("combine")
	else:
		_refresh()
		prompt_changed.emit()

func _details(s: Dictionary, proposal: bool) -> void:
	_preview(s)
	if _normal_campaign():
		var offer_report := session.current_offer() if proposal else {}
		var omitted:=Lines.omission(s,offer_report.get("display_omissions"))
		if not omitted.is_empty():Ui.label(audience,omitted,15,Ui.MUTED,true)
	for pair in [["happens",Lines.summary(s)],["when",Lines.when(s)],["limits",Lines.limits(s)]]:
		_pair(Ui.sentence(pair[0]),pair[1])
	if proposal:
		var warning := Lines.caution(session.current_offer().report,true)
		if warning!="": _pair(Ui.lang("Limits","Пределы"),warning)
		_pair(Ui.sentence("changes"),Lines.differences(s,session.book.equipped))
		if session.offers.size()==2:
			var other = session.offers[1-session.selected].spell
			_pair(Ui.sentence("compare"),Lines.differences(s,other,false))
	for line in Lines.timeline(s): Ui.label(audience,line,15,_muted(),true)

func _pair(heading: String, value: String) -> void:
	var row := Ui.row(audience,10)
	var l := Ui.label(row,heading,14,Ui.MINT)
	l.custom_minimum_size.x = Ui.font(124)
	var facts := Ui.label(row,value,15,Ui.PALE,true)
	facts.size_flags_horizontal = SIZE_EXPAND_FILL

func _expand() -> void:
	expanded = not expanded
	_redraw_audience()
	Ui.focus(audience.find_child("Timeline",true,false))

func _preview(s: Dictionary) -> void:
	var row := Ui.row(audience,12)
	preview_id = clampi(preview_id,0,s.art.size()-1)
	var a: Dictionary = s.art[preview_id]
	var atlas := Art.atlas(a)
	var normal := Ui.icon(row,atlas.idle[0].texture,int(a.size*a.scale/100.0))
	var large := Ui.icon(row,atlas.idle[0].texture,96)
	portrait = [normal,large,atlas,a]
	var v := Ui.column(row,3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	Ui.label(v,Lines.spell_name(s),18,Ui.PALE,true)
	Ui.label(v,Lines.term(a.palette)+" · "+Ui.sentence("natural")%int(a.size*a.scale/100.0),14,Ui.MUTED,true)
	if s.art.size()>1:
		var next := Ui.button(row,"Art",Ui.sentence("art")+" %d/%d"%[preview_id+1,s.art.size()],_cycle.bind(s.art.size()),"normal",14)
		next.size_flags_vertical = SIZE_SHRINK_CENTER

func _cycle(total: int) -> void:
	preview_id = (preview_id+1)%total
	_redraw_audience()
	Ui.focus(audience.find_child("Art",true,false))

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or portrait.is_empty() or GameManager.reduced_motion: return
	var now := Time.get_ticks_msec()
	if now<next_preview: return
	var a: Dictionary = portrait[3]
	var elapsed := floori(now*60.0/1000.0)
	var frame := floori(elapsed*4.0/a.period)%4
	var track: String = ["idle",a.motion if a.motion!="still" else "idle","action","impact"][floori(elapsed/float(a.period))%4]
	for i in 2:
		if portrait[i]!=null: portrait[i].texture = portrait[2][track][frame].texture
	next_preview = now+33

func _upgrade_view() -> void:
	var phase := session.phase
	audience.alignment = BoxContainer.ALIGNMENT_BEGIN if _campaign() else BoxContainer.ALIGNMENT_CENTER
	var heading := Ui.sentence(phase)
	if phase!="settled":
		var left: int = session.book.pending()
		heading = Ui.lang("Level %d   ·   %d left","Уровень %d   ·   Осталось %d")%[session.book.next_level(),left]
		heading += "   ·   "+(Ui.lang("Checking…","Проверяем…") if phase=="upgrading" else Ui.lang("Choose one","Выбери одно"))
	if _campaign() and phase!="settled":
		heading=Ui.lang("Checking level %d · %d left","Проверка уровня %d · Осталось %d")%[session.book.next_level(),session.book.pending()] if phase=="upgrading" else Ui.lang("Choose one · Level %d · %d left","Выбери одно · Уровень %d · Осталось %d")%[session.book.next_level(),session.book.pending()]
	var title := Ui.label(audience,heading,18 if _campaign() else 22,_accent(),true)
	if _campaign() and phase=="settled": title.hide()
	if phase=="upgrading":
		# Keep/Bind disappears on activation. Give Tab a safe, visible
		# starting point. Holding Enter here must never spend a credit.
		title.name = "Checking"
		title.focus_mode = FOCUS_ALL
		title.focus_entered.connect(_mark_check.bind(title,true))
		title.focus_exited.connect(_mark_check.bind(title,false))
		_mark_check(title,false)
		_focus_fallback = title
		Ui.label(audience,Ui.lang("Checking practice battles…","Проверка пробных боёв…") if _campaign() else Ui.lang("Shop with F1–F3 while you wait.","Пока идёт проверка, в магазине доступны F1–F3."),15 if _campaign() else 16,_muted(),true).name = "Progress"
	if phase=="choosing":
		for i in session.book.choices.size():
			var card: Dictionary = session.book.choices[i]
			var c: Dictionary = card.change
			var row := Ui.row(audience,8)
			var v := Ui.column(row,3)
			v.size_flags_horizontal = SIZE_EXPAND_FILL
			var scope := Lines.scope(c,session.book.equipped)
			Ui.label(v,scope+"   ·   "+Lines.upgrade_name(c,session.book.equipped),17,_ink(),true)
			var line := Ui.label(v,_delta(card),16,_muted(),true)
			_choice_widgets.append([line,card])
			var choose := Ui.button(row,"Choose"+str(i),Ui.sentence("choose"),_pick.bind(card.id),"gold",16)
			choose.size_flags_vertical = SIZE_SHRINK_CENTER
			if i==0: _focus_fallback = choose
			if i<2: _separator(audience)
	if phase!="settled":
		var skip := Ui.button(audience,"Skip",Ui.sentence("skip"),_skip.bind(session._make_ticket()),"quiet",16)
		skip.size_flags_horizontal = SIZE_SHRINK_BEGIN
		if phase=="upgrading": _focus_fallback.focus_next = _focus_fallback.get_path_to(skip)
	elif session.book.equipped!=null:
		var picked: Dictionary = session.book.last_pick
		if not picked.is_empty():
			var change: Dictionary = picked.change
			var summary := Lines.upgrade_name(change,session.book.equipped)
			if change.id>=0: summary = Lines.scope(change,session.book.equipped)+" · "+summary+" "+_delta(picked)
			else: summary += " +2"+("%" if change.field=="attack_speed_pct" else "")
			Ui.label(audience,Ui.lang("Applied","Выбрано")+"   ·   "+summary,17,Ui.PALE,true).name = "LastUpgrade"
		_card(session.book.equipped.data,false)
	else:
		Ui.label(audience,Ui.word("spell_idle"),16,_muted())
		if session.book.chosen not in ["none","skip"] and not session.book.upgrades.is_empty():
			Ui.label(audience,Ui.word(session.book.upgrades.back().field)+" +2",18,_accent())

func _progress(completed: int) -> void:
	if session.phase!="upgrading" or not is_instance_valid(audience): return
	var line := audience.get_node_or_null("Progress") as Label
	if line:
		line.text = (Ui.lang("%d practice battles checked","Проверено боёв · %d") if _campaign() else Ui.lang("%d practice battles checked   ·   F1–F3 to shop","Проверено боёв · %d   ·   Магазин F1–F3"))%completed

func _mark_check(title: Label, active: bool) -> void:
	title.add_theme_stylebox_override("normal",Ui.box(Color.TRANSPARENT,_accent() if active else Color.TRANSPARENT,8,8,2))

func _delta(card: Dictionary) -> String:
	var guns = GameManager.fire_intervals(card.delta) if card.change.field=="attack_speed_pct" else null
	return Lines.delta(card,GameManager.player_stats,guns)

func refresh_numbers() -> void:
	for widget in _choice_widgets: widget[0].text = _delta(widget[1])
	if not _campaign() or not is_instance_valid(audience) or session.phase=="closed": return
	if is_instance_valid(_wallet_amount):_wallet_amount.text=str(int(GameManager.player_stats.materials))
	if is_instance_valid(_price_amount):_price_amount.text=str(session.book.binding_price())
	var wallet:=audience.find_child("PrayerPrice",true,false) as Label
	if wallet!=null: wallet.text=_wallet_summary()
	var offer_wallet:=audience.find_child("OfferWallet",true,false) as Label
	var unaffordable:bool=GameManager.player_stats.materials<session.book.binding_price()
	if offer_wallet!=null:
		offer_wallet.text=_offer_wallet_text()
		offer_wallet.add_theme_color_override("font_color",Ui.WARN if unaffordable else Ui.MUTED)
	for id in AUTHORED_NAMES:
		var authored:=audience.find_child(AUTHORED_NAMES[id],true,false) as Button
		if authored!=null:
			authored.disabled=session.book.authored_quote(id).is_empty() or GameManager.player_stats.materials<session.book.authored_price()
	for id in COMPANION_NAMES:
		var companion:=audience.find_child(COMPANION_NAMES[id],true,false) as Button
		if companion!=null:
			companion.disabled=session.book.companion_quote(id).is_empty() or GameManager.player_stats.materials<session.book.COMPANION_PRICE
	if session.showing_offer():
		var accept:=audience.find_child("Bind" if confirm_id=="" else "Replace",true,false) as Button
		if accept!=null: accept.disabled=unaffordable or not session.can_commit_offer()

func _pick(id: String) -> void:
	if session.choose(id,GameManager.player_stats):
		committed.emit()
		AudioBus.play("buy")

func _skip(ticket: Dictionary) -> void:
	if session.skip(ticket): committed.emit()

func focus_default() -> void:
	if session.book.settled: focus_place("upgrade")
	elif session.mode=="reply": focus_place("editor")
	elif session.showing_offer(): focus_place("offer")
	else: focus_place("editor")

func focus_place(place: String) -> void:
	if not is_visible_in_tree(): return
	if _campaign() and place=="editor" and not session.provider.enabled:
		if connect_btn.visible and not connect_btn.disabled: Ui.focus(connect_btn)
		elif is_instance_valid(_focus_fallback): Ui.focus(_focus_fallback)
		elif pass_btn.visible and not pass_btn.disabled: Ui.focus(pass_btn)
		return
	if place=="editor" and editor.visible and editor.editable:
		if not session.provider.enabled and not connect_btn.disabled: Ui.focus(connect_btn)
		elif not session.provider.capabilities().configured: Ui.focus(pass_btn)
		else: Ui.focus(editor)
	elif _focus_fallback!=null: Ui.focus(_focus_fallback)
