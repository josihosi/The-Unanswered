## Purchases and prayer share one visit but never consume each other's currency.
extends CanvasLayer

signal leave_visit_pressed
signal continue_pressed

@onready var wave_label:   Label         = $Panel/VBox/WaveLabel
@onready var mats_label:   Label         = $Panel/VBox/MatsLabel
@onready var tab_weapon_btn: Button      = $Panel/VBox/Tabs/TabWeaponBtn
@onready var tab_body_btn: Button        = $Panel/VBox/Tabs/TabBodyBtn
@onready var tab_item_btn: Button        = $Panel/VBox/Tabs/TabItemBtn
@onready var weapon_section: ScrollContainer = $Panel/VBox/Content/WeaponSection
@onready var body_section: ScrollContainer = $Panel/VBox/Content/BodySection
@onready var item_section: ScrollContainer = $Panel/VBox/Content/ItemSection
@onready var slots_grid:        GridContainer = $Panel/VBox/Content/WeaponSection/WeaponVBox/SlotsGrid
@onready var slots_label:       Label         = $Panel/VBox/Content/WeaponSection/WeaponVBox/SlotsLabel
@onready var shop_weapons_grid: GridContainer = $Panel/VBox/Content/WeaponSection/WeaponVBox/ShopWeaponsGrid
@onready var body_grid:    GridContainer = $Panel/VBox/Content/BodySection/BodyGrid
@onready var item_grid:    GridContainer = $Panel/VBox/Content/ItemSection/ItemGrid
@onready var continue_btn: Button        = $Panel/VBox/Footer/ContinueBtn


const Ui := preload("res://scripts/ui/Ui.gd")
const Lines:=preload("res://scripts/prayer/DeityLines.gd")
const Art:=preload("res://scripts/spells/SpriteCompiler.gd")
const Icons:=preload("res://scripts/ui/PrayerIconStrip.gd")
const PRAYER := preload("res://scenes/PrayerPanel.tscn")
const Trial := preload("res://scripts/prayer/SpellTrial.gd")
var trial: Trial
const TABS := ["weapon","body","item","pray"]
const CAPTIONS := ["weapons","body","items","pray"]
const TINT := [Ui.PALE,Ui.MINT,Color("97caff"),Ui.LAVENDER]
var prayer
var deity: TextureRect
var portrait_gradient:Gradient
const VIOLET := Color("170f21")
var tab_prayer_btn: Button
var cancel_btn: Button
var hint: Label
var tabs := []
var sections := []
var _current_tab := "weapon"
var _item_pool: Array[Dictionary] = []
var _weapon_offers: Array[Dictionary] = []
var _sold := {}
var _generation := 0
var _gift_header:Label
var _visit_kind:="combined"
var _wallet_symbol:Control
func _separate()->bool:return _visit_kind in ["prayer","market"]

func _ready() -> void:
	Ui.surface($Panel,Ui.BG,22)
	$Panel/VBox.add_theme_constant_override("separation",12)
	$Panel/VBox/Tabs.add_theme_constant_override("separation",10)
	var heading := Ui.row($Panel/VBox,12)
	$Panel/VBox.move_child(heading,0)
	wave_label.reparent(heading)
	mats_label.reparent(heading)
	_wallet_symbol=Icons.crystal(heading,18)
	heading.move_child(_wallet_symbol,mats_label.get_index())
	_wallet_symbol.hide()
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	wave_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_prayer_btn = Ui.button($Panel/VBox/Tabs,"TabPrayerBtn","",_switch_tab.bind("pray"))
	tabs = [tab_weapon_btn,tab_body_btn,tab_item_btn,tab_prayer_btn]
	for b in tabs: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prayer = PRAYER.instantiate()
	$Panel/VBox/Content.add_child(prayer)
	_build_portrait()
	sections = [weapon_section,body_section,item_section,prayer]
	for s in sections:
		s.follow_focus = s!=prayer
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		s.hide()
	var row := $Panel/VBox/Footer
	row.add_theme_constant_override("separation",16)
	cancel_btn = Ui.button(row,"CancelBtn","",_cancel)
	row.move_child(cancel_btn,0)
	hint = Ui.label(row,"",14,Ui.MUTED,true)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.move_child(hint,1)
	prayer.attach_actions(row)
	for b in [cancel_btn,continue_btn]: b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prayer.session.changed.connect(_refresh_footer)
	prayer.session.focus_requested.connect(_focus)
	prayer.committed.connect(_changed)
	prayer.prompt_changed.connect(_refresh_footer)
	prayer.try_spell.connect(_try_spell)
	hide()

func _try_spell(id: String) -> void:
	if trial!=null or not visible or _current_tab!="pray" or not GameManager.visit_open or not prayer.session.showing_offer(): return
	var offer: Dictionary = prayer.session.current_offer()
	if offer.get("id","")!=id or prayer.session.book.settled or prayer.confirm_id!="": return
	trial = Trial.new()
	trial.name = "SpellTrial"
	add_child(trial)
	trial.dismissed.connect(_end_trial)
	$Panel.hide()
	deity.hide()
	trial.start(offer.spell,prayer.session.book.run_seed,GameManager.player_stats.speed,GameManager.reduced_motion)

func _end_trial(return_focus := true) -> void:
	if trial==null: return
	trial.stop()
	trial.hide()
	trial.queue_free()
	trial = null
	$Panel.show()
	deity.visible = _current_tab=="pray"
	if return_focus:
		var button = prayer.audience.find_child("TrySpell",true,false)
		if button: Ui.focus(button)

func _build_portrait() -> void:
	deity = TextureRect.new()
	deity.name = "Deity"
	deity.texture = preload("res://assets/ui/deity.png")
	deity.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	deity.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	deity.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	deity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deity.anchor_bottom = 1.0
	add_child(deity)
	var fade := TextureRect.new()
	var wash := GradientTexture2D.new()
	portrait_gradient=Gradient.new()
	wash.gradient=portrait_gradient
	portrait_gradient.colors=PackedColorArray([Color(VIOLET,0.0),VIOLET])
	wash.width = 76
	wash.height = 1
	fade.texture = wash
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	fade.offset_left = -76
	deity.add_child(fade)

func _layout_visit(praying: bool) -> void:
	wave_label.get_parent().visible = not praying
	$Panel/VBox/Tabs.visible = not praying
	deity.visible = praying
	$Panel/VBox/Footer.add_theme_constant_override("separation",6 if praying else 16)
	if praying:
		var campaign:=GameManager.book.loadout_mode
		var pad := (20 if Ui.large else 28) if campaign else (24 if Ui.large else 40)
		deity.offset_right = (320 if Ui.large else 400) if campaign else (426 if Ui.large else 540)
		var ink:=Ui.BG if campaign else VIOLET
		portrait_gradient.colors=PackedColorArray([Color(ink,0.0),ink])
		var surface := Ui.box(ink,Color.TRANSPARENT,pad,0,0)
		surface.content_margin_left += deity.offset_right
		surface.content_margin_bottom = 16
		$Panel.add_theme_stylebox_override("panel",surface)
	else:
		Ui.surface($Panel,Ui.BG,22)

func open_shop(kind:="combined") -> void:
	if not GameManager.visit_open or prayer.session.phase!="closed": return
	_generation += 1
	_visit_kind=kind
	_wallet_symbol.visible=_separate()
	show()
	wave_label.text = "Before first trial" if GameManager.book.loadout_mode and GameManager.wave==0 else Ui.word("cleared") % GameManager.wave
	if GameManager.book.loadout_mode:
		wave_label.text=Ui.lang("Market","Обмен") if _visit_kind=="market" else "Next · %s"%GameManager.Campaign.phase(GameManager.wave+1)
	Ui.typeface(wave_label,23,Ui.GOLD)
	Ui.typeface(mats_label,17,Ui.MINT)
	Ui.typeface(hint,14,Ui.MUTED,true)
	Ui.decor(cancel_btn)
	Ui.decor(continue_btn,"gold",18)
	if GameManager.book.loadout_mode:
		cancel_btn.text="Market"
		continue_btn.text="Begin trial" if GameManager.wave==0 else "Next trial"
	else:
		cancel_btn.text = Ui.word("cancel")+"   Esc"
		continue_btn.text = Ui.word("next")+"   Ctrl+N"
	if GameManager.book.loadout_mode:
		_prepare_gift_market()
		_item_pool.assign(GameManager.campaign_gift_offers())
	else:
		var pool:=GameManager.SHOP_ITEMS.duplicate()
		pool.shuffle()
		_item_pool.assign(pool.slice(0,4))
	_sold.clear()
	if GameManager.book.loadout_mode: _weapon_offers.clear()
	else: _weapon_offers = GameManager.roll_shop_weapons(GameManager.WEAPONS_IN_SHOP)
	for grid in [slots_grid,shop_weapons_grid,body_grid,item_grid]:
		grid.columns = (2 if Ui.large else 3) if grid in [slots_grid,body_grid] else (2 if Ui.large else 4)
		for key in ["v_separation","h_separation"]: grid.add_theme_constant_override(key,10)
	if GameManager.book.loadout_mode: item_grid.columns=2 if Ui.large else 3
	weapon_section.get_node("WeaponVBox").add_theme_constant_override("separation",10)
	prayer.open()
	_refresh_market()
	for section in sections: section.scroll_vertical = 0
	_switch_tab("body" if _visit_kind=="market" else ("pray" if GameManager.book.loadout_mode or GameManager.wave==1 else "weapon"))

func close_shop() -> void:
	_generation += 1
	_end_trial(false)
	prayer.close()
	hide()
	_weapon_offers.clear()
	_item_pool.clear()
	_sold.clear()

func _refresh_market() -> void:
	mats_label.text = str(int(GameManager.player_stats.materials)) if _separate() else (Ui.lang("%d offerings","Подношения  %d") if GameManager.book.loadout_mode else Ui.word("wallet")) % int(GameManager.player_stats.materials)
	for grid in [body_grid,item_grid,slots_grid,shop_weapons_grid]: Ui.clear(grid)
	for upg in GameManager.BODY_UPGRADES:
		if not GameManager.book.loadout_mode or upg.id in ["max_hp","armor","speed","dodge"]: _training(upg)
	if GameManager.book.loadout_mode:
		_refresh_gift_header()
		for item in _item_pool: _gift(item)
	else:
		for item in _item_pool: _relic(item)
	if GameManager.book.loadout_mode:
		var b=GameManager.book
		var prayers:Array=b.all_spells()
		slots_label.text="Bound prayers · %d/6"%prayers.size()
		var next_heading:Label=slots_grid.get_parent().get_node("ShopWeaponsLabel")
		next_heading.hide()
		for i in 6:
			var card:=_card(slots_grid)
			if i<prayers.size():
				var spell:Dictionary=prayers[i].data
				var row:=Ui.row(card,8)
				Ui.icon(row,Art.atlas(spell.art[0]).idle[0].texture,42 if Ui.large else 34)
				var title_label:=Ui.label(row,"%d · %s"%[i+1,Lines.spell_name(spell)],17,Ui.PALE,true)
				title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				Ui.label(card,Lines.cadence(spell),14,Ui.MUTED,true)
				if i==b.selected_slot:Ui.label(card,"Selected",14,Ui.GOLD)
				else:
					var select:=Ui.button(card,"SelectPrayer","Select",_select_prayer.bind(i),"quiet",14)
					select.disabled=not prayer.session.can_select_loadout()
			else:Ui.label(card,"%d · Open slot"%(i+1),15,Ui.DIM)
		Ui.button(_card(shop_weapons_grid),"Altar",Ui.lang("Open altar · %d offerings","К алтарю · %d подношений")%b.binding_price(),_switch_tab.bind("pray"),"gold",16)
		return
	slots_label.text = Ui.word("slots") % [GameManager.player_weapons.size(),GameManager.MAX_WEAPON_SLOTS]
	var heading: Label = slots_grid.get_parent().get_node("ShopWeaponsLabel")
	heading.show()
	heading.text = Ui.word("offers")
	for l in [heading,slots_label]: Ui.typeface(l,16,Ui.MINT)
	for i in GameManager.MAX_WEAPON_SLOTS:
		if i<GameManager.player_weapons.size():
			_weapon(slots_grid,GameManager.player_weapons[i],i)
		else:
			var v := _card(slots_grid)
			var l := Ui.label(v,"+    "+Ui.word("empty"),15,Ui.DIM)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			v.custom_minimum_size.y = 70
	for offer in _weapon_offers: _weapon(shop_weapons_grid,offer,-1)

func _select_prayer(index:int) -> void:
	if prayer.session.select_loadout(index): _switch_tab("pray")

func _card(grid: GridContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	Ui.surface(panel,Ui.TILE,14)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(panel)
	return Ui.column(panel,6)

func _title(v: VBoxContainer, icon_path: String, title: String, tint: Color) -> void:
	var h := Ui.row(v)
	if ResourceLoader.exists(icon_path): Ui.icon(h,load(icon_path),42 if Ui.large else 34)
	var l := Ui.label(h,title,18,tint,true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _weapon(grid: GridContainer, w: Dictionary, index: int) -> void:
	var def := GameManager.get_weapon_def(w.def_id)
	var v := _card(grid)
	var tier: int = w.tier
	_title(v,def.icon,Ui.word(def.id)+"   "+GameManager.TIER_NAMES[tier-1],TINT[tier-1])
	var stats := GameManager.get_weapon_effective_stats(w)
	Ui.label(v,Ui.word("weapon_stats") % [stats.damage,stats.cooldown,stats.range],14,Ui.MUTED,true)
	if index>=0:
		var h := Ui.row(v)
		var merge := Ui.button(h,"Combine",Ui.word("combine") % (GameManager.TIER_NAMES[tier] if tier<4 else Ui.word("max")),
			_transaction.bind("combine",w,index,_generation),"normal",14)
		merge.disabled = not GameManager.can_combine(def.id,tier)
		merge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Ui.button(h,"Sell",Ui.word("sale") % GameManager.get_weapon_sell_price(w),_transaction.bind("sell",w,index,_generation),"normal",14)
	else:
		var full: bool = GameManager.player_weapons.size()>=GameManager.MAX_WEAPON_SLOTS
		_buy(v,Ui.word("full" if full else "buy"),w.cost,full,_transaction.bind("buy",w,-1,_generation))

func _training(def: Dictionary) -> void:
	var level := GameManager.get_body_upgrade_level(def.id)
	var v := _card(body_grid)
	_title(v,def.icon,Ui.word(def.id)+"   "+Ui.BODY[def.id],Ui.PALE)
	Ui.label(v,(Ui.word("lv") % level)+" / "+str(def.max_level),14,Ui.MUTED)
	if GameManager.fidelity_mode and def.id=="armor":
		Ui.label(v,Ui.lang("At least 22% of a hit remains before wards.","До щита остаётся не менее 22% урона."),12,Ui.MUTED,true)
	var full: bool = level>=def.max_level
	_buy(v,Ui.word("max" if full else "improve"),_price(def) if not full else 0,full,_transaction.bind("train",def,-1,_generation))

func _prepare_gift_market() -> void:
	if _gift_header==null:
		# Lazily wrap the existing grid only in campaign mode. The legacy
		# scene's ItemSection/ItemGrid path is unmodified when not in campaign.
		var page:=Ui.column(item_section,12)
		page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_gift_header=Ui.label(page,"",17,Ui.PALE,true)
		_gift_header.name="GiftChapter"
		item_grid.reparent(page)
		item_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Ui.typeface(_gift_header,17,Ui.PALE,true)

func _refresh_gift_header() -> void:
	if not is_instance_valid(_gift_header): return
	var chosen:=GameManager.campaign_gift_choice()
	_gift_header.text=Ui.lang("Chapter %d · One run-only gift · Shared prayer wallet","Глава %d · Один дар на главу · Общие подношения")%(GameManager.campaign_gift_chapter()+1)
	if not chosen.is_empty():
		var gift:=GameManager.RunGifts.definition(chosen)
		_gift_header.text=Ui.lang("Chapter %d · Gift chosen: %s","Глава %d · Дар выбран: %s")%[GameManager.campaign_gift_chapter()+1,Ui.lang(gift.name,gift.ru)]

func _gift(def:Dictionary) -> void:
	var v:=_card(item_grid)
	_title(v,def.icon,Ui.lang(def.name,def.ru),Ui.PALE)
	var note:=Ui.label(v,Ui.lang(def.desc,def.ru_desc),16,Ui.MUTED,true)
	note.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var reason:=GameManager.campaign_gift_block_reason(def.id)
	var text:=Ui.lang("Take · %d offerings","Взять · %d подношений")%def.cost
	if GameManager.campaign_gift_choice()==def.id:
		text=Ui.lang("Chosen","Выбрано")
	elif reason=="chapter_claimed": text=Ui.lang("Gift chosen this chapter","Дар главы уже выбран")
	elif reason=="full_health": text=Ui.lang("Full health · %d offerings","Полное HP · %d подношений")%def.cost
	var button:=Ui.button(v,"GiftPurchase_"+def.id,text,_transaction.bind("gift",def,-1,_generation),"normal",15)
	button.disabled=not reason.is_empty()
	if reason=="unaffordable":
		button.tooltip_text=Ui.lang("Need %d more offerings","Нужно ещё %d подношений")%(def.cost-GameManager.player_stats.materials)
	elif reason=="chapter_claimed":
		button.tooltip_text=Ui.lang("One gift per chapter; the next chapter brings a new selection.","Один дар на главу; в следующей главе будет новый выбор.")

func _relic(def: Dictionary) -> void:
	var v := _card(item_grid)
	_title(v,def.icon,Ui.word(def.id),Ui.PALE if GameManager.book.loadout_mode else TINT[def.rarity])
	var note := Ui.label(v,Ui.modifiers(def.stats),15,Ui.MUTED,true)
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sold := _sold.has(def.id)
	_buy(v,Ui.word("sold" if sold else "buy"),def.cost if not sold else 0,sold,_transaction.bind("relic",def,-1,_generation))

func _buy(v: VBoxContainer, content: String, cost: int, locked: bool, command: Callable) -> void:
	if GameManager.book.loadout_mode:
		var button:=Ui.button(v,"Purchase",content+" · %d offerings"%cost if cost>0 else content,command,"normal",15)
		button.disabled=locked or GameManager.player_stats.materials<cost
		if cost>0 and GameManager.player_stats.materials<cost:button.tooltip_text="Need %d more offerings"%(cost-GameManager.player_stats.materials)
		return
	if cost>0:
		if _separate():Icons.crystal_row(v,str(cost),16)
		else:Ui.label(v,Ui.word("cost") % cost,14,Ui.GOLD)
	var btn := Ui.button(v,"Purchase",content,command)
	btn.disabled = locked or GameManager.player_stats.materials<cost

func _price(def: Dictionary) -> int:
	return def.cost+floori(GameManager.get_body_upgrade_level(def.id)*def.cost/3.0)

func _transaction(kind: String, def: Dictionary, slot: int, generation: int) -> void:
	if generation!=_generation or not visible or not GameManager.visit_open: return
	if _separate() and _visit_kind!="market":return
	var account := GameManager.player_stats
	if GameManager.book.loadout_mode and kind in ["buy","sell","combine"]: return
	match kind:
		"buy":
			if not _weapon_offers.has(def) or account.materials<def.cost: return
			if not GameManager.add_weapon(def.def_id,def.tier): return
			account.materials -= def.cost
			_weapon_offers.erase(def)
		"sell","combine":
			if slot<0 or slot>=GameManager.player_weapons.size() or GameManager.player_weapons[slot]!=def: return
			if kind=="sell":
				account.materials += GameManager.get_weapon_sell_price(GameManager.remove_weapon(slot))
			elif not GameManager.combine_weapons(def.def_id,def.tier): return
		"train":
			if not GameManager.BODY_UPGRADES.has(def) or GameManager.get_body_upgrade_level(def.id)>=def.max_level: return
			var price := _price(def)
			if account.materials<price: return
			account.materials -= price
			GameManager.apply_body_upgrade(def)
		"gift":
			if not GameManager.book.loadout_mode or not _item_pool.has(def): return
			if not GameManager.buy_campaign_gift(def.id,GameManager.run_id,GameManager.visit_id): return
		"relic":
			if GameManager.book.loadout_mode or not _item_pool.has(def) or _sold.has(def.id) or account.materials<def.cost: return
			_sold[def.id] = true
			account.materials -= def.cost
			GameManager.apply_shop_item(def)
		_: return
	_changed()
	prayer.refresh_numbers()
	Ui.focus(tabs[TABS.find(_current_tab)])
	AudioBus.play("combine" if kind=="combine" else "buy")

func _changed() -> void:
	_generation += 1
	_refresh_market()
	_refresh_footer()

func _refresh_footer() -> void:
	if prayer==null or prayer.session.phase=="closed" or not visible: return
	var active: bool = prayer.can_cancel()
	var praying := _current_tab=="pray"
	cancel_btn.disabled = not active and not praying
	cancel_btn.visible=active or praying or not GameManager.book.loadout_mode
	var remaining := GameManager.book.pending()
	var open := remaining>0
	prayer.pass_btn.visible = praying and not GameManager.book.settled and not active
	# Assign the final captions once, before restyling. Transient longer
	# legacy captions otherwise retain a stale rendered Button width in HBox.
	if GameManager.book.loadout_mode:
		cancel_btn.text="Market" if praying and not active else Ui.word("cancel")+"   Esc"
		continue_btn.text="Begin trial" if GameManager.wave==0 else "Next trial"
		cancel_btn.custom_minimum_size.x=Ui.font(112)
		continue_btn.custom_minimum_size.x=Ui.font(112)
	else:
		cancel_btn.text = Ui.lang("Back to shop","В магазин") if praying and not active else Ui.word("cancel")+"   Esc"
		continue_btn.text = Ui.word("next")+("" if praying else "   Ctrl+N")
	cancel_btn.tooltip_text = "Esc"
	continue_btn.tooltip_text = "Ctrl+N"
	Ui.decor(cancel_btn,"quiet" if praying else "normal",15 if praying else 16)
	Ui.decor(continue_btn,"quiet" if praying and open else "gold",15 if praying else 18)
	if GameManager.book.loadout_mode:
		cancel_btn.reset_size()
		continue_btn.reset_size()
	var index := TABS.find(_current_tab)
	for i in TABS.size():
		var label := Ui.word(CAPTIONS[i])
		if GameManager.book.loadout_mode: label=["Prayers","Body","Gifts","Altar"][i]
		if i==3 and open: label += "  +"+str(remaining)
		tabs[i].text = label if GameManager.book.loadout_mode else label+"    F"+str(i+1)
		tabs[i].visible=not _separate() or (_visit_kind=="market" and i in [1,2])
		tabs[i].tooltip_text="F"+str(i+1)
		Ui.decor(tabs[i],"selected" if index==i else "normal")
	var warning := Ui.lang("Next wave skips your pick.","Переход отменит выбор.") if remaining==1 else Ui.lang("Next wave skips all %d picks.","Переход отменит все улучшения (%d).")%remaining
	if open: continue_btn.tooltip_text += "\n"+warning
	if praying:
		hint.text = ""
	elif active and prayer.waiting():
		hint.text = Ui.lang("Next wave cancels the request.","Переход отменит запрос.")+(" "+warning if open else "")
	elif open:
		hint.text = Ui.lang("Earned picks in Pray. ","Улучшения в «Молитве». ")+warning
	elif GameManager.book.chosen not in ["","none"]:
		hint.text = Ui.lang("Your choice is saved for this run.","Выбор сохранён до конца игры.")
	else:
		hint.text = Ui.lang("Level up to earn your next upgrade.","Новый уровень даст выбор улучшения.")

	if GameManager.player_weapons.is_empty() and not GameManager.book.loadout_mode:
		var boss: bool = GameManager.wave+1 in prayer.session.Waves.BOSS_WAVES
		var loadout := ""
		if boss:
			if GameManager.book.can_hurt_boss_alone():
				loadout = Ui.lang("Boss next. Spell only. Esc for a pistol.","Босс. Только магия. Esc для пистолета.")
			else:
				loadout = Ui.lang("Boss next. Borrowed pistol on. Esc to holster.","Босс. Запасной пистолет. Esc, чтобы убрать.")
		elif GameManager.book.equipped!=null and GameManager.book.equipped.data.trigger=="weapon_hit":
			loadout = Ui.lang("No weapon. Your spell needs weapon hits.","Без оружия. Магии нужны попадания из оружия.")
		else: loadout = Ui.lang("No weapons equipped.","Нет оружия.")
		hint.text = loadout if praying else loadout+" "+hint.text
		continue_btn.tooltip_text += "\n"+loadout

	if GameManager.book.loadout_mode:
		continue_btn.disabled=active or not GameManager.book.has_attack() or remaining>0
		continue_btn.tooltip_text=GameManager.Campaign.phase(GameManager.wave+1)+" · Ctrl+N"
		if continue_btn.disabled:continue_btn.tooltip_text+="\nBind an attacking prayer and resolve every earned blessing."
		# Prayer already displays the actual Choose one/Skip controls.
		# Keep the footer a spacer there, rather than duplicate wrapped copy
		# beside Market when the modal is constrained at 1280x720.
		hint.text="Bind a damaging prayer first." if not GameManager.book.has_attack() else ("Choose or skip each blessing." if remaining>0 and not praying else "")
	if _separate():
		prayer.pass_btn.hide()
		cancel_btn.visible=active
		cancel_btn.text=Ui.word("cancel")
		continue_btn.visible=not active
		continue_btn.disabled=active
		continue_btn.text=Ui.lang("Leave altar","Покинуть алтарь") if _visit_kind=="prayer" else Ui.lang("Leave market","Покинуть обмен")
		continue_btn.tooltip_text=Ui.lang("Return to the arena without advancing the trial.","Вернись в арену без начала испытания.")
		hint.text=""
		Ui.decor(continue_btn,"quiet",16)
	else:continue_btn.show()

func _switch_tab(tab: String) -> void:
	if trial!=null or not visible or not GameManager.visit_open or tab not in TABS: return
	if _visit_kind=="prayer" and tab!="pray" or _visit_kind=="market" and tab not in ["body","item"]:return
	_current_tab = tab
	if GameManager.book.loadout_mode and tab!="pray":_refresh_market()
	_layout_visit(tab=="pray")
	for i in TABS.size(): sections[i].visible = TABS[i]==tab
	_refresh_footer()
	if tab=="pray": prayer.focus_default()
	else: Ui.focus(tabs[TABS.find(tab)])

func _cancel() -> void:
	if prayer.can_cancel():
		_switch_tab("pray")
		prayer.cancel()
	elif _separate():leave_visit_pressed.emit()
	elif _current_tab=="pray":
		_switch_tab("weapon")

func _focus(place: String) -> void:
	if not visible or _current_tab!="pray": return
	if place=="next": Ui.focus(continue_btn)
	else: prayer.focus_place(place)

var exit_blocker:CanvasLayer

func _input(event: InputEvent) -> void:
	if is_instance_valid(exit_blocker) and exit_blocker.is_open():return
	if not visible or not GameManager.visit_open or not event is InputEventKey or not event.pressed: return
	if trial==null and _current_tab=="pray" and prayer.read_key(event):
		get_viewport().set_input_as_handled()
		return
	if event.echo: return
	if trial!=null:
		if trial.handle(event): get_viewport().set_input_as_handled()
		return
	if event.keycode==KEY_ESCAPE and (prayer.can_cancel() or _current_tab=="pray" or _separate()): _cancel()
	elif event.ctrl_pressed and event.keycode==KEY_N: _on_continue_pressed()
	elif event.keycode in [KEY_F1,KEY_F2,KEY_F3,KEY_F4]: _switch_tab(TABS[event.keycode-KEY_F1])
	elif _current_tab=="pray" and event.ctrl_pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		prayer.send()
	else: return
	get_viewport().set_input_as_handled()

func _on_tab_weapon() -> void:
	_switch_tab("weapon")

func _on_tab_body() -> void:
	_switch_tab("body")

func _on_tab_item() -> void:
	_switch_tab("item")

func _on_continue_pressed() -> void:
	if trial!=null or not visible or not GameManager.visit_open: return
	if _separate():
		if not prayer.can_cancel():leave_visit_pressed.emit()
		return
	if GameManager.book.loadout_mode and (not GameManager.book.has_attack() or GameManager.book.pending()>0 or prayer.can_cancel()): return
	continue_pressed.emit()
