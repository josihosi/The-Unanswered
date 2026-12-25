extends RefCounted
const Ui := preload("res://scripts/ui/Ui.gd")
const Sigil := preload("res://scripts/ui/Eclipse.gd")
const PORTRAIT := preload("res://assets/sprites/player.png")
const KEYS := ["move_up","move_left","move_down","move_right","cast_spell","switch_spell"]
var game
var host
var panel: PanelContainer
var header: HBoxContainer
var options: PanelContainer
var connection: HBoxContainer
var focus_id := ""
var changing := ""
var cards: GridContainer
var start: Button
var scroll: ScrollContainer

func setup(main, manager) -> void:
	host = main
	game = manager
	panel = main.title_screen.get_node("Panel")
	start = panel.get_node("VBox/StartBtn")
	cards = panel.get_node("VBox/CharScroll/CharGrid")
	scroll = cards.get_parent()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0,100)
	var col := panel.get_node("VBox")
	col.add_theme_constant_override("separation",10)
	header = Ui.row(col,16)
	header.name = "Masthead"
	col.move_child(header,0)
	col.get_node("Title").hide()
	col.get_node("Subtitle").hide()
	connection = Ui.row(col,14)
	col.move_child(connection,5)
	options = PanelContainer.new()
	options.name = "Options"
	main.title_screen.add_child(options)
	options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	options.hide()
	refresh()

func refresh() -> void:
	Ui.surface(panel,Ui.BG,30)
	Ui.clear(header)
	var signet := Sigil.new()
	signet.custom_minimum_size = Vector2(84,80)
	header.add_child(signet)
	var title := Ui.column(header,0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var main_title := Ui.label(title,"THE UNANSWERED",35 if not Ui.large else 27,Ui.GOLD)
	main_title.add_theme_constant_override("outline_size",2)
	Ui.label(title,Ui.word("tag"),16,Ui.MUTED,true)
	var lang_button := Ui.button(header,"Language","EN  /  RU",_language)
	var settings := Ui.button(header,"Settings",Ui.word("settings")+"   F2",show_options)
	for b in [lang_button,settings]: b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var heading := panel.get_node("VBox/CharLabel") as Label
	heading.text = Ui.word("choose")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Ui.typeface(heading,17,Ui.MINT)
	Ui.clear(cards)
	cards.columns = 3 if Ui.large else 4
	for key in ["h_separation","v_separation"]: cards.add_theme_constant_override(key,12)
	for ch in game.CHARACTER_DEFS: _card(ch)
	_mark_choice()
	Ui.clear(connection)
	var cap: Dictionary = host.shop.prayer.session.provider.capabilities()
	Ui.label(connection,Ui.connection(host.shop.prayer.session.provider),15,Ui.MINT if cap.configured else Ui.GOLD)
	var disclose := Ui.label(connection,Ui.word("disclose"),14,Ui.MUTED,true)
	disclose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.text = Ui.word("start")
	Ui.decor(start,"gold",20)
	var controls := panel.get_node("VBox/Controls") as Label
	var move := "".join(KEYS.slice(0,4).map(func(id):return Ui.action(id)))
	controls.text = "%s     %s    /    %s    /    %s    /    %s" % [move,Ui.word("move"),Ui.word("shoot"),
		Ui.word("aim"),Ui.trigger("invoke")]
	Ui.typeface(controls,14,Ui.MUTED,true)
	_overlays()
	host.hud.localize()
	if panel.visible: Ui.focus(start)

func _card(ch: Dictionary) -> void:
	var b := Ui.button(cards,"CharCard_"+ch.id,"",_choose.bind(ch.id))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(252 if not Ui.large else 340,182 if not Ui.large else 225)
	var inner := Ui.column(b,8)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 16
	inner.offset_right = -16
	inner.offset_top = 14
	inner.offset_bottom = -12
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := Ui.row(inner,12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var portrait := Ui.icon(row,PORTRAIT,46 if not Ui.large else 64)
	portrait.modulate = ch.tint
	var identity := Ui.column(row,0)
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(identity,Ui.word(ch.id),20,Ui.PALE)
	Ui.label(identity,Ui.word(ch.start_weapon),14,Ui.GOLD)
	var weapon: Dictionary = game.get_weapon_def(ch.start_weapon)
	Ui.icon(row,load(weapon.icon),32 if not Ui.large else 40)
	var stats := Ui.label(inner,Ui.modifiers(ch.mods),15,Ui.MUTED,true)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var description := "%s. %s. %s" % [Ui.word(ch.id),Ui.word(ch.start_weapon),stats.text]
	if "accessibility_name" in b: b.accessibility_name = description
	inner.minimum_size_changed.connect(_size_card.bind(b,inner))

func _size_card(b: Button, inner: Control) -> void:
	if not is_instance_valid(b) or b.is_queued_for_deletion(): return
	b.custom_minimum_size.y = maxf(225 if Ui.large else 182,inner.get_combined_minimum_size().y+30)

func _choose(id: String) -> void:
	game.selected_character = id
	_mark_choice()
	host.selection_sound()

func _mark_choice() -> void:
	for b in cards.get_children():
		var selected: bool = String(b.name).trim_prefix("CharCard_")==game.selected_character
		Ui.decor(b,"selected" if selected else "normal")
		if selected:
			b.add_theme_stylebox_override("normal",Ui.box(Color("19363c"),Ui.MINT,12,8,2))

func _overlays() -> void:
	for screen in [host.gameover_screen,host.win_screen,host.pause_screen]:
		var p: PanelContainer = screen.get_node("Panel")
		var v: VBoxContainer = p.get_node("VBox")
		Ui.surface(p,Color(Ui.BG,0.9),32)
		v.add_theme_constant_override("separation",18)
		var pause: bool = screen==host.pause_screen
		var win: bool = screen==host.win_screen
		v.get_node("Title").text = Ui.word("pause" if pause else ("won" if win else "loss"))
		Ui.typeface(v.get_node("Title"),38,Ui.GOLD)
		var b: Button = v.get_node("ResumeBtn" if pause else "RestartBtn")
		b.text = Ui.word("resume" if pause else "again")
		Ui.decor(b,"gold",20)
		b.custom_minimum_size.x = 320
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if pause:
			v.get_node("Hint").text = "Esc    "+Ui.word("resume")
			Ui.typeface(v.get_node("Hint"),16,Ui.MUTED)
			continue
		if win:
			v.get_node("Sub").text = Ui.word("victory")
			Ui.typeface(v.get_node("Sub"),20,Ui.MINT)
		else: Ui.typeface(v.get_node("WaveLabel"),20,Ui.MINT)
		var stats: GridContainer = v.get_node("Stats")
		stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stats.add_theme_constant_override("h_separation",90)
		for key in ["Kills","Dmg","Mats","Lvl"]:
			if not stats.has_node(key+"Lbl"): continue
			stats.get_node(key+"Lbl").text = Ui.word({"Kills":"kills","Dmg":"damage","Mats":"materials","Lvl":"level"}[key])
			Ui.typeface(stats.get_node(key+"Lbl"),18,Ui.MUTED)
			Ui.typeface(stats.get_node(key+"Val"),18,Ui.PALE)

func _language() -> void:
	Ui.language = "ru" if Ui.language=="en" else "en"
	refresh()
	if options.visible: show_options()
	else: Ui.focus(header.get_node("Language"))

func show_options() -> void:
	panel.hide()
	Ui.clear(options)
	options.show()
	Ui.surface(options,Ui.BG,30)
	var v := Ui.column(options,14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.custom_minimum_size.x = 950
	Ui.label(v,Ui.word("settings"),29,Ui.GOLD)
	var strip := Ui.row(v,9)
	var items := [
		["Language","EN  /  RU",_language],["Text",Ui.word("type")+"   "+("150%" if Ui.large else "100%"),_large],
		["Volume",Ui.word("volume")+"   "+Ui.word("off" if Ui.muted else "on"),_mute],
		["Motion",Ui.word("motion")+"   "+Ui.word("on" if game.reduced_motion else "off"),_motion]]
	for item in items:
		var b := Ui.button(strip,item[0],item[1],item[2],"normal",15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(v,Ui.word("remap"),16,Ui.MUTED)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation",8)
	grid.add_theme_constant_override("h_separation",56)
	v.add_child(grid)
	for action in KEYS:
		var l := Ui.label(grid,Ui.word(action),16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var choose := Ui.button(grid,action,Ui.word("key") if changing==action else Ui.action(action),_rebind.bind(action),"normal",16)
		choose.custom_minimum_size.x = 300
	var back := Ui.button(v,"Return",Ui.word("back")+"   Esc",hide_options,"gold",17)
	var focus := options.find_child(focus_id,true,false) as Button if focus_id!="" else null
	if focus == null: focus = back
	Ui.focus(focus)

func _large() -> void:
	Ui.large = not Ui.large
	focus_id = "Text"
	show_options()

func _mute() -> void:
	Ui.muted = not Ui.muted
	AudioServer.set_bus_mute(0,Ui.muted)
	focus_id = "Volume"
	show_options()

func _motion() -> void:
	game.reduced_motion = not game.reduced_motion
	focus_id = "Motion"
	show_options()

func _rebind(action: String) -> void:
	focus_id = action
	changing = action
	show_options()

func hide_options() -> void:
	changing = ""
	options.hide()
	panel.show()
	refresh()

func input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.keycode==KEY_F2 and not options.visible:
		show_options()
		return true
	if not options.visible: return false
	if changing!="":
		if event.keycode!=KEY_ESCAPE:
			var code: int = event.physical_keycode if event.physical_keycode else event.keycode
			var conflict: bool = code in [KEY_CTRL,KEY_ALT,KEY_SHIFT,KEY_ENTER,KEY_TAB,KEY_F2,KEY_SPACE] or \
				KEYS.any(func(id):return id!=changing and event.is_action(id))
			if conflict:
				options.find_child(changing,true,false).text = Ui.word("key_used")
				return true
			var new_event := InputEventKey.new()
			new_event.physical_keycode = code
			var old := InputMap.action_get_events(changing)
			InputMap.action_erase_events(changing)
			InputMap.action_add_event(changing,new_event)
			for alternate in old.slice(1): InputMap.action_add_event(changing,alternate)
		changing = ""
		show_options()
		return true
	if event.keycode==KEY_ESCAPE:
		hide_options()
		return true
	return false
