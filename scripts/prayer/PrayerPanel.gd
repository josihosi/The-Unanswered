extends ScrollContainer
## A scrollable audience. The common footer belongs to Shop, so both exits
## remain reachable even while the provider or a simulation is busy.
signal committed
signal prompt_changed
const Ui := preload("res://scripts/ui/Ui.gd")
const Session := preload("res://scripts/prayer/PrayerSession.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Sigil := preload("res://scripts/ui/Eclipse.gd")
const Contract := preload("res://scripts/spells/SpellContract.gd")
var session := Session.new()
var confirm_id := ""
var expanded := false
var editor: TextEdit
var welcome: VBoxContainer
var audience: VBoxContainer
var action_row: HBoxContainer
var modes := {}
var connect_btn: Button
var send_btn: Button
var pass_btn: Button
var status: Label
var count: Label
var context: Label
var price: Label
var portrait: Array = []
var next_preview := 0
var preview_id := 0
var _phase := ""
var _choice_widgets := []
var _stripped := false
var _focus_fallback: Button

func _ready() -> void:
	session.name = "Session"
	add_child(session)
	session.changed.connect(_refresh)
	set_process(false)

func open() -> void:
	_phase = ""
	confirm_id = ""
	expanded = false
	preview_id = 0
	_choice_widgets.clear()
	portrait.clear()
	for child in get_children():
		if child is Control:
			remove_child(child)
			child.queue_free()
	var stacks: BoxContainer
	if Ui.large: stacks = Ui.column(self,16)
	else: stacks = Ui.row(self,14)
	stacks.size_flags_horizontal = SIZE_EXPAND_FILL
	stacks.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _panel(stacks,Ui.TILE)
	if not Ui.large:
		left.custom_minimum_size.x = 464
		left.size_flags_horizontal = SIZE_FILL
	welcome = Ui.column(left,8)
	_build_editor()
	var right := _panel(stacks,Color("162037"))
	audience = Ui.column(right,8)
	session.enter(GameManager.book,GameManager.wave+1,Ui.language)

func _panel(parent: Control, tint: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.size_flags_vertical = SIZE_EXPAND_FILL
	Ui.surface(p,tint,18)
	parent.add_child(p)
	return p

func _build_editor() -> void:
	var top := Ui.row(welcome)
	status = Ui.label(top,"",16,Ui.MINT,true)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	connect_btn = Ui.button(top,"Connect","",_enable,"normal",14)
	var privacy := Ui.label(welcome,Ui.sentence("privacy"),14,Ui.MUTED,true)
	privacy.name = "Disclosure"
	price = Ui.label(welcome,Ui.sentence("fees"),14,Ui.GOLD,true)
	action_row = Ui.row(welcome,7)
	modes = {}
	for id in ["new","reshape","counter"]:
		modes[id] = Ui.button(action_row,"Mode_"+id,Ui.sentence(id),_mode.bind(id),"normal",14)
		modes[id].size_flags_horizontal = SIZE_EXPAND_FILL
	context = Ui.label(welcome,"",14,Ui.MUTED,true)
	editor = TextEdit.new()
	editor.name = "Prayer"
	editor.custom_minimum_size = Vector2(0,Ui.font(90))
	editor.size_flags_vertical = SIZE_EXPAND_FILL
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.scroll_fit_content_height = false
	editor.virtual_keyboard_enabled = false
	editor.add_theme_stylebox_override("normal",Ui.box(Ui.BG,Ui.EDGE,12))
	editor.add_theme_stylebox_override("read_only",Ui.box(Ui.BG,Ui.EDGE,12))
	editor.add_theme_stylebox_override("focus",Ui.box(Color.TRANSPARENT,Ui.MINT,0,9,2))
	editor.add_theme_color_override("font_color",Ui.PALE)
	editor.add_theme_color_override("font_placeholder_color",Ui.MUTED)
	editor.add_theme_color_override("caret_color",Ui.GOLD)
	editor.add_theme_font_size_override("font_size",Ui.font(17))
	editor.placeholder_text = Ui.sentence("hint")
	editor.text_changed.connect(_type)
	if "accessibility_name" in editor: editor.accessibility_name = Ui.word("pray")
	welcome.add_child(editor)
	count = Ui.label(welcome,"",14,Ui.MUTED)
	var actions := Ui.row(welcome,8)
	send_btn = Ui.button(actions,"Submit",Ui.sentence("submit")+"   Ctrl+Enter",send,"gold",14)
	pass_btn = Ui.button(actions,"Pass",Ui.sentence("pass"),_pass,"normal",14)
	for b in [send_btn,pass_btn]: b.size_flags_horizontal = SIZE_EXPAND_FILL

func _clear_editor() -> void:
	if is_instance_valid(editor):
		editor.clear()
		editor.clear_undo_history()

func close() -> void:
	_clear_editor()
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
	count.text = "%d / %d"%[n,session.limit()]
	count.add_theme_color_override("font_color",Ui.WARN if n>session.limit() else Ui.MUTED)
	send_btn.disabled = invalid or not session.provider.enabled or waiting() or not editor.editable or confirm_id!=""
	if n>session.limit(): count.text += "    "+Ui.sentence("shorten")

func _enable() -> void:
	if not connect_btn.disabled:
		session.enable(not session.provider.enabled)
		focus_place("editor")

func _mode(id: String) -> void:
	if session.pick_mode(id):
		_clear_editor()
		_type()
		focus_place("editor")

func send() -> void:
	if not visible or not is_visible_in_tree() or send_btn.disabled or not send_btn.visible: return
	if session.submit(editor.text):
		_clear_editor()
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
		_redraw_audience()
		prompt_changed.emit()
		focus_place("offer")

func _pass() -> void:
	confirm_id = ""
	if session.keep():
		_clear_editor()
		committed.emit()

func _refresh() -> void:
	if session.phase=="closed" or not is_instance_valid(editor): return
	var settled: bool = session.book.settled
	var details: Dictionary = session.provider.capabilities()
	var can_edit := not waiting() and not settled and confirm_id==""
	var phase_changed := _phase!=session.phase
	if phase_changed:
		expanded = false
		if session.phase=="offered": preview_id = 0
		_phase = session.phase
	status.text = Ui.connection(session.provider)
	status.add_theme_color_override("font_color",Ui.MINT if details.configured else Ui.GOLD)
	connect_btn.text = Ui.sentence("disconnect" if details.enabled else "connect")
	connect_btn.disabled = not details.configured or settled or waiting()
	price.visible = details.configured and not details.get("test_double",false)
	action_row.visible = not settled
	modes.reshape.disabled = session.book.equipped==null
	modes.counter.visible = session.selected>=0
	for id in modes:
		modes[id].disabled = not can_edit or (id=="reshape" and session.book.equipped==null)
		Ui.decor(modes[id],"selected" if id==session.mode else "normal",14)
	context.text = Ui.sentence("locked" if settled else session.mode+"_context")
	editor.editable = can_edit
	editor.visible = not settled
	count.visible = not settled
	send_btn.visible = not settled
	pass_btn.visible = not settled
	pass_btn.disabled = not can_edit
	pass_btn.text = Ui.sentence("pass" if session.book.equipped==null else "keep")
	if session.phase=="failed" and session.notice not in ["ALLOWANCE","STALE"] and editor.text=="":
		editor.text = session.retry_text()
		editor.set_caret_column(editor.text.length())
	_type()
	_redraw_audience()

func _redraw_audience() -> void:
	portrait.clear()
	_choice_widgets.clear()
	_focus_fallback = null
	Ui.clear(audience)
	if session.notice!="" and session.phase!="declined":
		Ui.label(audience,Lines.system_error(session.notice),16,Ui.WARN,true)
	match session.phase:
		"composing","checking":
			Ui.label(audience,Ui.sentence("craft" if session.phase=="composing" else "checking"),22,Ui.GOLD,true)
			Ui.label(audience,Ui.sentence("decisions") % [session.decisions,Contract.MAX_DECISIONS,session.repairs],16,Ui.MUTED,true)
			Ui.label(audience,Ui.sentence("cancel_cost"),15,Ui.MUTED,true)
		"upgrading","choosing","settled": _upgrade_view()
		_:
			if session.phase=="clarify":
				Ui.label(audience,Lines.question(session.axis),19,Ui.GOLD,true)
			elif session.phase=="declined":
				Ui.label(audience,Lines.refuse(session.notice),19,Ui.GOLD,true)
			if session.selected>=0: _offer()
			elif session.book.equipped!=null:
				Ui.label(audience,Ui.sentence("bound"),16,Ui.MINT)
				_details(session.book.equipped.data,false)
			else: _first_audience()
	set_process(not portrait.is_empty() and not GameManager.reduced_motion)

func _first_audience() -> void:
	var mark := Sigil.new()
	mark.custom_minimum_size = Vector2.ONE*100
	mark.size_flags_horizontal = SIZE_SHRINK_CENTER
	audience.add_child(mark)
	var title := Ui.label(audience,Ui.sentence("offer_title"),23,Ui.GOLD,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rules := Ui.label(audience,Ui.sentence("offer_rules"),16,Ui.PALE,true)
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var extra := Ui.label(audience,Ui.sentence("offer_hint" if session.provider.capabilities().configured else "offline_hint"),15,Ui.MUTED,true)
	extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	audience.alignment = BoxContainer.ALIGNMENT_CENTER

func _offer() -> void:
	var o := session.current_offer()
	var s: Dictionary = o.spell.data
	audience.alignment = BoxContainer.ALIGNMENT_BEGIN
	var top := Ui.row(audience,8)
	if session.offers.size()>1:
		for i in session.offers.size():
			Ui.button(top,"Compare"+str(i),Ui.sentence("previous" if i==0 else "latest"),_select.bind(i),"selected" if i==session.selected else "normal",14)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(gap)
	if confirm_id=="":
		_focus_fallback = Ui.button(top,"Bind",Ui.sentence("bind"),_bind.bind(o.id),"gold",16)
	else:
		_focus_fallback = Ui.button(top,"Replace",Ui.sentence("replace"),_bind.bind(o.id),"gold",15)
		Ui.button(top,"NeverMind",Ui.word("cancel"),cancel,"normal",14)
	Ui.label(audience,Lines.speak(s,session.book.run_seed,session.book.visit),16,Ui.GOLD,true)
	_details(s,true)

func _select(index: int) -> void:
	confirm_id = ""
	expanded = false
	preview_id = 0
	if session.select(index): focus_place("offer")

func _bind(id: String) -> void:
	if waiting() or session.book.settled or session.current_offer().get("id","")!=id: return
	if session.book.equipped!=null and confirm_id!=id:
		confirm_id = id
		_refresh()
		prompt_changed.emit()
		# A held key or second click must never replace without a separate choice.
		var back = audience.find_child("NeverMind",true,false)
		if back!=null: Ui.focus(back)
		return
	var confirmed := confirm_id==id
	confirm_id = ""
	if session.bind(confirmed):
		_clear_editor()
		committed.emit()
		AudioBus.play("combine")
	else:
		_refresh()
		prompt_changed.emit()

func _details(s: Dictionary, proposal: bool) -> void:
	var omitted := Lines.omission(s)
	if omitted!="": Ui.label(audience,omitted,16,Ui.WARN,true)
	_preview(s)
	for pair in [["happens",Lines.summary(s)],["when",Lines.when(s)],["limits",Lines.limits(s)]]:
		_pair(Ui.sentence(pair[0]),pair[1])
	if proposal:
		_pair(Ui.sentence("changes"),Lines.differences(s,session.book.equipped))
		if session.offers.size()==2:
			var other = session.offers[1-session.selected].spell
			_pair(Ui.sentence("compare"),Lines.differences(s,other,false))
	var more := Ui.button(audience,"Timeline",Ui.sentence("less" if expanded else "more"),_expand,"normal",14)
	if _focus_fallback==null: _focus_fallback = more
	if expanded:
		for line in Lines.timeline(s): Ui.label(audience,line,14,Ui.MUTED,true)

func _pair(heading: String, value: String) -> void:
	var row := Ui.row(audience,10)
	var l := Ui.label(row,heading,14,Ui.MINT)
	l.custom_minimum_size.x = Ui.font(124)
	var facts := Ui.label(row,value,15,Ui.PALE,true)
	facts.size_flags_horizontal = SIZE_EXPAND_FILL

func _expand() -> void:
	expanded = not expanded
	_redraw_audience()
	Ui.focus(audience.get_node("Timeline"))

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
	for i in 2: portrait[i].texture = portrait[2][track][frame].texture
	next_preview = now+33

func _upgrade_view() -> void:
	audience.alignment = BoxContainer.ALIGNMENT_BEGIN
	var phase := session.phase
	Ui.label(audience,Ui.sentence(phase),21,Ui.GOLD,true)
	if phase=="choosing":
		for i in session.book.choices.size():
			var card: Dictionary = session.book.choices[i]
			var c: Dictionary = card.change
			var row := Ui.row(audience,8)
			var v := Ui.column(row,2)
			v.size_flags_horizontal = SIZE_EXPAND_FILL
			var scope := Ui.sentence("run" if c.id<0 else "magic")
			if c.id>0: scope += "  "+str(c.id)
			Ui.label(v,Ui.word(c.field)+"   /   "+scope,16,Ui.MINT,true)
			var line := Ui.label(v,Lines.delta(card,GameManager.player_stats),15,Ui.PALE,true)
			_choice_widgets.append([line,card])
			if c.id>=0: Ui.label(v,Ui.sentence("up_price")%[card.cost,card.budget],14,Ui.MUTED,true)
			var choose := Ui.button(row,"Choose"+str(i),Ui.sentence("choose"),_pick.bind(card.id),"selected")
			choose.size_flags_vertical = SIZE_SHRINK_CENTER
			if i==0: _focus_fallback = choose
	if phase!="settled":
		var skip := Ui.button(audience,"Skip",Ui.sentence("skip"),_skip)
		if _focus_fallback==null: _focus_fallback = skip
	elif session.book.equipped!=null:
		_details(session.book.equipped.data,false)
	else:
		Ui.label(audience,Ui.word("spell_idle"),16,Ui.MUTED)
		if session.book.chosen!="skip" and not session.book.upgrades.is_empty():
			Ui.label(audience,Ui.word(session.book.upgrades.back().field)+" +2",18,Ui.MINT)

func refresh_numbers() -> void:
	for widget in _choice_widgets: widget[0].text = Lines.delta(widget[1],GameManager.player_stats)

func _pick(id: String) -> void:
	if session.choose(id,GameManager.player_stats):
		committed.emit()
		AudioBus.play("buy")

func _skip() -> void:
	if session.skip(): committed.emit()

func focus_default() -> void:
	if session.book.settled: focus_place("upgrade")
	elif session.selected>=0: focus_place("offer")
	else: focus_place("editor")

func focus_place(place: String) -> void:
	if not is_visible_in_tree(): return
	if place=="editor" and editor.visible and editor.editable:
		if not session.provider.enabled and not connect_btn.disabled: Ui.focus(connect_btn)
		elif not session.provider.capabilities().configured: Ui.focus(pass_btn)
		else: Ui.focus(editor)
	elif _focus_fallback!=null: Ui.focus(_focus_fallback)
