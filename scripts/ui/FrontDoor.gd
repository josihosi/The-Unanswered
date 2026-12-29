extends RefCounted
const Ui := preload("res://scripts/ui/Ui.gd")
const Sigil := preload("res://scripts/ui/Eclipse.gd")
const TitleComposition:=preload("res://scripts/ui/TitleComposition.gd")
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
var chronicle_discoveries:Label
var progress_notice:Label
var difficulty_heading:Label
var realm_page:VBoxContainer
var pilgrim_page:VBoxContainer
var campaign_page:="home"
var home_page:Control
var home_actions:VBoxContainer
var title_art:Control
var chronicle_page:VBoxContainer
var back_to_home:Button
var back_from_chronicle:Button
var home_return_focus:="BeginCampaign"
var choose_pilgrim:Button
var back_to_realms:Button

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
	if game.fidelity_mode:
		_home_layout()
		_campaign_layout(col)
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
func _home_layout()->void:
	home_page=Control.new()
	home_page.name="HomePage"
	host.title_screen.add_child(home_page)
	home_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.title_screen.move_child(home_page,0)
	title_art=TitleComposition.new()
	home_page.add_child(title_art)
	title_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_actions=Ui.column(home_page,9)
	home_actions.anchor_left=0.075
	home_actions.anchor_right=0.43
	home_actions.anchor_top=0.065
	home_actions.anchor_bottom=0.935
	home_actions.alignment=BoxContainer.ALIGNMENT_CENTER

func _home_refresh()->void:
	Ui.clear(home_actions)
	var name_label:=Ui.label(home_actions,"THE\nUNANSWERED",48 if not Ui.large else 34,Ui.PALE)
	name_label.name="TitleWordmark"
	name_label.add_theme_constant_override("outline_size",3)
	name_label.add_theme_color_override("font_outline_color",Ui.VOID)
	var space:=Control.new();space.custom_minimum_size.y=17;home_actions.add_child(space)
	var begin:=Ui.button(home_actions,"BeginCampaign",Ui.lang("Begin","Начать"),_begin_campaign.bind(false),"gold",21)
	var journal:=Ui.button(home_actions,"OpenChronicle",Ui.lang("Chronicle","Летопись"),_show_chronicle_page,"normal",18)
	var settings:=Ui.button(home_actions,"OpenOptions",Ui.lang("Options","Настройки"),show_options,"normal",18)
	var quit:=Ui.button(home_actions,"QuitGame",Ui.lang("Quit","Выйти"),host.request_exit.bind("quit"),"quiet",18)
	for b in [begin,journal,settings,quit]:b.custom_minimum_size.y=Ui.font(42)
	var practice:=Ui.button(home_actions,"OfflinePractice",Ui.lang("Offline practice","Учебный режим"),_begin_campaign.bind(true),"quiet",14)
	practice.tooltip_text=Ui.lang("Curated prayers only. No provider requests.","Готовые молитвы без запросов к провайдеру.")
	title_art.set_reduced_motion(game.reduced_motion)

func _begin_campaign(practice:bool)->void:
	if not game.select_offline_practice(practice):return
	_show_realm_page()

func _campaign_layout(col: VBoxContainer) -> void:
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.get_node("CharLabel").hide()
	col.get_node("Controls").hide()
	connection.hide()
	scroll.remove_child(cards)
	var body := Ui.column(scroll,12)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	realm_page=Ui.column(body,14)
	realm_page.name="RealmPage"
	realm_page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	realm_page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	map_heading=Ui.label(realm_page,"",19,Ui.PALE)
	map_cards=GridContainer.new()
	map_cards.name="RealmCards"
	map_cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map_cards.size_flags_vertical=Control.SIZE_EXPAND_FILL
	realm_page.add_child(map_cards)
	chronicle_discoveries=Ui.label(realm_page,"",13,Ui.MUTED,true)
	chronicle_discoveries.name="ChronicleDiscoveries"
	chronicle_discoveries.hide()
	progress_notice=Ui.label(realm_page,"",13,Ui.WARN,true)
	progress_notice.name="ProgressNotice"
	progress_notice.hide()
	var modes:=Ui.row(realm_page,10)
	difficulty_heading=Ui.label(modes,"",16,Ui.PALE)
	difficulty_normal=Ui.button(modes,"NormalMode",Ui.lang("Normal","Обычный"),_choose_difficulty.bind("normal"),"selected",16)
	difficulty_hard=Ui.button(modes,"HardMode",Ui.lang("Hard","Сложный"),_choose_difficulty.bind("hard"),"normal",16)
	difficulty_hint=Ui.label(realm_page,"",14,Ui.MUTED,true)
	pilgrim_page=Ui.column(body,12)
	pilgrim_page.name="PilgrimPage"
	pilgrim_page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	role_heading=Ui.label(pilgrim_page,"",19,Ui.PALE)
	pilgrim_page.add_child(cards)
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	chronicle_page=Ui.column(body,14)
	chronicle_page.name="ChroniclePage"
	chronicle_page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	chronicle_page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	run_summary=Ui.label(col,"",15,Ui.MUTED,true)
	run_summary.name="RunSummary"
	run_summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	col.move_child(run_summary,start.get_index())
	choose_pilgrim=Ui.button(col,"ChoosePilgrim","",_show_pilgrim_page,"gold",19)
	col.move_child(choose_pilgrim,start.get_index())
	back_to_realms=Ui.button(col,"BackToRealms","",_show_realm_page,"normal",16)
	back_to_realms.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	col.move_child(back_to_realms,start.get_index()+1)
	back_to_home=Ui.button(col,"BackToHome","",_show_home_page,"quiet",16)
	back_to_home.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	back_from_chronicle=Ui.button(col,"BackFromChronicle","",_show_home_page,"gold",16)
	back_from_chronicle.size_flags_horizontal=Control.SIZE_SHRINK_CENTER

func _campaign_refresh() -> void:
	_home_refresh()
	Ui.surface(panel,Ui.BG,24)
	Ui.clear(header)
	var signet:=Sigil.new()
	signet.custom_minimum_size=Vector2(60,56)
	header.add_child(signet)
	var main_title:=Ui.label(header,"The Unanswered",24,Ui.GOLD)
	main_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main_title.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var settings:=Ui.button(header,"Settings",Ui.word("settings"),show_options,"quiet",14)
	settings.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	map_cards.columns=2 if Ui.large else 3
	cards.columns=2 if Ui.large else 4
	for grid in [map_cards,cards]:
		for key in ["h_separation","v_separation"]: grid.add_theme_constant_override(key,12)
	Ui.typeface(map_heading,19,Ui.PALE)
	map_heading.text=Ui.lang("Choose realm","Выбери мир")
	Ui.typeface(role_heading,19,Ui.PALE)
	role_heading.text=Ui.lang("Choose pilgrim","Выбери паломника")
	game.validate_campaign_selection()
	Ui.clear(map_cards)
	for realm in game.Campaign.MAPS: _realm_card(realm)
	var observed:=PackedStringArray()
	for id in game.chronicle.discoveries:observed.append(_phenomenon_name(id))
	Ui.typeface(chronicle_discoveries,13,Ui.LAVENDER,true)
	chronicle_discoveries.text=Ui.lang("Discovered · ","Открыто · ")+" · ".join(observed)
	chronicle_discoveries.hide()
	_rebuild_chronicle(observed)
	Ui.typeface(progress_notice,13,Ui.WARN,true)
	progress_notice.text="\n".join(PackedStringArray([game.campaign_progress_warning,_settings_warning()].filter(func(line):return not line.is_empty())))
	progress_notice.visible=not progress_notice.text.is_empty()
	Ui.clear(cards)
	for ch in game.character_roster(): _pilgrim_card(ch)
	Ui.typeface(difficulty_heading,16,Ui.PALE)
	difficulty_heading.text=Ui.lang("Difficulty","Сложность")
	Ui.typeface(difficulty_hint,14,Ui.MUTED,true)
	Ui.typeface(run_summary,15,Ui.MUTED,true)
	choose_pilgrim.text=Ui.lang("Choose pilgrim","Выбрать паломника")
	back_to_realms.text=Ui.lang("Back to realms","К мирам")
	back_to_home.text=Ui.lang("Back","Назад")
	back_from_chronicle.text=Ui.lang("Back","Назад")
	Ui.decor(choose_pilgrim,"gold",19)
	Ui.decor(back_to_realms,"normal",16)
	Ui.decor(start,"gold",19)
	_apply_campaign_page()
	_mark_campaign_choices()
	_overlays()
	host.hud.localize()
	if host.title_screen.visible and not options.visible: _focus_campaign_page()

func _rebuild_chronicle(observed:PackedStringArray)->void:
	Ui.clear(chronicle_page)
	Ui.label(chronicle_page,Ui.lang("Chronicle","Летопись"),25,Ui.PALE)
	for realm in game.Campaign.MAPS:
		var entry:=PanelContainer.new();chronicle_page.add_child(entry);Ui.surface(entry,Ui.TILE,14)
		var row:=Ui.row(entry,15)
		var glyph:=RealmGlyph.new();glyph.realm=realm;glyph.custom_minimum_size=Vector2(70,65);row.add_child(glyph)
		var details:=Ui.column(row,3);details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Ui.label(details,_realm_name(realm),18,Ui.PALE)
		var record:=_realm_chronicle(realm.id)
		Ui.label(details,record if not record.is_empty() else Ui.lang("Not yet recorded","Ещё не записано"),15,Ui.MUTED,true)
	if not observed.is_empty():Ui.label(chronicle_page," · ".join(observed),16,Ui.LAVENDER,true)

func _apply_campaign_page() -> void:
	var choosing_realm:=campaign_page=="realm"
	var choosing_pilgrim:=campaign_page=="pilgrim"
	var reading:=campaign_page=="chronicle"
	home_page.visible=campaign_page=="home" and not options.visible
	panel.visible=campaign_page!="home" and not options.visible
	title_art.set_animation_active(home_page.visible and host.title_screen.visible)
	realm_page.visible=choosing_realm
	pilgrim_page.visible=choosing_pilgrim
	chronicle_page.visible=reading
	choose_pilgrim.visible=choosing_realm
	start.visible=choosing_pilgrim
	back_to_realms.visible=choosing_pilgrim
	back_to_home.visible=choosing_realm
	back_from_chronicle.visible=reading
	run_summary.visible=choosing_realm or choosing_pilgrim
	scroll.scroll_vertical=0

func _focus_campaign_page() -> void:
	if campaign_page=="home":Ui.focus(home_actions.get_node(home_return_focus));return
	if campaign_page=="chronicle":Ui.focus(back_from_chronicle);return
	var grid:GridContainer=map_cards if campaign_page=="realm" else cards
	var id:String=("MapCard_"+game.selected_map) if campaign_page=="realm" else ("CharCard_"+game.selected_character)
	var target:=grid.get_node_or_null(id) as Button
	if target!=null and not target.disabled:Ui.focus(target)
	else:Ui.focus(choose_pilgrim if campaign_page=="realm" else start)

func _show_home_page()->void:
	home_return_focus="OpenChronicle" if campaign_page=="chronicle" else "BeginCampaign"
	campaign_page="home"
	_apply_campaign_page()
	_focus_campaign_page()

func _show_chronicle_page()->void:
	campaign_page="chronicle"
	_apply_campaign_page()
	_focus_campaign_page()

func _show_pilgrim_page() -> void:
	if campaign_page!="realm" or not game.map_unlocked(game.selected_map):return
	campaign_page="pilgrim"
	_apply_campaign_page()
	_mark_campaign_choices()
	_focus_campaign_page()

func _show_realm_page() -> void:
	campaign_page="realm"
	_apply_campaign_page()
	_mark_campaign_choices()
	_focus_campaign_page()

func title_visibility(showing:bool)->void:
	if not game.fidelity_mode or title_art==null:return
	title_art.set_animation_active(showing and campaign_page=="home" and not options.visible)
	if showing and not options.visible:_focus_campaign_page()

func _realm_name(realm: Dictionary) -> String:
	var ru := {"cloister":"Лунная обитель","foundry":"Пепельная кузница","observatory":"Обсерватория затмения"}
	return Ui.lang(realm.name,String(ru.get(realm.id,realm.name)))

func _realm_description(realm: Dictionary) -> String:
	var descriptions:={"cloister":Ui.lang("Hold moonwells · uncover the reliquary","Удерживай колодцы · найди реликвию"),"foundry":Ui.lang("Quench furnaces · uncover the seal","Охлади печи · найди печать"),"observatory":Ui.lang("Follow the moving star · recover its relic","Следуй за звездой · найди реликвию")}
	return descriptions.get(realm.id,realm.desc)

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
	b.custom_minimum_size = Vector2(300 if not Ui.large else 410,330 if not Ui.large else 222)
	b.size_flags_vertical=Control.SIZE_EXPAND_FILL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = locked
	var inside := _card_content(b,5)
	var row := Ui.column(inside,8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := RealmGlyph.new()
	image.realm=realm
	image.custom_minimum_size = Vector2(0,164) if not Ui.large else Vector2(0,100)
	row.add_child(image)
	var text := Ui.column(row,1)
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Ui.label(text,_realm_name(realm),19,Ui.MUTED if locked else Ui.PALE,true)
	var difficulty := {"cloister":Ui.lang("I · Initiate","I · Послушник"),"foundry":Ui.lang("II · Trial","II · Испытание"),"observatory":Ui.lang("III · Ascendant","III · Восхождение")}
	var status := Ui.lang("Locked","Закрыто") if locked else (Ui.lang("Hard cleared","Сложный пройден") if hard_cleared else (Ui.lang("Normal cleared","Обычный пройден") if cleared else String(difficulty.get(realm.id,realm.difficulty))))
	Ui.label(text,status,12,Ui.WARN if locked else (Ui.MINT if cleared else Ui.GOLD),true)
	var desc := Ui.label(inside,_realm_description(realm),13,Ui.MUTED,true)
	if locked: desc.text=Ui.lang("Clear Moonwell Cloister and Cinder Foundry on Normal.","Пройди Лунную обитель и Пепельную кузницу на обычном.")
	var record_text:=_realm_chronicle(realm.id)
	if not locked and not record_text.is_empty():
		var record:=Ui.label(inside,record_text,12,Ui.LAVENDER,true)
		record.name="Chronicle_"+realm.id
	b.tooltip_text = _realm_name(realm)+" — "+status+". "+desc.text
	if not record_text.is_empty():b.tooltip_text+=" · "+record_text
	if "accessibility_name" in b: b.accessibility_name = b.tooltip_text
	inside.minimum_size_changed.connect(_fit_campaign_card.bind(b,inside,b.custom_minimum_size.y))
	_fit_campaign_card(b,inside,b.custom_minimum_size.y)

func _realm_chronicle(id:String)->String:
	var normal:Dictionary=game.Chronicle.record_for(game.chronicle,id,"normal")
	var hard:Dictionary=game.Chronicle.record_for(game.chronicle,id,"hard")
	var parts:=PackedStringArray()
	if normal.best_trials>0:parts.append(Ui.lang("N %d/20","О %d/20")%normal.best_trials)
	if hard.best_trials>0:parts.append(Ui.lang("H %d/20","С %d/20")%hard.best_trials)
	if normal.relic or hard.relic:parts.append(Ui.lang("Relic","Реликвия"))
	if normal.vigil or hard.vigil:parts.append(Ui.lang("Vigil","Бдение"))
	var roles:Array=normal.clear_roles.duplicate()
	for role in hard.clear_roles:
		if role not in roles:roles.append(role)
	if not roles.is_empty():parts.append(Ui.lang("%d pilgrim clears","Паломников: %d")%roles.size())
	return " · ".join(parts)

func _phenomenon_name(id:String)->String:
	match id:
		"moon_ferry":return Ui.lang("Moon Ferry","Лунная переправа")
		"last_address":return Ui.lang("Last Address","Последний приют")
	return ""

func show_chronicle_marks(screen:CanvasLayer)->void:
	var note:Label=screen.find_child("ChronicleMarks",true,false)
	if note==null:return
	var parts:=PackedStringArray()
	for mark in game.last_chronicle_marks:
		match String(mark.kind):
			"best_trials":
				if game.game_state!="win":parts.append(Ui.lang("New best %d/20","Новый рекорд %d/20")%mark.trials)
			"clear":parts.append(Ui.lang("Realm recorded","Мир в летописи"))
			"pilgrim_clear":parts.append(Ui.lang("Pilgrim mastery","Паломник освоен"))
			"relic":parts.append(Ui.lang("New relic","Новая реликвия"))
			"vigil":parts.append(Ui.lang("Daring vigil recorded","Бдение в летописи"))
			"phenomenon":parts.append(Ui.lang("Discovery: ","Открытие: ")+_phenomenon_name(mark.id))
	if game.last_chronicle_save_failed:parts.append(Ui.lang("Progress could not be saved","Прогресс не сохранён"))
	note.text=" · ".join(parts)
	note.visible=not parts.is_empty()

func _pilgrim_name(ch: Dictionary) -> String:
	var ru := {"pilgrim":"Паломник","warden":"Страж","emberbound":"Искра","seer":"Провидец","penitent":"Кающийся","nomad":"Кочевник","thorn":"Терновник","fateweaver":"Прядущий судьбу","moonward":"Лунный хранитель","ash_courier":"Пепельный гонец","starbound":"Звёздный странник"}
	return Ui.lang(ch.name,String(ru.get(ch.id,ch.name)))

func _pilgrim_card(ch: Dictionary) -> void:
	var b := Ui.button(cards,"CharCard_"+ch.id,"",_choose.bind(ch.id))
	var locked:bool=not game.character_unlocked(ch.id)
	b.disabled=locked
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(220 if not Ui.large else 420,90 if not Ui.large else 135)
	var inside := _card_content(b,5)
	var row := Ui.row(inside,9)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var path: String = "res://assets/sprites/player_"+String(ch.get("art",ch.id))+".png"
	var portrait: Texture2D = load(path) if ResourceLoader.exists(path) else PORTRAIT
	Ui.icon(row,portrait,50 if not Ui.large else 64).modulate=Color(ch.tint,0.48) if locked else ch.tint
	var title := Ui.column(row,1)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Ui.label(title,_pilgrim_name(ch),18,Ui.MUTED if locked else Ui.PALE,true)
	var stat := Ui.label(title,Ui.modifiers(ch.mods).replace(Ui.word("materials"),Ui.lang("Offerings","Подношения")),14,Ui.MUTED if locked else Ui.MINT,true)
	b.tooltip_text = _pilgrim_name(ch)+". "+stat.text
	if ch.has("requires"):
		var realm:Dictionary=game.Campaign.get_map(ch.requires)
		var condition:=Ui.lang("Clear %s on Normal","Пройди %s на обычном")%_realm_name(realm)
		if locked: Ui.label(inside,condition,12,Ui.WARN,true)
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
		if same: b.add_theme_stylebox_override("normal",Ui.box(Ui.TILE,Ui.GOLD,12,8,2))
	for b in cards.get_children():
		var same: bool = String(b.name).trim_prefix("CharCard_")==game.selected_character
		Ui.decor(b,"selected" if same else "normal")
		if same: b.add_theme_stylebox_override("normal",Ui.box(Ui.TILE,Ui.GOLD,12,8,2))
	var realm: Dictionary = game.Campaign.get_map(game.selected_map)
	var role: Dictionary = game.get_selected_character()
	var hard:bool=game.selected_difficulty=="hard"
	difficulty_hard.disabled=not game.hard_unlocked(game.selected_map)
	difficulty_normal.text=Ui.lang("Normal","Обычный")
	difficulty_hard.text=Ui.lang("Hard · locked","Сложный · закрыт") if difficulty_hard.disabled else Ui.lang("Hard","Сложный")
	Ui.decor(difficulty_normal,"normal" if hard else "selected",16)
	Ui.decor(difficulty_hard,"selected" if hard else "normal",16)
	difficulty_hint.visible=difficulty_hard.disabled
	difficulty_hint.text=Ui.lang("Clear this realm on Normal to unlock Hard.","Пройди этот мир на обычном, чтобы открыть сложный.")
	var mode_name:=Ui.lang("Hard","Сложный") if hard else Ui.lang("Normal","Обычный")
	run_summary.text=_realm_name(realm)+" · "+mode_name
	if game.selected_offline_practice:run_summary.text+=" · "+Ui.lang("Offline practice","Учебный режим")
	if campaign_page=="pilgrim": run_summary.text+=" · "+_pilgrim_name(role)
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
		v.add_theme_constant_override("separation",12 if game.fidelity_mode else 18)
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
			Ui.typeface(note,16,Ui.MUTED,true)
			v.move_child(note,1)
		Ui.decor(b,"gold",20)
		b.custom_minimum_size.x = 320
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if pause:
			v.get_node("Hint").visible=not game.fidelity_mode
			v.get_node("Hint").text = "Esc    "+Ui.word("resume")
			b.tooltip_text="Esc"
			Ui.typeface(v.get_node("Hint"),16,Ui.MUTED)
			if game.fidelity_mode:
				var exits:=v.get_node_or_null("PauseExits") as HBoxContainer
				if exits==null:
					exits=Ui.row(v,12)
					exits.name="PauseExits"
					exits.alignment=BoxContainer.ALIGNMENT_CENTER
					Ui.button(exits,"ReturnRealms","",host.request_exit.bind("realms"),"quiet",16)
					Ui.button(exits,"ExitGame","",host.request_exit.bind("quit"),"quiet",16)
				var home:Button=exits.get_node("ReturnRealms")
				var quit:Button=exits.get_node("ExitGame")
				home.text=Ui.lang("Return to realms","Вернуться к мирам")
				quit.text=Ui.lang("Exit game","Выйти из игры")
				Ui.decor(home,"quiet",16)
				Ui.decor(quit,"quiet",16)
			continue
		if game.fidelity_mode:
			var journal:=v.get_node_or_null("ChronicleMarks") as Label
			if journal==null:
				journal=Ui.label(v,"",14,Ui.LAVENDER,true)
				journal.name="ChronicleMarks"
				journal.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				journal.hide()
			Ui.typeface(journal,14,Ui.LAVENDER,true)
			v.move_child(journal,b.get_index())
		if win:
			var unlock:Label=v.get_node("Sub")
			unlock.text = Ui.word("victory") if not game.fidelity_mode else ""
			unlock.visible=not game.fidelity_mode
			Ui.typeface(unlock,16 if game.fidelity_mode else 20,Ui.MINT,true)
			if game.fidelity_mode:v.move_child(unlock,b.get_index()-1)
		else:
			v.get_node("WaveLabel").visible=not game.fidelity_mode
			Ui.typeface(v.get_node("WaveLabel"),20,Ui.MINT)
		var stats: GridContainer = v.get_node("Stats")
		stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stats.add_theme_constant_override("h_separation",64 if game.fidelity_mode else 90)
		stats.add_theme_constant_override("v_separation",4)
		var keys:=["Kills","Dmg","Mats","Lvl"]
		var captions:={"Kills":Ui.word("kills"),"Dmg":Ui.word("damage"),"Mats":Ui.word("materials"),"Lvl":Ui.word("level")}
		if game.fidelity_mode:
			keys=["Trials","Kills","Dmg","Mats","Lvl","Prayers","Shrines","Secret"]
			captions.merge({"Trials":"Trials cleared","Mats":"Offerings left","Prayers":"Prayers bound","Shrines":"Shrines","Secret":"Hidden relic"},true)
			for i in keys.size():
				var key:String=keys[i]
				if not stats.has_node(key+"Lbl"):
					var caption:=Ui.label(stats,"",16,Ui.MUTED)
					caption.name=key+"Lbl"
					var value:=Ui.label(stats,"",16,Ui.PALE)
					value.name=key+"Val"
				stats.move_child(stats.get_node(key+"Lbl"),i*2)
				stats.move_child(stats.get_node(key+"Val"),i*2+1)
		for key in keys:
			if not stats.has_node(key+"Lbl"): continue
			stats.get_node(key+"Lbl").text = captions[key]
			Ui.typeface(stats.get_node(key+"Lbl"),16 if game.fidelity_mode else 18,Ui.MUTED)
			Ui.typeface(stats.get_node(key+"Val"),18,Ui.PALE)

func _settings_warning()->String:
	if not game.fidelity_mode or host.player_settings==null:return ""
	return String(host.player_settings.last_result.get("warning",""))

func _persist_settings()->void:
	if not game.fidelity_mode or host.player_settings==null:return
	host.player_settings.set_flags(Ui.muted,Ui.large,game.reduced_motion)
	host.player_settings.set_language(Ui.language)
	host.player_settings.save_profile()

func _language() -> void:
	Ui.language = "ru" if Ui.language=="en" else "en"
	_persist_settings()
	refresh()
	if options.visible: show_options()
	else:
		if game.fidelity_mode:_focus_campaign_page()
		else:Ui.focus(header.get_node("Language"))

func _key_ids() -> Array:
	if game.fidelity_mode and not game.selected_offline_practice:return KEYS.slice(0,4)+["interact_world"]
	return KEYS+["interact_world"] if game.fidelity_mode else KEYS

func show_options() -> void:
	panel.hide()
	if game.fidelity_mode:home_page.hide();title_art.set_animation_active(false)
	Ui.clear(options)
	options.show()
	Ui.surface(options,Ui.BG,24)
	var v := Ui.column(options,10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.custom_minimum_size.x = 950
	Ui.label(v,Ui.word("settings"),29,Ui.GOLD)
	var warning:=_settings_warning()
	if not warning.is_empty():Ui.label(v,warning,13,Ui.WARN,true)
	var strip := GridContainer.new()
	strip.columns=3 if game.fidelity_mode else 4
	strip.add_theme_constant_override("h_separation",9)
	strip.add_theme_constant_override("v_separation",8)
	v.add_child(strip)
	var items := [
		["Language","EN  /  RU",_language],["Text",Ui.word("type")+"   "+("150%" if Ui.large else "100%"),_large],
		["Volume",Ui.word("volume")+"   "+Ui.word("off" if Ui.muted else "on"),_mute],
		["Motion",Ui.word("motion")+"   "+Ui.word("on" if game.reduced_motion else "off"),_motion]]
	if game.fidelity_mode and host.player_settings!=null:
		var display:String=Ui.lang("Borderless","Без рамки") if host.player_settings.values.display_mode=="borderless" else Ui.lang("Windowed","Оконный")
		items.append(["Display",display,_display])
	for item in items:
		var b := Ui.button(strip,item[0],item[1],item[2],"normal",15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(v,Ui.word("remap"),16,Ui.MUTED)
	var grid := GridContainer.new()
	grid.columns = 4 if game.fidelity_mode else 2
	grid.add_theme_constant_override("v_separation",8)
	grid.add_theme_constant_override("h_separation",16 if game.fidelity_mode else 56)
	v.add_child(grid)
	for action in _key_ids():
		var label := Ui.lang("Interact","Действие") if action=="interact_world" else Ui.word(action)
		var l := Ui.label(grid,label,16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var choose := Ui.button(grid,action,Ui.word("key") if changing==action else Ui.action(action),_rebind.bind(action),"normal",16)
		choose.custom_minimum_size.x = 125 if game.fidelity_mode else 300
	var back := Ui.button(v,"Return",Ui.word("back")+"   Esc",hide_options,"gold",17)
	var focus := options.find_child(focus_id,true,false) as Button if focus_id!="" else null
	if focus == null: focus = back
	Ui.focus(focus)

func _display()->void:
	if not game.fidelity_mode or host.player_settings==null:return
	var mode:String="windowed" if host.player_settings.values.display_mode=="borderless" else "borderless"
	if host.player_settings.set_display_mode(mode):
		_persist_settings()
		host.apply_display_mode()
	focus_id="Display"
	show_options()

func _large() -> void:
	Ui.large = not Ui.large
	_persist_settings()
	focus_id = "Text"
	show_options()

func _mute() -> void:
	Ui.muted = not Ui.muted
	AudioBus.set_muted(Ui.muted)
	_persist_settings()
	focus_id = "Volume"
	show_options()

func _motion() -> void:
	game.reduced_motion = not game.reduced_motion
	if game.reduced_motion and game.fidelity_mode:host._update_shake(0.0)
	_persist_settings()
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
	if game.fidelity_mode and campaign_page=="home":home_return_focus="OpenOptions"
	refresh()

func input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.keycode==KEY_F2 and not options.visible:
		show_options()
		return true
	if not options.visible:
		if game.fidelity_mode and event.keycode==KEY_ESCAPE:
			if campaign_page=="pilgrim":_show_realm_page();return true
			if campaign_page in ["realm","chronicle"]:_show_home_page();return true
		return false
	if changing!="":
		if event.keycode!=KEY_ESCAPE:
			if game.fidelity_mode and host.player_settings!=null:
				if not host.player_settings.bind_event(changing,event):
					options.find_child(changing,true,false).text=Ui.word("key_used")
					return true
				host.player_settings.apply_bindings()
				_persist_settings()
			else:
				var code: int = event.physical_keycode if event.physical_keycode else event.keycode
				var conflict: bool = code in [KEY_CTRL,KEY_ALT,KEY_SHIFT,KEY_ENTER,KEY_TAB,KEY_F2,KEY_SPACE] or \
					_key_ids().any(func(id):return id!=changing and event.is_action(id))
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
