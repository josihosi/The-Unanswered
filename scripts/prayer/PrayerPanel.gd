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
	var page := Ui.column(self,12)
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.size_flags_vertical = SIZE_EXPAND_FILL
	var top := Ui.row(page,10)
	var title := Ui.label(top,Ui.lang("Luna","Луна"),30,AMBER)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	status = Ui.label(top,"",15,FAINT)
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
	audience = Ui.column(inset,14)
	_disclosure = Ui.column(page,4)
	_disclosure.name = "Disclosure"
	Ui.label(_disclosure,Ui.sentence("privacy"),16,INK,true)
	Ui.label(_disclosure,Ui.sentence("fees"),14,FAINT,true)
	_build_editor(page)
	Ui.decor(pass_btn,"quiet",15)
	session.enter(GameManager.book,GameManager.wave+1,Ui.language)

func _separator(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color("533c5d")
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func _build_editor(page: Control) -> void:
	count = Ui.label(page,"",14,FAINT,true)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_composer = Ui.row(page,12)
	editor = TextEdit.new()
	editor.name = "Prayer"
	editor.custom_minimum_size = Vector2(0,Ui.font(78))
	editor.size_flags_horizontal = SIZE_EXPAND_FILL
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.scroll_fit_content_height = false
	editor.virtual_keyboard_enabled = false
	editor.add_theme_stylebox_override("normal",Ui.box(TILE,RIM,14,12))
	editor.add_theme_stylebox_override("read_only",Ui.box(Color("21182b"),RIM,14,12))
	editor.add_theme_stylebox_override("focus",Ui.box(Color.TRANSPARENT,Color("d4a8ec"),0,12,2))
	editor.add_theme_color_override("font_color",INK)
	editor.add_theme_color_override("font_placeholder_color",FAINT)
	editor.add_theme_color_override("caret_color",AMBER)
	editor.add_theme_font_size_override("font_size",Ui.font(18))
	editor.text_changed.connect(_type)
	editor.tooltip_text = Ui.sentence("submit")+"   Ctrl+Enter"
	if "accessibility_name" in editor: editor.accessibility_name = Ui.word("pray")
	_composer.add_child(editor)
	send_btn = Ui.button(_composer,"Submit",Ui.sentence("submit"),send,"gold",18)
	send_btn.custom_minimum_size = Vector2(Ui.font(106),Ui.font(52))
	send_btn.size_flags_vertical = SIZE_SHRINK_CENTER
	send_btn.tooltip_text = "Ctrl+Enter"
	send_btn.add_theme_stylebox_override("disabled",Ui.box(Color("392945"),Color("594165"),12,10))
	send_btn.add_theme_color_override("font_disabled_color",FAINT)

func _clear_editor() -> void:
	if is_instance_valid(editor):
		editor.clear()
		editor.clear_undo_history()

func close() -> void:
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
	count.add_theme_color_override("font_color",Ui.WARN if n>session.limit() else FAINT)
	send_btn.disabled = invalid or not session.provider.enabled or waiting() or not editor.editable or confirm_id!=""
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
				if _phase=="checking":
					_remember(false,Lines.speak(session.current_offer().spell.data,session.book.run_seed,session.book.visit))
			"clarify":
				if session.notice=="": _remember(false,Lines.question(session.axis))
			"declined":
				if session.notice=="scope": _messages.clear()
				_remember(false,Lines.refuse(session.notice))
			"failed":
				if session.notice=="REFUSED": _messages.clear()
		_phase = session.phase
	status.text = Ui.word("scripted") if mock else ("" if details.configured else Ui.lang("Offline","Без сети"))
	if details.enabled and not settled:
		var meter := Ui.lang("%d calls left","Осталось %d выз.")%session.calls_left()
		status.text = (status.text if mock else Ui.lang("Paid API","Платный API"))+" · "+meter
	status.visible = status.text!=""
	connect_btn.text = Ui.sentence("disconnect" if details.enabled else "connect")
	if mock: connect_btn.text = Ui.lang("Disconnect","Отключить") if details.enabled else Ui.lang("Begin chat","Начать диалог")
	connect_btn.visible = details.configured and not settled
	connect_btn.disabled = not connect_btn.visible or waiting()
	Ui.decor(connect_btn,"quiet" if details.enabled else "gold",15)
	_disclosure.visible = details.configured and not details.enabled and not mock and not settled
	_menu.visible = can_edit and (details.enabled or session.book.equipped!=null or session.selected>=0 or session.mode in ["continue","reply"])
	if not _menu.visible: action_row.hide()
	modes.reshape.visible = session.book.equipped!=null
	modes.counter.visible = session.selected>=0
	for id in modes:
		modes[id].disabled = not can_edit or (id=="reshape" and session.book.equipped==null)
		Ui.decor(modes[id],"selected" if id==session.mode else "quiet",15)
	var exhausted: bool = can_edit and details.enabled and session.calls_left()==0
	editor.editable = can_edit and not session.awaiting_delivery() and not exhausted
	editor.placeholder_text = Ui.lang("Write a prayer…","Напиши молитву…") if session.mode=="new" else Ui.sentence(session.mode+"_context")
	if waiting(): editor.placeholder_text = Ui.lang("Listening…","Слушаю…")
	_composer.visible = not settled and confirm_id=="" and not session.awaiting_delivery() and not exhausted
	editor.visible = _composer.visible
	send_btn.visible = _composer.visible
	pass_btn.disabled = not can_edit
	if session.book.pending()>0:
		pass_btn.text = Ui.sentence("pass" if session.book.equipped==null else "keep")+" ×"+str(session.book.pending())
	else:
		pass_btn.text = Ui.lang("Pass","Пропустить") if session.book.equipped==null else Ui.lang("Keep spell","Оставить своё")
	if session.phase=="failed" and session.mode!="continue" and session.notice not in ["ALLOWANCE","STALE"] and editor.text=="":
		editor.text = session.retry_text()
		editor.set_caret_column(editor.text.length())
	_redraw_audience()
	_type()

func _bubble(player: bool, content: String) -> void:
	var line := MarginContainer.new()
	line.add_theme_constant_override("margin_left" if player else "margin_right",32 if Ui.large else 72)
	audience.add_child(line)
	var block := Ui.column(line,4)
	var who := Ui.label(block,Ui.lang("You","Ты") if player else Ui.lang("Luna","Луна"),15,Ui.LAVENDER if player else AMBER)
	var message := Ui.label(block,content,19,INK,true)
	if player:
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		message.add_theme_color_override("font_color",Color("e1cfee"))

func _redraw_audience() -> void:
	portrait.clear()
	_choice_widgets.clear()
	_focus_fallback = null
	Ui.clear(audience)
	audience.alignment = BoxContainer.ALIGNMENT_BEGIN
	if session.book.loadout_mode:
		var b=session.book
		var next_wave:=clampi(GameManager.wave+1,1,20)
		Ui.label(audience,"Next · Chapter %d/4 · %s"%[GameManager.Campaign.Pacing.chapter(next_wave)+1,GameManager.Campaign.phase(next_wave)],15,FAINT,true)
		var text:=Ui.lang("Prayer slots %d/6 · next prayer %d offerings","Молитвы %d/6 · цена %d подношений") % [b.all_spells().size(),b.binding_price()]
		Ui.label(audience,text,16,AMBER,true)
		var targeting:bool=b.settled and session.phase in ["upgrading","choosing"] and b.pending()>0
		if targeting or (not b.settled and session.can_select_loadout()):
			var spells:Array=b.all_spells()
			if targeting and not spells.is_empty():
				var target:String=Lines.spell_name(spells[b.selected_slot].data)
				Ui.label(audience,Ui.lang("Upgrade target: slot %d · %s","Цель улучшения: ячейка %d · %s")%[b.selected_slot+1,target],18,AMBER,true)
				Ui.label(audience,Ui.lang("Switch slots before choosing. Your level pick is not spent.","Смени ячейку до выбора. Улучшение не потрачено."),15,FAINT,true)
			var slots:=Ui.row(audience,5)
			for i in spells.size():
				var btn:=Ui.button(slots,"Slot"+str(i+1),str(i+1),session.select_loadout.bind(i),"selected" if i==b.selected_slot else "quiet",16)
				btn.tooltip_text=Lines.spell_name(spells[i].data)
				if targeting: btn.disabled=i==b.selected_slot
			if not b.settled and not b.has_attack():
				Ui.button(audience,"AuthoredSunshard","Bind Sunshard · free authored starter",session.authored_starter,"gold",17)
				if not session.provider.capabilities().configured:
					Ui.label(audience,"Sunshard is authored and works offline. Custom prayers require a configured provider; the first generated binding is still free.",15,FAINT,true)
		if b.settled and session.phase=="settled":
			Ui.button(audience,"AnotherPrayer","Pray again",session.another_prayer,"gold",17)
	if session.book.settled:
		_upgrade_view()
	else:
		if _messages.is_empty() and not session.showing_offer():
			audience.alignment = BoxContainer.ALIGNMENT_CENTER
			if session.provider.capabilities().configured:
				Ui.label(audience,Lines.greeting(),24,INK,true)
			else:
				var welcome := Ui.lang("Level up in battle to earn upgrades.","Повышай уровень в бою, чтобы получать улучшения.")
				if session.book.pending()>0: welcome = Ui.lang("You can spend your level picks offline.","Улучшения за уровни доступны и без сети.")
				Ui.label(audience,welcome,22,INK,true)
				Ui.label(audience,Ui.lang("Connect OpenAI outside the game to send a prayer.","Чтобы отправить молитву, настрой OpenAI вне игры."),17,FAINT,true)
		for entry in _messages: _bubble(entry[0],entry[1])
		if session.notice!="" and session.phase!="declined":
			Ui.label(audience,Lines.system_error(session.notice),16,Ui.WARN,true)
		if waiting():
			Ui.label(audience,Ui.lang("Luna is listening…","Луна слушает…"),19,AMBER,true)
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
				Ui.label(audience,Ui.sentence("bound"),16,AMBER,true)
				_card(session.book.equipped.data,false)
			if session.selected>=0 and not session.showing_offer():
				var previous := Ui.button(audience,"PreviousWish",Ui.lang("Review previous wish","Предыдущая просьба"),_select.bind(session.selected),"quiet",16)
				previous.size_flags_horizontal = SIZE_SHRINK_BEGIN
				if _focus_fallback==null: _focus_fallback = previous
	set_process(not portrait.is_empty() and not GameManager.reduced_motion)
	if not expanded:
		_scroll_latest.call_deferred(weakref(audience))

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
	if session.previous_wish()!="":
		_bubble(true,session.previous_wish())
	_card(o.spell.data,true)

func _card(s: Dictionary, proposal: bool) -> void:
	var paper := PanelContainer.new()
	paper.name = "SpellCard"
	paper.add_theme_stylebox_override("panel",Ui.box(TILE,Color("75546c"),17,14))
	audience.add_child(paper)
	var column := Ui.column(paper,8)
	var row := Ui.row(column,14)
	var first: Dictionary = s.art[0]
	var atlas := Art.atlas(first)
	var icon := Ui.icon(row,atlas.idle[0].texture,68)
	portrait = [icon,null,atlas,first]
	var labels := Ui.column(row,3)
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	if proposal and session.reviewing:
		Ui.label(labels,Ui.lang("Previous wish","Предыдущая просьба"),15,FAINT,true)
	Ui.label(labels,Lines.spell_name(s),20,AMBER,true)
	Ui.label(labels,Lines.cadence(s),16,FAINT,true)
	var summary := Lines.brief(s)
	if summary!="": Ui.label(column,summary,17,INK,true)
	var omitted := Lines.omission(s)
	if omitted!="": Ui.label(column,omitted,17,Ui.WARN,true)
	if proposal:
		var warning := Lines.caution(session.current_offer().report)
		if warning!="": Ui.label(column,warning,16,Ui.WARN,true)
	if proposal and session.requires_replacement():
		Ui.label(column,Lines.replacement(session.book.equipped.data),16,Ui.WARN,true)
		if confirm_id!="":
			Ui.label(column,Lines.differences(s,session.book.equipped),15,INK,true)
			if session.book.pending()>0:
				Ui.label(column,Ui.lang("Level picks with this spell · %d","Выборов для нового заклинания · %d")%session.book.pending(),15,AMBER,true)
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
			var action:="Replace slot %d" % (session.replacement_slot()+1) if session.requires_replacement() else "Bind new prayer"
			_focus_fallback=Ui.button(actions,"Bind",action+Ui.lang(" · %d offerings"," · %d подношений")%price,_bind.bind(o.id),"gold",17)
			_focus_fallback.disabled=not session.can_commit_offer() or GameManager.player_stats.materials<price
		elif confirm_id=="":
			_focus_fallback = Ui.button(actions,"Bind",Ui.lang("Accept spell","Принять"),_bind.bind(o.id),"gold",17)
		else:
			_focus_fallback = Ui.button(actions,"Replace",Ui.sentence("replace"),_confirm_replace.bind(o.id),"gold",16)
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
	for pair in [["happens",Lines.summary(s)],["when",Lines.when(s)],["limits",Lines.limits(s)]]:
		_pair(Ui.sentence(pair[0]),pair[1])
	if proposal:
		var warning := Lines.caution(session.current_offer().report,true)
		if warning!="": _pair(Ui.lang("Limits","Пределы"),warning)
		_pair(Ui.sentence("changes"),Lines.differences(s,session.book.equipped))
		if session.offers.size()==2:
			var other = session.offers[1-session.selected].spell
			_pair(Ui.sentence("compare"),Lines.differences(s,other,false))
	for line in Lines.timeline(s): Ui.label(audience,line,15,FAINT,true)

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
	audience.alignment = BoxContainer.ALIGNMENT_CENTER
	var heading := Ui.sentence(phase)
	if phase!="settled":
		var left: int = session.book.pending()
		heading = Ui.lang("Level %d   ·   %d left","Уровень %d   ·   Осталось %d")%[session.book.next_level(),left]
		heading += "   ·   "+(Ui.lang("Checking…","Проверяем…") if phase=="upgrading" else Ui.lang("Choose one","Выбери одно"))
	var title := Ui.label(audience,heading,22,AMBER,true)
	if phase=="upgrading":
		# Keep/Bind disappears on activation. Give Tab a safe, visible
		# starting point. Holding Enter here must never spend a credit.
		title.name = "Checking"
		title.focus_mode = FOCUS_ALL
		title.focus_entered.connect(_mark_check.bind(title,true))
		title.focus_exited.connect(_mark_check.bind(title,false))
		_mark_check(title,false)
		_focus_fallback = title
		Ui.label(audience,Ui.lang("Shop with F1–F3 while you wait.","Пока идёт проверка, в магазине доступны F1–F3."),16,FAINT,true).name = "Progress"
	if phase=="choosing":
		for i in session.book.choices.size():
			var card: Dictionary = session.book.choices[i]
			var c: Dictionary = card.change
			var row := Ui.row(audience,8)
			var v := Ui.column(row,3)
			v.size_flags_horizontal = SIZE_EXPAND_FILL
			var scope := Lines.scope(c,session.book.equipped)
			Ui.label(v,scope+"   ·   "+Lines.upgrade_name(c,session.book.equipped),17,INK,true)
			var line := Ui.label(v,_delta(card),16,FAINT,true)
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
		Ui.label(audience,Ui.word("spell_idle"),16,FAINT)
		if session.book.chosen not in ["none","skip"] and not session.book.upgrades.is_empty():
			Ui.label(audience,Ui.word(session.book.upgrades.back().field)+" +2",18,AMBER)

func _progress(completed: int) -> void:
	if session.phase!="upgrading" or not is_instance_valid(audience): return
	var line := audience.get_node_or_null("Progress") as Label
	if line:
		line.text = Ui.lang("%d practice battles checked   ·   F1–F3 to shop","Проверено боёв · %d   ·   Магазин F1–F3")%completed

func _mark_check(title: Label, active: bool) -> void:
	title.add_theme_stylebox_override("normal",Ui.box(Color.TRANSPARENT,AMBER if active else Color.TRANSPARENT,8,8,2))

func _delta(card: Dictionary) -> String:
	var guns = GameManager.fire_intervals(card.delta) if card.change.field=="attack_speed_pct" else null
	return Lines.delta(card,GameManager.player_stats,guns)

func refresh_numbers() -> void:
	for widget in _choice_widgets: widget[0].text = _delta(widget[1])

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
	if place=="editor" and editor.visible and editor.editable:
		if not session.provider.enabled and not connect_btn.disabled: Ui.focus(connect_btn)
		elif not session.provider.capabilities().configured: Ui.focus(pass_btn)
		else: Ui.focus(editor)
	elif _focus_fallback!=null: Ui.focus(_focus_fallback)
