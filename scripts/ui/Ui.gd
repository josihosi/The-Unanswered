extends RefCounted
## All layout dimensions are logical pixels at a 1280 × 720 viewport.
# Shared ink / parchment palette. EDGE is decorative; CONTROL_EDGE bounds actionable UI.
const BG := Color("141321")
const TILE := Color("1d1d30")
const RAISED := Color("28263a")
const EDGE := Color("54485f")
const MINT := Color("8fd2b9")
const GOLD := Color("e5c17a")
const PALE := Color("efe7d8")
const MUTED := Color("b9afc2")
const WARN := Color("f2a18f")
const VOID := Color("101019")
const DIM := Color("a89eb1")
const LAVENDER := Color("b6a0d4")
const CONTROL_EDGE := Color("887b97")
const SELECTED_BG := Color("3d334a")
const HOVER_BG := Color("353248")
const PRESSED_BG := Color("1c1a2b")
const GOLD_HOVER := Color("f0d39b")
const GOLD_PRESSED := Color("c5a361")
const FOCUS_RING := Color("f4e1ab")
static var language := "en"
static var large := false
static var muted := false

const TEXT := {
	"start":["Begin run","Начать игру"],
	"tag":["Twenty waves. One spell. A new bargain after every wave.","20 волн, одно заклинание и новая сделка после каждой волны."],
	"choose":["Choose your wanderer","Выбери персонажа"],
	"settings":["Options","Настройки"], "back":["Back","Назад"], "volume":["Sound","Звук"],
	"motion":["Reduced motion","Меньше движения"], "type":["Larger text","Крупный текст"],
	"remap":["Change a control, then press a key. Esc cancels.","Выбери действие и нажми клавишу. Esc — отмена."],
	"key":["Press a key","Нажми клавишу"], "key_used":["Key unavailable","Клавиша занята"],
	"move_left":["Left","Влево"],"move_right":["Right","Вправо"],"move_up":["Up","Вверх"],"move_down":["Down","Вниз"],
	"cast_spell":["Invoke","Призыв"],"on":["On","Вкл."],"off":["Off","Выкл."],
	"switch_spell":["Switch mode","Смена режима"],
	"interact_world":["Interact","Действие"],
	"move":["Move","Движение"],"aim":["Aim with the mouse","Мышь — прицел"],
	"shoot":["Weapons fire automatically","Оружие стреляет само"],
	"offline":["Offline · new prayers unavailable","Нет сети · новые молитвы недоступны"],"available":["Luna available","Луна доступна"],
	"scripted":["Offline · scripted test","Тест без сети"],
	"connected":["Luna enabled","Луна включена"],"verified":["Luna verified","Луна на связи"],
	"disclose":["Only prayers you submit and relevant game details go to OpenAI. Play offline at any time.",
		"В OpenAI отправляются только твои молитвы и данные о бое. Можно играть без сети."],
	"weapons":["Weapons","Оружие"],"body":["Training","Прокачка тела"],"items":["Relics","Предметы"],
	"pray":["Pray","Молитва"],"next":["Next wave","Следующая волна"],"cancel":["Cancel","Отмена"],
	"cleared":["Wave %d cleared","Волна %d пройдена"],"wallet":["%d materials","Материалы  %d"],
	"slots":["Equipped  %d / %d","Твоё оружие  %d / %d"],"offers":["Available weapons","Доступное оружие"],
	"cost":["%d materials","Цена  %d"],"combine":["Combine → %s","Объединить → %s"],
	"sale":["Sell  +%d","Продать  +%d"],"buy":["Buy","Купить"],"sold":["Bought","Куплено"],
	"full":["Slots full","Нет слотов"],"empty":["Free slot","Свободно"],"equip":["Relic","Аксессуар"],
	"max":["Max","Макс."],"improve":["Train","Прокачать"],"level":["Level","Уровень"],
	"lv":["Lv. %d","Ур. %d"],"weapon_stats":["%.0f damage  /  %.2f s  /  %d px","%.0f урона  /  %.2f с  /  %d пкс"],
	"wave":["Wave %02d / 20","Волна %02d / 20"],"pause":["Paused","Пауза"],"resume":["Resume","Продолжить"],
	"loss":["The vigil ends","Игра окончена"],"victory":["All twenty waves survived","Все 20 волн пройдены"],
	"won":["Your prayer was heard","Твоя молитва услышана"],"again":["Try again","Снова"],
	"reached":["Reached wave %d","Пройдена волна %d"],"kills":["Defeated","Побеждено"],"materials":["Materials","Материалы"],
	"first_wave":["After this wave, visit Pray in the shop.","После волны откроется вкладка «Молитва»."],
	"spell_idle":["No spell bound","Нет заклинания"],"ready":["Ready","Готово"],
	"fault":["Spell paused for safety","Заклинание остановлено"],
	"auto":["Automatic","Автоматически"],"invoke":["Press %s","Нажми %s"],"hurt":["After taking damage","После получения урона"],
	"weapon_hit":["After your weapon hits","При попадании оружием"],
	"start_walking":["When you start moving","В начале движения"],"stop_walking":["When you stop moving","Когда останавливаешься"],
	"max_hp":["Max HP","Макс. HP"], "armor":["Armor","Броня"], "speed":["Move speed","Скорость"],
	"damage_pct":["Weapon damage","Урон оружия"], "attack_speed_pct":["Fire rate","Скорострельность"],
	"range_pct":["Range","Дальность"], "pierce_bonus":["Pierce","Пробитие"],
	"lifesteal":["Lifesteal","Вампиризм"],"dodge":["Dodge","Уклонение"],"materials_pct":["Materials","Материалы"],
	"hp_heal":["Healing","Лечение"],"damage":["Damage","Урон"],"burn":["Damage per dose","Урон за тик"],"slow":["Slow","Замедление"],
	"push":["Push","Толчок"],"pull":["Pull","Притяжение"],"radius":["Radius","Радиус"],"reach":["Reach","Размах"],
	"heal":["Heal","Лечение"],"burn_ticks":["Doses","Тики урона"],"slow_time":["Slow time","Время замедления"],
	"stun":["Stun time","Оглушение"],"hold":["Hold time","Удержание"],"fear":["Fear time","Испуг"],
	"panic":["Panic time","Паника"],"charm":["Alliance time","Союз"],"shrink":["Shrink time","Уменьшение"],
	"transfigure":["Transformation time","Превращение"],"marks":["Marks per hit","Меток за удар"],
	"streak":["Hits needed","Нужно ударов"],"threshold":["Charges needed","Нужно зарядов"],
	"relay":["Signal hops","Переходов сигнала"],"targets":["Target limit","Лимит целей"],
	"burst":["Burst radius","Радиус взрыва"],"acquire":["Target search","Поиск цели"],"pulse":["Pulses","Импульсы"],
	"gap":["Pulse interval","Интервал импульсов"],"contacts":["Hit limit","Лимит ударов"],
	"rehit":["Repeat interval","Интервал повторов"],"window":["Active window","Активное время"],
	"proximity":["Trigger range","Порог срабатывания"],"network":["Search depth","Глубина поиска"],
	"catch_limit":["Blockable hit","Сила перехвата"],"intercept":["Interceptions","Перехваты"],"trips":["Extra trips","Повторные вылеты"],
	"width":["Half-width","Полуширина"],"outer":["Final radius","Конечный радиус"],"sweep":["Swing arc","Дуга взмаха"],
	"windup":["Windup","Замах"],"legs":["Flight legs","Отрезки полёта"],"wall_legs":["Wall bounces","Отскоки от стен"],
	"wall_gain":["Speed per bounce","Разгон за отскок"],"speed_up":["Flight speed","Скорость полёта"],
	"seek_turn":["Turn speed","Скорость поворота"],"seek_range":["Homing range","Дальность наведения"],
	"orbit":["Orbit radius","Радиус орбиты"],"angular":["Spin rate","Скорость вращения"],
	"growth":["Expansion speed","Скорость роста"],"ramp":["Growth limit","Предел роста"],
	"outbound":["Outward flight","Полёт от тебя"],"span":["Link reach","Длина связи"],
	"sense":["Crossing window","Время пересечения"],"ward":["Shield","Защита"],"recovery":["Heal","Лечение"],
	"travel":["Travel distance","Дальность"],"utility_range":["Range","Радиус"],"capacity":["Capacity","Лимит"],
	"conceal":["Diversion time","Время отвлечения"],"vitality":["Companion HP","HP спутника"],
	"life":["Duration","Длительность"],"hop":["Hop delay","Задержка перехода"],"cadence":["Cooldown","Перезарядка"],
	"balanced":["Drifter","Универсал"],"tank":["Warden","Танк"],"gunner":["Gunner","Скорострел"],
	"marksman":["Marksman","Стрелок"],"leech":["Vampire","Вампир"],"speedy":["Runner","Спринтер"],
	"berserk":["Berserker","Берсерк"],"lucky":["Fortune","Счастливчик"],"balanced_note":["No stat modifiers","Без модификаторов"],
	"pistol":["Pistol","Пистолет"],"shotgun":["Shotgun","Дробовик"],"sniper":["Rifle","Снайперка"],
	"smg":["SMG","Автомат"],"flamer":["Flamethrower","Огнемёт"],"minigun":["Minigun","Миниган"],
	"single":["Single shot","Один выстрел"],"boots":["Boots","Сапоги"],"gloves":["Gloves","Перчатки"],
	"medkit":["Medkit","Аптечка"],"vampire":["Fangs","Клыки"],"shield":["Shield","Щит"],
	"ring":["Ring of power","Кольцо силы"],"amulet":["Amulet","Амулет"],"scope":["Scope","Прицел"],
	"clover":["Clover","Клевер"],"crown":["Crown","Корона"],"range":["Range","Дальность"],
	"attack_speed":["Fire rate","Скорострельность"],"pierce":["Pierce","Пробитие"]
}
const BODY := {"max_hp":"+20 HP","armor":"+2","speed":"+20 px/s","damage":"+8%","attack_speed":"+10%",
	"range":"+15%","pierce":"+1","lifesteal":"+4%","dodge":"+5%"}

static func lang(en: String, ru: String) -> String:
	return ru if language=="ru" else en

static func word(id: String) -> String:
	var labels: Array = TEXT.get(id, ["—","—"])
	return labels[int(language=="ru")]

static func font(px: int) -> int:
	return roundi(px*(1.5 if large else 1.0))

static func seconds(ticks: int) -> String:
	return ("%.2f" % (ticks/60.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".") + lang(" s"," с")

static func action(id: String) -> String:
	var list := InputMap.action_get_events(id)
	if list.is_empty(): return "—"
	var e = list[0]
	if e is InputEventKey:
		return OS.get_keycode_string(e.physical_keycode if e.physical_keycode else e.keycode)
	return e.as_text()

static func trigger(id: String) -> String:
	if GameManager.fidelity_mode and id=="weapon_hit":return lang("After another prayer hits","При попадании другой молитвы")
	return word(id) % action("cast_spell") if id=="invoke" else word(id)

static func connection(adapter) -> String:
	var details: Dictionary = adapter.capabilities()
	if details.get("test_double",false): return word("scripted")
	if not details.configured: return word("offline")
	if not details.enabled: return word("available")
	return word("verified" if details.verified else "connected")

static func modifiers(mods: Dictionary) -> String:
	var rows := PackedStringArray()
	for id in mods:
		var percent: bool = id.ends_with("_pct") or id in ["lifesteal","dodge"]
		var sign_value: int = roundi(mods[id]*(100 if percent else 1))
		rows.append((("%+d" % sign_value)+("% " if percent else " ")+word(id)).replace(" ","\u00a0"))
	return "   ".join(rows) if not rows.is_empty() else word("balanced_note")

static func box(bg: Color, line: Color=Color.TRANSPARENT, pad := 12, radius := 9, width := 1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	b.set_border_width_all(width)
	b.border_color = line
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.content_margin_top = roundi(pad*0.75)
	b.content_margin_bottom = roundi(pad*0.75)
	return b

static func surface(panel: PanelContainer, tint := TILE, padding := 16) -> void:
	panel.add_theme_stylebox_override("panel",box(tint,EDGE if tint!=BG else BG,padding,10 if tint!=BG else 0))

static func decor(button: Button, style := "normal", size_px := 16) -> void:
	var gold := style=="gold"
	var active := style=="selected"
	var bg := GOLD if gold else (SELECTED_BG if active else RAISED)
	var border := GOLD if gold or active else CONTROL_EDGE
	var hover := GOLD_HOVER if gold else (SELECTED_BG if active else HOVER_BG)
	var pressed_bg := GOLD_PRESSED if gold else PRESSED_BG
	# Selected controls retain both their accent and a stronger outline, including on hover.
	var border_width := 2 if active else 1
	button.add_theme_stylebox_override("normal",box(bg,border,12,8,border_width))
	button.add_theme_stylebox_override("hover",box(hover,border,12,8,border_width))
	button.add_theme_stylebox_override("pressed",box(pressed_bg,GOLD if gold or active else CONTROL_EDGE,12,8,border_width))
	button.add_theme_stylebox_override("disabled",box(TILE,EDGE,12,8))
	# An expanded, pale outline separates keyboard focus from fill and selection colors.
	var ring := box(Color.TRANSPARENT,FOCUS_RING,0,8,3)
	ring.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus",ring)
	var text_color := VOID if gold else (GOLD if active else PALE)
	button.add_theme_color_override("font_color",text_color)
	button.add_theme_color_override("font_focus_color",text_color)
	button.add_theme_color_override("font_hover_pressed_color",text_color)
	button.add_theme_color_override("font_hover_color",text_color)
	button.add_theme_color_override("font_pressed_color",text_color)
	button.add_theme_color_override("font_disabled_color",DIM)
	button.add_theme_font_size_override("font_size",font(size_px))
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if style=="quiet":
		button.add_theme_stylebox_override("normal",box(Color.TRANSPARENT,Color.TRANSPARENT,8,8,0))
		button.add_theme_stylebox_override("disabled",box(Color.TRANSPARENT,Color.TRANSPARENT,8,8,0))
		button.add_theme_stylebox_override("hover",box(RAISED,Color.TRANSPARENT,8,8,0))
		button.add_theme_stylebox_override("pressed",box(SELECTED_BG,Color.TRANSPARENT,8,8,0))
		button.add_theme_color_override("font_color",MUTED)
		button.add_theme_color_override("font_focus_color",PALE)
		button.add_theme_color_override("font_hover_pressed_color",GOLD)
		button.add_theme_color_override("font_hover_color",GOLD)
		button.add_theme_color_override("font_pressed_color",GOLD)
		button.add_theme_color_override("font_disabled_color",DIM)

static func button(parent: Node, id: String, content: String, call: Callable, style := "normal", size_px := 16) -> Button:
	var b := Button.new()
	b.name = id
	b.text = content
	decor(b,style,size_px)
	if call.is_valid(): b.pressed.connect(call)
	parent.add_child(b)
	return b

static func typeface(l: Label, px := 16, color := PALE, wrap := false) -> void:
	l.add_theme_font_size_override("font_size",font(px))
	l.add_theme_color_override("font_color",color)
	l.add_theme_constant_override("line_spacing",1)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func label(parent: Node, content: String, px := 16, color := PALE, wrap := false) -> Label:
	var l := Label.new()
	l.text = content
	typeface(l,px,color,wrap)
	parent.add_child(l)
	return l

static func row(parent: Node, separation := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",separation)
	parent.add_child(h)
	return h

static func column(parent: Node, separation := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",separation)
	parent.add_child(v)
	return v

static func clear(parent: Node) -> void:
	for item in parent.get_children():
		parent.remove_child(item)
		item.queue_free()

static func icon(parent: Node, texture: Texture2D, pixels: int) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.custom_minimum_size = Vector2.ONE*pixels
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

const AUDIENCE := {
	"connect":["Enable Luna","Включить Луну"],"disconnect":["Go offline","Отключить"],
	"privacy":["Sending shares your prayer, spells and recent combat totals with OpenAI. Avoid private details.",
		"Отправка передаёт молитву, заклинания и итоги боя в OpenAI. Не указывай личные данные."],
	"fees":["Up to 20 calls per message. Per million tokens, US $0.10 in / $0.50 out. Storage off. Provider retention rules apply.",
		"До 20 запросов за сообщение. За млн токенов $0,10 на входе / $0,50 на выходе. Хранение выкл. Действуют правила сервиса."],
	"new":["New","Новое"],"reshape":["Reshape equipped","Изменить своё"],"counter":["Counter","Уточнить"],
	"new_context":["Describe your spell and how it should work.","Опиши своё заклинание и его действие."],
	"reshape_context":["Describe a change to your equipped spell.","Как изменить твоё заклинание?"],
	"counter_context":["What would you change in the selected offer?","Что изменить в выбранном предложении?"],
	"continue_context":["Continue editing the last valid draft.","Продолжи последний верный черновик."],
	"reply_context":["Answer the question to continue.","Ответь на вопрос, чтобы продолжить."],
	"hint":["What should appear? How should it move?","Что появится? Как оно будет двигаться?"],
	"locked":["Your binding decision is final for this visit. Shop freely or start the next wave.",
		"Выбор заклинания сделан. Можно продолжить покупки или начать волну."],
	"shorten":["Shorten before sending","Сократи текст перед отправкой"],
	"submit":["Send","Послать"],"pass":["Pass & upgrade","К улучшениям"],"keep":["Keep & upgrade","Улучшить своё"],
	"craft":["Luna is shaping your spell","Луна создаёт заклинание"],
	"checking":["Checking the spell in combat","Проверка заклинания в бою"],
	"decisions":["Decision %d of %d   /   %d corrections","Решение %d из %d   /   Исправлений %d"],
	"cancel_cost":["You can switch tabs or cancel. A sent request may still incur charges.",
		"Можно перейти к покупкам или отменить запрос. Отправленный запрос может подлежать оплате."],
	"bound":["Your equipped spell","Твоё заклинание"],"offer_title":["What will you ask of the moon?","О чём попросишь луну?"],
	"offer_rules":["One spell can stay with you through the run. Bind once per visit. Each XP level earns a choice of three upgrades.",
		"Одно заклинание остаётся с тобой до конца игры. Одна привязка за визит. За каждый уровень опыта выбери одно из трёх улучшений."],
	"offer_hint":["Enable Luna and send a wish. You can ask for changes before binding. You can also pass to spend your earned picks.",
		"Включи Луну и отправь желание. До привязки можно запросить изменения или сразу перейти к улучшениям."],
	"offline_hint":["Luna is offline. You can still spend your earned picks. A configured OpenAI connection is needed to send a prayer.",
		"Луна недоступна. Можно выбрать улучшения за уровни. Для отправки молитвы нужно настроить подключение к OpenAI."],
	"previous":["Earlier","Прежнее"],"latest":["Latest","Новое"],"bind":["Bind spell","Привязать"],
	"replace":["Confirm replacement","Заменить своё"],"happens":["What happens","Действие"],
	"when":["When","Когда"],"limits":["Limits","Пределы"],"changes":["What changes","Изменения"],
	"compare":["Other offer → this","Различия"],"less":["Hide timeline","Скрыть ход событий"],
	"more":["Show timeline","Показать ход событий"],"natural":["Actual size %d px and enlarged","Обычный размер %d пкс и крупный вид"],
	"art":["Next","Далее"],"run":["Entire run","На всю игру"],"magic":["Bound spell","Для заклинания"],
	"upgrading":["Testing upgrades in combat…","Проверяем улучшения в бою…"],
	"choosing":["Choose one free upgrade","Выбери бесплатное улучшение"],
	"settled":["Ready for the next wave","Можно начать волну"],
	"up_price":["Power %d/%d   ·   Expires on replacement","Сила %d/%d   ·   До замены заклинания"],
	"choose":["Choose","Выбрать"],"skip":["Skip this upgrade","Пропустить улучшение"]
}

static func sentence(key: String) -> String:
	var labels: Array = AUDIENCE.get(key,["—","—"])
	return labels[int(language=="ru")]

# The editor may switch cards, tabs or scenes before the next idle frame.
# Only a still-visible target in the tree may take keyboard focus.
static func focus(control: Control) -> void:
	_take_focus.call_deferred(weakref(control))

static func _take_focus(ref: WeakRef) -> void:
	var target: Control = ref.get_ref()
	if is_instance_valid(target) and target.is_inside_tree() and target.is_visible_in_tree():
		if target is Button and target.disabled: return
		target.grab_focus()
