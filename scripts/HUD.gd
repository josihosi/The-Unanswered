extends CanvasLayer
const Ui := preload("res://scripts/ui/Ui.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Icons:=preload("res://scripts/ui/PrayerIconStrip.gd")

@onready var hp_bar: ProgressBar = $TopBar/HPSection/HPBar
@onready var hp_label: Label = $TopBar/HPSection/HPLabel
@onready var xp_bar: ProgressBar = $TopBar/XPSection/XPBar
@onready var level_label: Label = $TopBar/XPSection/LevelLabel
@onready var mats_label: Label = $TopBar/MatsLabel
@onready var wave_label: Label = $TopBar/WaveLabel
@onready var timer_label: Label = $TopBar/TimerLabel
@onready var waves = $"../WaveManager"

var ribbon: PanelContainer
var corner: PanelContainer
var emblem: TextureRect
var condition: Label
var cooldown: Label
var slots_line:Label
var meter: ProgressBar
var reserve: Label
var _legacy_row:Control
var _slot_icons:Control
var _wallet_symbol:Control
var _slot_ids:Array=[]
var _slot_large:=false
var _last_prayer_slot := -1
var _feedback_run:=-1
var _previous_offerings:=0
var _gain_until:=0

func _ready() -> void:
	ribbon = PanelContainer.new()
	add_child(ribbon)
	move_child(ribbon,0)
	ribbon.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel",Ui.box(Color(Ui.BG,0.94),Ui.EDGE,0,0))
	$TopBar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	$TopBar.offset_left = 24
	$TopBar.offset_right = -24
	$TopBar.alignment = BoxContainer.ALIGNMENT_CENTER
	for panel in [$TopBar/HPSection,$TopBar/XPSection]:
		panel.add_theme_constant_override("separation",9)
	_wallet_symbol=Icons.crystal($TopBar,18)
	$TopBar.move_child(_wallet_symbol,mats_label.get_index())
	_wallet_symbol.hide()
	for l in [wave_label,mats_label]:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	corner = PanelContainer.new()
	corner.name = "Invocation"
	add_child(corner)
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.offset_bottom = -18
	corner.offset_left = 20
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_theme_stylebox_override("panel",Ui.box(Color(Ui.BG,0.94),Ui.EDGE,12))
	var row := Ui.row(corner,12)
	_legacy_row=row
	_slot_icons=Icons.new()
	corner.add_child(_slot_icons)
	_slot_icons.hide()
	emblem = Ui.icon(row,null,42)
	var v := Ui.column(row,5)
	var line := Ui.row(v,16)
	condition = Ui.label(line,"")
	cooldown = Ui.label(line,"")
	slots_line=Ui.label(v,"",14,Ui.MUTED,true)
	slots_line.hide()
	meter = ProgressBar.new()
	v.add_child(meter)
	_bar(hp_bar,Ui.WARN)
	_bar(xp_bar,Ui.LAVENDER)
	_bar(meter,Ui.MINT)
	meter.custom_minimum_size = Vector2(224,5)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reserve = Ui.label(self,"",15,Ui.GOLD)
	reserve.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	reserve.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	reserve.grow_vertical = Control.GROW_DIRECTION_BEGIN
	reserve.offset_right = -24
	reserve.offset_bottom = -20
	reserve.add_theme_color_override("font_outline_color",Ui.BG)
	reserve.add_theme_constant_override("outline_size",4)
	reserve.hide()
	localize()

func _bar(bar: ProgressBar, color: Color) -> void:
	bar.show_percentage = false
	bar.step = 0.01
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background",Ui.box(Ui.RAISED,Color.TRANSPARENT,0,4))
	bar.add_theme_stylebox_override("fill",Ui.box(color,Color.TRANSPARENT,0,4))

func localize() -> void:
	_wallet_symbol.visible=GameManager.fidelity_mode
	_wallet_symbol.custom_minimum_size=Vector2.ONE*Ui.font(18)
	if GameManager.fidelity_mode:mats_label.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var h := 60 if Ui.large else 48
	ribbon.offset_bottom = h
	$TopBar.custom_minimum_size.y = h
	$TopBar.offset_bottom = h
	$TopBar.add_theme_constant_override("separation",16 if Ui.large else 28)
	hp_bar.custom_minimum_size = Vector2(114 if Ui.large else 170,12)
	xp_bar.custom_minimum_size = Vector2(74 if Ui.large else 114,10)
	Ui.typeface($TopBar/HPSection/HPLabelPrefix,15,Ui.WARN)
	Ui.typeface($TopBar/XPSection/XPLabelPrefix,15,Ui.LAVENDER)
	for l in [hp_label,level_label,wave_label]: Ui.typeface(l,16)
	Ui.typeface(mats_label,15,Ui.GOLD)
	Ui.typeface(timer_label,21,Ui.MINT)
	timer_label.custom_minimum_size.x = Ui.font(70)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Ui.typeface(reserve,15,Ui.GOLD)
	Ui.typeface(condition,15)
	Ui.typeface(cooldown,15,Ui.MINT)
	Ui.typeface(slots_line,14,Ui.MUTED,true)
	slots_line.custom_minimum_size.x=370 if Ui.large else 320

func _compact_mode()->bool:return GameManager.fidelity_mode and not GameManager.is_offline_practice()

func _sync_compact_slots()->void:
	var spells:Array=GameManager.book.all_spells()
	var ids:Array=spells.map(func(spell):return spell.data.id)
	if ids!=_slot_ids or Ui.large!=_slot_large or _slot_icons.get_child_count()!=6:
		_slot_ids=ids
		_slot_large=Ui.large
		_slot_icons.bind_spells(spells,Callable(),-1,36)
	var mode_changed:=_legacy_row.visible or not _slot_icons.visible
	_legacy_row.hide()
	_slot_icons.show()
	if mode_changed:corner.add_theme_stylebox_override("panel",Ui.box(Color.TRANSPARENT,Color.TRANSPARENT,0,0,0))
	corner.show()

func begin_wave() -> void:
	_last_prayer_slot=-1
	if _compact_mode():
		_sync_compact_slots()
		return
	_legacy_row.show()
	_slot_icons.hide()
	corner.add_theme_stylebox_override("panel",Ui.box(Color(Ui.BG,0.94),Ui.EDGE,12))
	slots_line.visible=GameManager.book.loadout_mode
	var equipped = GameManager.book.equipped
	emblem.visible = equipped!=null
	cooldown.visible = equipped!=null
	meter.visible = equipped!=null
	corner.visible = equipped!=null or GameManager.wave==1
	if equipped!=null:
		var spell: Dictionary = equipped.data
		emblem.texture = Art.atlas(spell.art[0]).idle[0].texture
		condition.text = Ui.trigger(spell.trigger)
		meter.max_value = spell.cooldown
		meter.value = spell.cooldown
		cooldown.text = Ui.word("ready")
	else:
		emblem.texture = null
		condition.text = Ui.word("first_wave")

func update_hud(time_left: float) -> void:
	var s: Dictionary = GameManager.player_stats
	hp_bar.max_value = s.max_hp
	hp_bar.value = s.hp
	hp_label.text = "%d / %d" % [ceili(s.hp),int(s.max_hp)]
	xp_bar.max_value = s.xp_next
	xp_bar.value = s.xp
	level_label.text = Ui.word("lv") % int(s.level)
	if GameManager.book.pending()>0: level_label.text += "  +"+str(GameManager.book.pending())
	level_label.tooltip_text = Ui.lang("Earned blessings · %d","Благословений: %d")%GameManager.book.pending() if GameManager.fidelity_mode else Ui.lang("Level picks at the next shop · %d","Выборов в следующем магазине · %d")%GameManager.book.pending()
	mats_label.text = str(int(s.materials)) if GameManager.fidelity_mode else Ui.word("wallet")%int(s.materials)
	mats_label.tooltip_text=Ui.lang("Offerings","Подношения")
	if GameManager.fidelity_mode:
		var offerings:int=s.materials
		if _feedback_run!=GameManager.run_id:
			_feedback_run=GameManager.run_id
			_previous_offerings=offerings
			_gain_until=0
		if offerings>_previous_offerings and GameManager.game_state=="fight":_gain_until=Time.get_ticks_msec()+500
		_previous_offerings=offerings
		mats_label.add_theme_color_override("font_color",Ui.MINT if not GameManager.reduced_motion and GameManager.game_state=="fight" and Time.get_ticks_msec()<_gain_until else Ui.GOLD)
		level_label.add_theme_color_override("font_color",Ui.MINT if GameManager.book.pending()>0 else Ui.PALE)
	wave_label.text = Ui.word("wave") % GameManager.wave
	timer_label.text = "%02d:%02d" % [floori(ceili(time_left)/60.0),ceili(time_left)%60]
	if GameManager.fidelity_mode and GameManager.game_state=="interlude":
		wave_label.text="Before the vigil" if GameManager.wave==0 else ("Guardian fallen · %02d/20"%GameManager.wave if GameManager.wave%5==0 else "Trial %02d cleared"%GameManager.wave)
		timer_label.text=Ui.lang("NEXT","ДАЛЕЕ") if _compact_mode() and GameManager.book.has_attack() else "ALTAR"
		reserve.hide()
		if _compact_mode():
			_sync_compact_slots()
			for i in 6:_slot_icons.set_status(i,-1.0)
		else:corner.hide()
		return
	if GameManager.fidelity_mode:
		wave_label.text="%02d / 20 · %s"%[GameManager.wave,GameManager.Campaign.phase(GameManager.wave)]
	if GameManager.fidelity_mode and waves.clearing:
		var pop:Vector2i=waves.clear_population()
		wave_label.text=Ui.lang("%02d · Clear","%02d · Зачистка")%GameManager.wave
		timer_label.text=str(pop.x)
		if waves.clear_block=="no_damage":wave_label.text=Ui.lang("Prayers paused · Esc","Молитвы остановлены · Esc")
		elif waves.clear_block=="no_kills":wave_label.text=Ui.lang("Not cleared · Esc","Не пройдено · Esc")
		elif waves.clear_ready_at>=0:
			wave_label.text=Ui.lang("Collect","Собери")
			timer_label.text=str(ceili(float(maxi(0,waves.clear_ready_at-waves.age))/60.0))
		elif pop.x==0 and pop.y>0:wave_label.text=Ui.lang("Controlled foes · wait","Враги удержаны")
	if waves.overtime:
		wave_label.text = ("%02d / 20 · Guardian"%GameManager.wave) if GameManager.fidelity_mode else Ui.lang("Defeat the boss","Победи босса")
		timer_label.text = Ui.lang("Boss","Босс")
	reserve.visible = waves.player.loan_available
	if reserve.visible:
		reserve.text = Ui.lang("Borrowed pistol on · Esc","Запасной пистолет · Esc") if waves.player.loan_active else Ui.lang("Draw pistol · Esc","Взять пистолет · Esc")
	var magic = waves.magic
	if _compact_mode():
		_sync_compact_slots()
		if magic!=null:
			for i in magic.runtimes.size():
				var r=magic.runtimes[i]
				var left:int=maxi(0,r.ready_at-r.tick)
				_slot_icons.set_status(i,float(left)/maxf(1.0,float(r.spell.cooldown)),r.stopped,Ui.word("fault") if r.stopped else Ui.seconds(left))
		reserve.hide()
		return
	if magic==null:
		corner.visible = GameManager.wave==1 and (waves.age<330 or time_left<4.0)
		return
	if GameManager.book.loadout_mode:
		var labels:=PackedStringArray()
		for i in 6:
			if i>=magic.runtimes.size():
				labels.append("%d: —"%(i+1))
				continue
			var r=magic.runtimes[i]
			var left:int=maxi(0,r.ready_at-r.tick)
			var slot_state:String=Ui.lang("Paused","Пауза") if r.stopped else (Ui.word("ready") if left==0 else Ui.seconds(left))
			labels.append("%s%d: %s"%[["","▶"][int(i==magic.selected)],i+1,slot_state])
		slots_line.text="1–6 · "+"  ".join(labels)
		slots_line.show()
		var selected: int=magic.selected
		magic=magic.runtimes[selected]
		condition.text=Ui.trigger(magic.spell.trigger)
		if _last_prayer_slot!=selected:
			_last_prayer_slot=selected
			emblem.texture=Art.atlas(magic.spell.art[0]).idle[0].texture
			emblem.show()
			meter.show()
			cooldown.show()
			corner.show()
		meter.max_value=magic.spell.cooldown
	if magic.stopped:
		condition.text = Ui.word("fault")
		cooldown.hide()
		meter.hide()
		return
	var left: int = maxi(0,magic.ready_at-magic.tick)
	if magic.spell.choice.get("mode")=="manual":
		condition.text = " %s · %s · %s ↔" % [("A" if magic.manual==1 else "B"),Ui.trigger(magic.spell.trigger),Ui.action("switch_spell")]
	# Campaign slot cooldowns live on their own compact line: selecting any
	# manual/reactive/automatic prayer always retains its actual trigger/key.
	meter.value = meter.max_value-left
	if magic.tick<=magic.unavailable_until:
		if left>0: cooldown.text = Ui.lang("Blocked · ","Преграда · ")+Ui.seconds(left)
		elif magic.unavailable_reason=="recovery_window": cooldown.text = Ui.lang("Healing recharging","Лечение заряжается")
		elif magic.unavailable_reason=="no_route": cooldown.text = Ui.lang("No safe step","Нет пути")
		elif magic.spell.trigger=="auto": cooldown.text = Ui.lang("Crowded · retrying","Тесно · повтор")
		else: cooldown.text = Ui.lang("Crowded · retry","Тесно · повторите")
	elif magic.tick-magic.last_launch.get("tick",-60)<18:
		cooldown.text = Ui.lang("Cast!","Призыв!")
	else:
		cooldown.text = Ui.word("ready") if left==0 else Ui.seconds(left)
