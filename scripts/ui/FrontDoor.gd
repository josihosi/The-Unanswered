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
var map_cards: GridContainer
var map_heading: Label
var role_heading: Label
var run_summary: Label
var difficulty_normal:Button
var difficulty_hard:Button
var difficulty_hint:Label

# Small authored map diagrams, deliberately not screenshots of unreleased art.
# The geometry suggests each realm's activity and never implies solid walls.
class RealmGlyph extends Control:
	var realm := {}
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var colors: Array = realm.get("palette",["111f28","263b36","648a70","e4b56d"])
		var back := Color(colors[0]); var floor_color := Color(colors[1])
		var ink := Color(colors[2]); var mark := Color(colors[3])
		var bounds := Rect2(Vector2(2,2),size-Vector2(4,4))
		draw_rect(bounds,back)
		draw_rect(bounds.grow(-5),floor_color)
		draw_rect(bounds,ink,false,1)
		var at := size*0.5
		var span := minf(size.x,size.y)*0.37
		match String(realm.get("id","cloister")):
			"cloister":
				draw_arc(at,span*0.8,0,TAU,32,ink,1.3,true)
				for i in 3:
					var point := at+Vector2.from_angle(-PI/2+TAU*i/3)*span*0.77
					draw_line(at,point,ink,1.5,true)
					draw_circle(point,5,mark)
					draw_circle(point,2,back)
				draw_circle(at,5,mark)
			"foundry":
				for i in 3:
					var y := (float(i)+1.0)*size.y/4.0
					draw_rect(Rect2(Vector2(10,y-3),Vector2(size.x-20,6)),ink)
					for x in range(13,int(size.x)-10,10):
						draw_line(Vector2(x,y+3),Vector2(x+5,y-3),mark,1)
				var valve := Vector2(size.x*0.73,size.y*0.5)
				draw_circle(valve,8,back)
				draw_arc(valve,7,0,TAU,18,mark,2,true)
				draw_line(valve-Vector2(5,0),valve+Vector2(5,0),mark,2)
			"observatory":
				for ring in [0.45,0.82]: draw_arc(at,span*ring,0,TAU,36,ink,1.2,true)
				var points := PackedVector2Array([at+Vector2(0,-span*0.8),at+Vector2(span*0.83,span*0.44),at+Vector2(-span*0.75,span*0.55),at+Vector2(0,-span*0.8)])
				draw_polyline(points,mark,1.2,true)
				for point in points: draw_circle(point,3,mark)
				draw_circle(at,6,back)
				draw_arc(at,6,0,TAU,18,mark,1.3,true)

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
	if game.fidelity_mode: _campaign_layout(col)
	refresh()

func refresh() -> void:
	if game.fidelity_mode:
		_campaign_refresh()
		return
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

# Campaign selection remains separate from the benchmark's legacy front door.
func _campaign_layout(col: VBoxContainer) -> void:
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.get_node("CharLabel").hide()
	scroll.remove_child(cards)
	var body := Ui.column(scroll,9)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_heading = Ui.label(body,"",15,Ui.GOLD,true)
	map_cards = GridContainer.new()
	map_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_cards.add_theme_constant_override("h_separation",10)
	map_cards.add_theme_constant_override("v_separation",10)
	body.add_child(map_cards)
	var modes:=Ui.row(body,8)
	Ui.label(modes,Ui.lang("DIFFICULTY","СЛОЖНОСТЬ"),15,Ui.GOLD)
	difficulty_normal=Ui.button(modes,"NormalMode",Ui.lang("Normal","Обычный"),_choose_difficulty.bind("normal"),"selected",15)
	difficulty_hard=Ui.button(modes,"HardMode",Ui.lang("Hard","Сложный"),_choose_difficulty.bind("hard"),"normal",15)
	difficulty_hint=Ui.label(body,"",13,Ui.MUTED,true)
	role_heading = Ui.label(body,"",15,Ui.GOLD,true)
	body.add_child(cards)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	run_summary = Ui.label(col,"",14,Ui.MINT,true)
	run_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.move_child(run_summary,start.get_index())

func _campaign_refresh() -> void:
	Ui.surface(panel,Color("171523"),24)
	Ui.clear(header)
	var signet := Sigil.new()
	signet.custom_minimum_size = Vector2(68,62)
	header.add_child(signet)
	var title := Ui.column(header,0)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var main_title := Ui.label(title,"THE UNANSWERED",33 if not Ui.large else 29,Ui.GOLD)
	main_title.add_theme_constant_override("outline_size",2)
	Ui.label(title,Ui.lang("In a broken world, steal a little light from the moon.","В разбитом мире укради немного лунного света."),15,Ui.MUTED,true)
	var lang_button := Ui.button(header,"Language","EN  /  RU",_language,"normal",14)
	var settings := Ui.button(header,"Settings",Ui.word("settings")+"  F2",show_options,"normal",14)
	for b in [lang_button,settings]: b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	map_cards.columns = 2 if Ui.large else 3
	cards.columns = 2 if Ui.large else 4
	for grid in [map_cards,cards]:
		for key in ["h_separation","v_separation"]: grid.add_theme_constant_override(key,10)
	Ui.typeface(map_heading,15,Ui.GOLD,true)
	map_heading.text = Ui.lang("01    CHOOSE A REALM    ·    three realms, three challenges","01    ВЫБЕРИ МИР    ·    три мира, три испытания")
	Ui.typeface(role_heading,15,Ui.GOLD,true)
	role_heading.text = Ui.lang("02    CHOOSE A PILGRIM    ·    every role begins without an ordinary weapon","02    ВЫБЕРИ ПАЛОМНИКА    ·    без обычного оружия")
	game.validate_campaign_selection()
	Ui.clear(map_cards)
	for realm in game.Campaign.MAPS: _realm_card(realm)
	Ui.clear(cards)
	for ch in game.character_roster(): _pilgrim_card(ch)
	Ui.clear(connection)
	var cap: Dictionary = host.shop.prayer.session.provider.capabilities()
	# Status keeps its natural one-line width; the adjacent disclosure wraps.
	# A wrapping, non-expanding HBox label collapses to a glyph-wide column.
	Ui.label(connection,Ui.connection(host.shop.prayer.session.provider) if cap.configured else Ui.lang("Offline · Sunshard available","Нет сети · Солнечный осколок доступен"),13,Ui.MINT if cap.configured else Ui.GOLD)
	var disclosure := Ui.label(connection,Ui.lang("Only submitted prayers and relevant play details are sent. New prayers need a configured provider.","Отправляются только молитвы и нужные данные игры. Для новых молитв требуется провайдер."),13,Ui.MUTED,true)
	disclosure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.typeface(run_summary,14,Ui.MINT,true)
	_mark_campaign_choices()
	Ui.decor(start,"gold",19)
	var controls := panel.get_node("VBox/Controls") as Label
	var move := "".join(KEYS.slice(0,4).map(func(id):return Ui.action(id)))
	controls.text = "%s %s  ·  %s  ·  %s  ·  %s  ·  %s  ·  %s" % [move,Ui.word("move"),Ui.word("aim"),Ui.trigger("invoke"),Ui.action("switch_spell")+" "+Ui.word("switch_spell"),Ui.action("interact_world")+Ui.lang(" interact"," действие"),Ui.lang("1–6 prayer slots","1–6 слоты молитв")]
	Ui.typeface(controls,13,Ui.MUTED,true)
	_overlays()
	host.hud.localize()
	if panel.visible: Ui.focus(start)

func _realm_name(realm: Dictionary) -> String:
	var ru := {"cloister":"Лунная обитель","foundry":"Пепельная кузница","observatory":"Обсерватория затмения"}
	return Ui.lang(realm.name,String(ru.get(realm.id,realm.name)))

func _realm_description(realm: Dictionary) -> String:
	var ru := {"cloister":"Разбитый сад. Удерживай лунные колодцы и найди реликвию.","foundry":"Пересекай огненные полосы, охлади канал и найди печать.","observatory":"Следуй за движущейся звездой и найди недостающую вершину."}
	return Ui.lang(realm.desc,String(ru.get(realm.id,realm.desc)))

func _card_content(b: Button, gap: int) -> VBoxContainer:
	var inside := Ui.column(b,gap)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_left = 12
	inside.offset_right = -12
	inside.offset_top = 9
	inside.offset_bottom = -9
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	return inside

func _fit_campaign_card(b: Button, inside: Control, minimum: float) -> void:
	if not is_instance_valid(b) or b.is_queued_for_deletion(): return
	var height := maxf(minimum,inside.get_combined_minimum_size().y+22)
	if absf(b.custom_minimum_size.y-height)>0.1: b.custom_minimum_size.y=height

func _realm_card(realm: Dictionary) -> void:
	var locked: bool = not game.map_unlocked(realm.id)
	var cleared: bool = realm.id in game.completed_maps
	var hard_cleared:bool=realm.id in game.hard_completed_maps
	var b := Ui.button(map_cards,"MapCard_"+realm.id,"",_choose_realm.bind(realm.id))
	b.custom_minimum_size = Vector2(300 if not Ui.large else 420,121 if not Ui.large else 160)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = locked
	var inside := _card_content(b,5)
	var row := Ui.row(inside,11)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := RealmGlyph.new()
	image.realm=realm
	image.custom_minimum_size = Vector2(70,53) if not Ui.large else Vector2(82,64)
	row.add_child(image)
	var text := Ui.column(row,1)
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Ui.label(text,_realm_name(realm),18,Ui.PALE,true)
	var difficulty := {"cloister":Ui.lang("I · INITIATE","I · ПОСЛУШНИК"),"foundry":Ui.lang("II · TRIAL","II · ИСПЫТАНИЕ"),"observatory":Ui.lang("III · ASCENDANT","III · ВОСХОЖДЕНИЕ")}
	var status := Ui.lang("LOCKED","ЗАКРЫТО") if locked else (Ui.lang("HARD CLEARED","СЛОЖНЫЙ ПРОЙДЕН") if hard_cleared else (Ui.lang("NORMAL CLEARED · HARD OPEN","ОБЫЧНЫЙ ПРОЙДЕН · СЛОЖНЫЙ ОТКРЫТ") if cleared else String(difficulty.get(realm.id,realm.difficulty))))
	Ui.label(text,status,12,Ui.WARN if locked else (Ui.MINT if cleared else Color(realm.palette[3])),true)
	var desc := Ui.label(inside,_realm_description(realm),13,Ui.MUTED,true)
	if locked: desc.text=Ui.lang("Finish both other realms to unlock this vigil.","Пройди оба других мира, чтобы открыть испытание.")
	b.tooltip_text = _realm_name(realm)+" — "+status+". "+desc.text
	if "accessibility_name" in b: b.accessibility_name = b.tooltip_text
	inside.minimum_size_changed.connect(_fit_campaign_card.bind(b,inside,b.custom_minimum_size.y))
	_fit_campaign_card(b,inside,b.custom_minimum_size.y)

func _pilgrim_name(ch: Dictionary) -> String:
	var ru := {"pilgrim":"Паломник","warden":"Страж","emberbound":"Искра","seer":"Провидец","penitent":"Кающийся","nomad":"Кочевник","thorn":"Терновник","fateweaver":"Прядущий судьбу","moonward":"Лунный хранитель","ash_courier":"Пепельный гонец","starbound":"Звёздный странник"}
	return Ui.lang(ch.name,String(ru.get(ch.id,ch.name)))

func _pilgrim_description(ch: Dictionary) -> String:
	var desc := {
		"pilgrim":["Steady, no tradeoffs.","Без крайностей."],
		"warden":["Endure the crowd.","Выдержи натиск."],
		"emberbound":["Quick, but fragile.","Быстр, но хрупок."],
		"seer":["Slips past danger.","Избегает опасности."],
		"penitent":["Armour before vitality.","Броня вместо здоровья."],
		"nomad":["Make distance your shield.","Дистанция — твой щит."],
		"thorn":["Sturdy, deliberate steps.","Силен, но медлителен."],
		"fateweaver":["Gather riches at a cost.","Богатство за цену."],
		"moonward":["Shield and evade, slowly.","Щит и уклонение ценой скорости."],
		"ash_courier":["Fast offerings, fragile flesh.","Быстрые подношения ценой здоровья."],
		"starbound":["Riches and evasion, little vitality.","Богатство и уклонение ценой здоровья."]}
	var pair: Array = desc.get(ch.id,[ch.desc,ch.desc])
	return Ui.lang(pair[0],pair[1])

func _pilgrim_card(ch: Dictionary) -> void:
	var b := Ui.button(cards,"CharCard_"+ch.id,"",_choose.bind(ch.id))
	var locked:bool=not game.character_unlocked(ch.id)
	b.disabled=locked
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(220 if not Ui.large else 420,105 if not Ui.large else 157)
	var inside := _card_content(b,5)
	var row := Ui.row(inside,9)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var path: String = "res://assets/sprites/player_"+String(ch.get("art",ch.id))+".png"
	var portrait: Texture2D = load(path) if ResourceLoader.exists(path) else PORTRAIT
	Ui.icon(row,portrait,50 if not Ui.large else 64).modulate=Color(ch.tint,0.48) if locked else ch.tint
	var title := Ui.column(row,1)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Ui.label(title,_pilgrim_name(ch),18,Ui.PALE,true)
	Ui.label(title,_pilgrim_description(ch),12,Ui.MUTED,true)
	var stat := Ui.label(inside,Ui.modifiers(ch.mods).replace(Ui.word("materials"),Ui.lang("Offerings","Подношения")),13,Ui.MINT,true)
	b.tooltip_text = _pilgrim_name(ch)+". "+stat.text
	if ch.has("requires"):
		var realm:Dictionary=game.Campaign.get_map(ch.requires)
		var condition:=Ui.lang("LOCKED · Clear %s on Normal","ЗАКРЫТО · Пройди %s на обычном")%_realm_name(realm)
		if locked: Ui.label(inside,condition,12,Ui.WARN,true)
		else: Ui.label(inside,Ui.lang("UNLOCKED","ОТКРЫТО"),12,Ui.MINT,true)
		if locked: b.tooltip_text+=" · "+condition
	if "accessibility_name" in b: b.accessibility_name=b.tooltip_text
	inside.minimum_size_changed.connect(_fit_campaign_card.bind(b,inside,b.custom_minimum_size.y))
	_fit_campaign_card(b,inside,b.custom_minimum_size.y)

func _choose_realm(id: String) -> void:
	if not game.select_campaign_map(id): return
	_mark_campaign_choices()
	host.selection_sound()

func _choose_difficulty(mode:String) -> void:
	if not game.select_campaign_difficulty(mode): return
	_mark_campaign_choices()
	host.selection_sound()

func _mark_campaign_choices() -> void:
	for b in map_cards.get_children():
		var same: bool = String(b.name).trim_prefix("MapCard_")==game.selected_map
		Ui.decor(b,"selected" if same else "normal")
		if same: b.add_theme_stylebox_override("normal",Ui.box(Color("302b39"),Ui.GOLD,12,8,2))
	for b in cards.get_children():
		var same: bool = String(b.name).trim_prefix("CharCard_")==game.selected_character
		Ui.decor(b,"selected" if same else "normal")
		if same: b.add_theme_stylebox_override("normal",Ui.box(Color("203a3c"),Ui.MINT,12,8,2))
	var realm: Dictionary = game.Campaign.get_map(game.selected_map)
	var role: Dictionary = game.get_selected_character()
	var hard:bool=game.selected_difficulty=="hard"
	difficulty_hard.disabled=not game.hard_unlocked(game.selected_map)
	difficulty_hard.text=Ui.lang("Hard · locked","Сложный · закрыт") if difficulty_hard.disabled else Ui.lang("Hard","Сложный")
	Ui.decor(difficulty_normal,"normal" if hard else "selected",15)
	Ui.decor(difficulty_hard,"selected" if hard else "normal",15)
	difficulty_hint.text=Ui.lang("Clear this realm on Normal to unlock its Hard vigil.","Пройди этот мир на обычном, чтобы открыть сложное бдение.") if difficulty_hard.disabled else Ui.lang("Hard is optional. Its victories are tracked separately.","Сложный режим необязателен. Победы учитываются отдельно.")
	run_summary.text=Ui.lang("Your vigil: ","Твоё бдение: ")+_pilgrim_name(role)+"  ·  "+_realm_name(realm)+"  ·  "+(Ui.lang("Hard","Сложный") if hard else Ui.lang("Normal","Обычный"))+Ui.lang("  ·  first prayer free","  ·  первая молитва бесплатна")
	start.text=Ui.lang("Begin vigil","Начать бдение")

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
	if game.fidelity_mode:
		if not game.select_campaign_character(id): return
	else: game.selected_character = id
	_mark_choice()
	host.selection_sound()

func _mark_choice() -> void:
	if game.fidelity_mode:
		_mark_campaign_choices()
		return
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
		if game.fidelity_mode and not pause: b.text=Ui.lang("Return to realms","Вернуться к мирам")
		if game.fidelity_mode:
			var note:=v.get_node_or_null("CampaignSummary") as Label
			if note==null:
				note=Ui.label(v,"",18,Ui.MUTED,true)
				note.name="CampaignSummary"
				note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				v.move_child(note,b.get_index())
			Ui.typeface(note,17,Ui.MUTED,true)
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
			stats.get_node(key+"Lbl").text = Ui.lang("Offerings","Подношения") if game.fidelity_mode and key=="Mats" else Ui.word({"Kills":"kills","Dmg":"damage","Mats":"materials","Lvl":"level"}[key])
			Ui.typeface(stats.get_node(key+"Lbl"),18,Ui.MUTED)
			Ui.typeface(stats.get_node(key+"Val"),18,Ui.PALE)

func _language() -> void:
	Ui.language = "ru" if Ui.language=="en" else "en"
	refresh()
	if options.visible: show_options()
	else: Ui.focus(header.get_node("Language"))

func _key_ids() -> Array:
	return KEYS+ ["interact_world"] if game.fidelity_mode else KEYS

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
	for action in _key_ids():
		var label := Ui.lang("Interact","Действие") if action=="interact_world" else Ui.word(action)
		var l := Ui.label(grid,label,16)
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
				_key_ids().any(func(id):return id!=changing and event.is_action(id)) or \
				(game.fidelity_mode and code>=KEY_1 and code<=KEY_6)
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
