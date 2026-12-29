# GameManager.gd — Autoload singleton
extends Node

signal wave_changed(wave_number: int)
signal player_died
signal game_won
signal boss_killed(ability: String)
signal request_shake(amount: float)
signal upgrade_earned(authority)

const TOTAL_WAVES := 20

# ─── Weapon-система ───────────────────────────────────────────────────────────
const MAX_WEAPON_SLOTS  := 6
const WEAPONS_IN_SHOP   := 4
const MAX_TIER          := 4
const COMBINE_REQUIRED  := 2
const TIER_DAMAGE_MULT    := [1.0, 1.5, 2.2, 3.2]
const TIER_COOLDOWN_MULT  := [1.0, 0.9, 0.8, 0.7]
const TIER_COST_MULT      := [1.0, 2.0, 3.5, 6.0]
const TIER_SELL_REFUND    := 0.5
const TIER_COLORS := [
	Color(0.75, 0.75, 0.75),
	Color(0.4, 0.8, 0.4),
	Color(0.4, 0.6, 1.0),
	Color(0.85, 0.5, 1.0),
]
const TIER_NAMES := ["I", "II", "III", "IV"]

const WEAPON_DEFS := [
	{
		"id": "pistol", "name": "Пистолет", "pattern": "single",
		"base_damage": 14.0, "base_cooldown": 0.83,
		"base_range": 240.0, "base_pierce": 1,
		"bullet_count": 1, "spread_deg": 0.0,
		"bullet_speed": 560.0, "bullet_lifetime": 1.6,
		"base_cost": 30, "color": Color(1.0, 0.9, 0.3),
		"icon": "res://assets/icons/weapon_pistol.png",
	},
	{
		"id": "shotgun", "name": "Дробовик", "pattern": "shotgun",
		"base_damage": 8.0, "base_cooldown": 1.4,
		"base_range": 200.0, "base_pierce": 1,
		"bullet_count": 5, "spread_deg": 30.0,
		"bullet_speed": 500.0, "bullet_lifetime": 0.6,
		"base_cost": 55, "color": Color(1.0, 0.55, 0.2),
		"icon": "res://assets/icons/weapon_shotgun.png",
	},
	{
		"id": "sniper", "name": "Снайперка", "pattern": "sniper",
		"base_damage": 55.0, "base_cooldown": 2.2,
		"base_range": 700.0, "base_pierce": 4,
		"bullet_count": 1, "spread_deg": 0.0,
		"bullet_speed": 1100.0, "bullet_lifetime": 1.4,
		"base_cost": 70, "color": Color(0.4, 0.9, 1.0),
		"icon": "res://assets/icons/weapon_sniper.png",
	},
	{
		"id": "smg", "name": "SMG", "pattern": "smg",
		"base_damage": 5.0, "base_cooldown": 0.20,
		"base_range": 220.0, "base_pierce": 1,
		"bullet_count": 1, "spread_deg": 10.0,
		"bullet_speed": 620.0, "bullet_lifetime": 0.8,
		"base_cost": 55, "color": Color(0.95, 0.95, 0.4),
		"icon": "res://assets/icons/weapon_smg.png",
	},
	{
		"id": "flamer", "name": "Огнемёт", "pattern": "smg",
		"base_damage": 4.0, "base_cooldown": 0.10,
		"base_range": 160.0, "base_pierce": 3,
		"bullet_count": 1, "spread_deg": 20.0,
		"bullet_speed": 380.0, "bullet_lifetime": 0.4,
		"base_cost": 60, "color": Color(1.0, 0.4, 0.1),
		"icon": "res://assets/icons/weapon_flamer.png",
	},
	{
		"id": "minigun", "name": "Миниган", "pattern": "smg",
		"base_damage": 6.0, "base_cooldown": 0.14,
		"base_range": 260.0, "base_pierce": 1,
		"bullet_count": 1, "spread_deg": 6.0,
		"bullet_speed": 700.0, "bullet_lifetime": 0.8,
		"base_cost": 65, "color": Color(0.8, 0.8, 0.85),
		"icon": "res://assets/icons/weapon_minigun.png",
	},
]

var wave: int = 1
var game_state: String = "title"

# ─── Персонажи ────────────────────────────────────────────────────────────────
# mods — модификаторы статов, применяются поверх базовых при reset().
# Поддерживаемые ключи: max_hp, armor, speed, damage_pct, attack_speed_pct,
# range_pct, pierce_bonus, lifesteal, dodge, materials_pct.
const CHARACTER_DEFS := [
	{
		"id": "balanced", "name": "Универсал",
		"desc": "Классический картофель. Без бонусов, но и без слабостей.",
		"tint": Color(1.0, 1.0, 1.0),
		"mods": {},
		"start_weapon": "pistol",
	},
	{
		"id": "tank", "name": "Танк",
		"desc": "Живучий, но медлительный. Любит впитывать урон лицом.",
		"tint": Color(0.55, 0.65, 0.85),
		"mods": {"max_hp": 40, "armor": 4, "speed": -25.0},
		"start_weapon": "pistol",
	},
	{
		"id": "gunner", "name": "Скорострел",
		"desc": "Стеклянная пушка: поливает свинцом, но хрупкий.",
		"tint": Color(1.0, 0.9, 0.35),
		"mods": {"attack_speed_pct": 0.25, "damage_pct": 0.10, "max_hp": -20},
		"start_weapon": "smg",
	},
	{
		"id": "marksman", "name": "Стрелок",
		"desc": "Бьёт далеко и больно, но перезаряжается дольше.",
		"tint": Color(0.45, 0.9, 1.0),
		"mods": {"range_pct": 0.40, "damage_pct": 0.30, "attack_speed_pct": -0.25},
		"start_weapon": "sniper",
	},
	{
		"id": "leech", "name": "Вампир",
		"desc": "Пьёт жизнь из врагов. Чем больше урона — тем больше HP.",
		"tint": Color(0.9, 0.35, 0.45),
		"mods": {"lifesteal": 0.12, "max_hp": -10},
		"start_weapon": "pistol",
	},
	{
		"id": "speedy", "name": "Спринтер",
		"desc": "Быстрый и увертливый. Здоровья — на один укус.",
		"tint": Color(0.5, 1.0, 0.6),
		"mods": {"speed": 60.0, "dodge": 0.08, "max_hp": -20},
		"start_weapon": "pistol",
	},
	{
		"id": "berserk", "name": "Берсерк",
		"desc": "Огромный урон, но броня в минусе — каждый удар больнее.",
		"tint": Color(1.0, 0.5, 0.3),
		"mods": {"damage_pct": 0.30, "attack_speed_pct": 0.10, "armor": -3},
		"start_weapon": "shotgun",
	},
	{
		"id": "lucky", "name": "Счастливчик",
		"desc": "Враги роняют больше материалов. Сам бьёт слабее.",
		"tint": Color(0.75, 0.55, 1.0),
		"mods": {"materials_pct": 0.50, "damage_pct": -0.10},
		"start_weapon": "pistol",
	},
]

const Campaign := preload("res://scripts/campaign/MapRules.gd")
const PILGRIMS := [
	{"id":"pilgrim","name":"Pilgrim","desc":"A steadfast seeker.","tint":Color.WHITE,"mods":{}},
	{"id":"warden","name":"Warden","desc":"A shield of faith.","tint":Color.WHITE,"mods":{"max_hp":30,"armor":3,"speed":-20.0}},
	{"id":"emberbound","name":"Emberbound","desc":"Fury in fragile flesh.","tint":Color.WHITE,"mods":{"speed":25.0,"max_hp":-10}},
	{"id":"seer","name":"Seer","desc":"Elusive and perceptive.","tint":Color.WHITE,"mods":{"dodge":0.07,"max_hp":-8}},
	{"id":"penitent","name":"Penitent","desc":"The burden is heavy.","tint":Color.WHITE,"mods":{"armor":5,"max_hp":-18}},
	{"id":"nomad","name":"Nomad","desc":"Outrun the darkness.","tint":Color.WHITE,"mods":{"speed":45.0,"max_hp":-22}},
	{"id":"thorn","name":"Thorn","desc":"Survive by sacrifice.","tint":Color.WHITE,"mods":{"max_hp":20,"dodge":0.04,"speed":-10.0}},
	{"id":"fateweaver","name":"Fateweaver","desc":"Collect the threads of chance.","tint":Color.WHITE,"mods":{"materials_pct":0.40,"max_hp":-15}},
	{"id":"moonward","name":"Moonward","desc":"A sanctuary that walks slowly.","tint":Color.WHITE,"mods":{"max_hp":20,"armor":2,"dodge":0.08,"speed":-35.0},"requires":"cloister"},
	{"id":"ash_courier","name":"Ash Courier","desc":"Fast offerings, fragile flesh.","tint":Color.WHITE,"mods":{"speed":35.0,"materials_pct":0.20,"max_hp":-25},"requires":"foundry"},
	{"id":"starbound","name":"Starbound","desc":"Riches and evasion, little vitality.","tint":Color.WHITE,"mods":{"materials_pct":0.35,"dodge":0.10,"max_hp":-30,"speed":-10.0},"requires":"observatory"}
]
var fidelity_mode := false
var selected_offline_practice:=false
var run_offline_practice:=false
const CAMPAIGN_REALMS := ["cloister","foundry","observatory"]
const CAMPAIGN_PROGRESS_PATH := "user://campaign-progress-v1.cfg"
const Chronicle:=preload("res://scripts/campaign/PilgrimChronicle.gd")
const ProgressStore:=preload("res://scripts/campaign/CampaignProgressStore.gd")
var _campaign_revision:=0
var _campaign_writable:=true
var campaign_progress_warning:=""
var selected_map := "cloister"
var selected_difficulty := "normal"
var run_map := "cloister"
var run_difficulty := "normal"
var run_pilgrim:="pilgrim"
var chronicle:Dictionary=Chronicle.empty()
var last_chronicle_marks:Array=[]
var last_chronicle_save_failed:=false
var campaign_vigil_completed:=false
var _terminal_chronicle_receipt:Dictionary={}
var _recorded_chronicle_run:=-1
var completed_maps: Array = []
var hard_completed_maps: Array = []
var _recorded_campaign_run := -1
var last_unlock := ""
var selected_character: String = "balanced"

func character_roster() -> Array:
	return PILGRIMS if fidelity_mode else CHARACTER_DEFS

func map_unlocked(id: String) -> bool:
	return id in CAMPAIGN_REALMS and Campaign.unlocked(id, completed_maps)

func hard_unlocked(id:String) -> bool:
	return map_unlocked(id) and id in completed_maps

func is_hard_mode() -> bool:
	return fidelity_mode and run_difficulty=="hard"

func character_unlocked(id:String) -> bool:
	var ch:=get_character_def(id)
	if ch.is_empty(): return false
	return not fidelity_mode or not ch.has("requires") or ch.requires in completed_maps

func explicit_fidelity_test() -> bool:
	return "--fidelity-test" in OS.get_cmdline_user_args()

func select_offline_practice(value:bool) -> bool:
	if not fidelity_mode or game_state!="title":return false
	selected_offline_practice=value
	return true

func is_offline_practice() -> bool:
	return fidelity_mode and run_offline_practice

func select_campaign_map(id:String) -> bool:
	if not fidelity_mode or game_state!="title" or not map_unlocked(id): return false
	if selected_map!=id:selected_difficulty="normal"
	selected_map=id
	if not hard_unlocked(id): selected_difficulty="normal"
	return true

func select_campaign_difficulty(mode:String) -> bool:
	if not fidelity_mode or game_state!="title" or mode not in ["normal","hard"]: return false
	if mode=="hard" and not hard_unlocked(selected_map): return false
	selected_difficulty=mode
	return true

func select_campaign_character(id:String) -> bool:
	if not fidelity_mode or game_state!="title" or not character_unlocked(id): return false
	selected_character=id
	return true

func validate_campaign_selection() -> void:
	if not fidelity_mode: return
	if not map_unlocked(selected_map): selected_map="cloister"
	if selected_difficulty not in ["normal","hard"] or (selected_difficulty=="hard" and not hard_unlocked(selected_map)): selected_difficulty="normal"
	if not character_unlocked(selected_character): selected_character="pilgrim"

func _validated_clear_list(raw:Variant) -> Array:
	var records:=[]
	if raw is Array:
		for id in raw:
			if id is String and id in CAMPAIGN_REALMS and id not in records: records.append(id)
	return records

func load_campaign_progress() -> void:
	# The autoload starts before legacy/fidelity profile selection. Read a
	# recovered valid copy, but do not mutate a file merely on startup.
	var result:=ProgressStore.load_progress(CAMPAIGN_PROGRESS_PATH,false)
	completed_maps=result.normal.duplicate()
	hard_completed_maps=result.hard.duplicate()
	chronicle=result.chronicle.duplicate(true)
	_campaign_revision=result.revision
	_campaign_writable=result.writable
	campaign_progress_warning=result.warning
	validate_campaign_selection()

func complete_map(persist:=true) -> bool:
	last_unlock=""
	# The production final Guardian signal transitions through leave_fight("win").
	# A visit, title, loss, earlier trial or repeated signal cannot award progress.
	if not fidelity_mode or game_state!="win" or wave!=TOTAL_WAVES or _recorded_campaign_run==run_id or not map_unlocked(run_map): return false
	if run_difficulty not in ["normal","hard"] or (run_difficulty=="hard" and not hard_unlocked(run_map)): return false
	_recorded_campaign_run=run_id
	var unlocked_messages:=PackedStringArray()
	var was_locked:=not map_unlocked("observatory")
	if run_difficulty=="hard":
		if run_map not in hard_completed_maps:
			hard_completed_maps.append(run_map)
			unlocked_messages.append("Hard vigil mastered!")
	elif run_map not in completed_maps:
		completed_maps.append(run_map)
		unlocked_messages.append("Hard mode unlocked for this realm!")
		for ch in PILGRIMS:
			if ch.get("requires","")==run_map: unlocked_messages.append(ch.name+" unlocked!")
	if was_locked and map_unlocked("observatory"): unlocked_messages.append("Eclipse Observatory unlocked!")
	if persist and not _save_campaign_progress(): unlocked_messages.append("Progress could not be saved.")
	last_unlock=" ".join(unlocked_messages)
	return true

func _save_campaign_progress()->bool:
	if not _campaign_writable:
		if campaign_progress_warning.is_empty():campaign_progress_warning="Progress is read-only. Existing files were preserved."
		return false
	var result:=ProgressStore.save_progress(CAMPAIGN_PROGRESS_PATH,completed_maps,hard_completed_maps,chronicle,_campaign_revision)
	campaign_progress_warning=result.warning
	_campaign_writable=result.writable
	if not result.ok:return false
	_campaign_revision=result.revision
	completed_maps=result.normal.duplicate()
	hard_completed_maps=result.hard.duplicate()
	chronicle=result.chronicle.duplicate(true)
	return true

func record_chronicle(relic:bool)->bool:
	# Only the live fight-to-terminal transition stamps this run receipt.
	# Merely displaying a result screen or re-entering the title cannot write.
	if not fidelity_mode or game_state not in ["win","gameover"] or _recorded_chronicle_run==run_id or _terminal_chronicle_receipt.is_empty():return false
	var terminal:Dictionary=_terminal_chronicle_receipt
	if terminal.run!=run_id or terminal.generation+1!=wave_id or terminal.state!=game_state or terminal.wave!=wave or terminal.realm!=run_map or terminal.mode!=run_difficulty or terminal.pilgrim!=run_pilgrim:return false
	if not map_unlocked(run_map) or (run_difficulty=="hard" and not hard_unlocked(run_map)):return false
	var won:=game_state=="win"
	if won and _recorded_campaign_run!=run_id:return false
	var trials:=wave if won else wave-1
	var result:=Chronicle.record_terminal(chronicle,run_map,run_difficulty,trials,won,run_pilgrim,relic,resonance_discoveries,campaign_vigil_completed)
	if not result.accepted:return false
	_recorded_chronicle_run=run_id
	_terminal_chronicle_receipt.clear()
	chronicle=result.state
	last_chronicle_marks=result.new_marks
	last_chronicle_save_failed=not _save_campaign_progress()
	return true

func campaign_prayer_available()->bool:
	return fidelity_mode and (run_offline_practice or (book.pending()==0 and int(player_stats.materials)>=book.binding_price()))

func campaign_market_available()->bool:
	if not fidelity_mode or not book.has_attack() or book.pending()>0:return false
	for item in BODY_UPGRADES:
		if item.id in ["max_hp","armor","speed","dodge"] and get_body_upgrade_level(item.id)<item.max_level and int(player_stats.materials)>=int(item.cost)+floori(get_body_upgrade_level(item.id)*item.cost/3.0):return true
	if not campaign_gift_choice().is_empty():return false
	for gift in campaign_gift_offers():
		if gift.id not in campaign_gifts_owned and int(player_stats.materials)>=int(gift.cost) and (gift.id!="pilgrim_balm" or float(player_stats.hp)<float(player_stats.max_hp)):return true
	return false

func return_from_altar()->bool:
	if not fidelity_mode or run_offline_practice or game_state!="shop" or not visit_open or book.pending()>0:return false
	book.close()
	visit_open=false
	game_state="interlude"
	return true

func open_altar_visit() -> bool:
	if not fidelity_mode or game_state!="interlude" or visit_open: return false
	leave_fight("shop")
	return true

# Базовые статы персонажа
var player_stats := {
	"max_hp":       100,
	"hp":           100,
	"armor":        0,
	"speed":        200.0,
	"damage":       0,           # legacy для совместимости, не используется в выстреле
	"attack_speed": 0.0,         # legacy
	"range":        0.0,         # legacy
	"pierce":       0,           # legacy
	# Новые модификаторы оружий
	"damage_pct":       0.0,
	"attack_speed_pct": 0.0,
	"range_pct":        0.0,
	"pierce_bonus":     0,
	"lifesteal":    0.0,
	"dodge":        0.0,
	"materials_pct": 0.0,
	"level":        1,
	"xp":           0,
	"xp_next":      30,
	"materials":    0,
	"total_kills":  0,
	"total_damage": 0.0,
}

var body_upgrades := {}
var owned_items: Array[Dictionary] = []
const RunGifts:=preload("res://scripts/campaign/RunGifts.gd")
var campaign_gifts_owned:Array[String]=[]
var campaign_gift_chapters:Dictionary={}
var _campaign_gift_pages:Dictionary={}
var _last_guardian_gift_wave:=-1
var resonance_discoveries:Array[String]=[]
var resonance_counts:Dictionary={}

var player_weapons: Array[Dictionary] = []   # {def_id, tier}

# ─── Описание прокачек тела (теперь все % бонусы) ────────────────────────────
const BODY_UPGRADES := [
	{"id": "max_hp",       "name": "Макс. HP",      "desc": "+20 макс. HP",          "cost": 20, "max_level": 10, "icon": "res://assets/icons/upg_max_hp.png"},
	{"id": "armor",        "name": "Броня",         "desc": "+2 брони",              "cost": 25, "max_level": 10, "icon": "res://assets/icons/upg_armor.png"},
	{"id": "speed",        "name": "Скорость",      "desc": "+20 скорости",          "cost": 15, "max_level": 10, "icon": "res://assets/icons/upg_speed.png"},
	{"id": "damage",       "name": "Урон",          "desc": "+8% урон всем оружиям", "cost": 20, "max_level": 15, "icon": "res://assets/icons/upg_damage.png"},
	{"id": "attack_speed", "name": "Скор. атаки",   "desc": "+10% скор. атаки",      "cost": 25, "max_level": 10, "icon": "res://assets/icons/upg_attack_speed.png"},
	{"id": "range",        "name": "Дальность",     "desc": "+15% дальности",       "cost": 15, "max_level": 10, "icon": "res://assets/icons/upg_range.png"},
	{"id": "pierce",       "name": "Пробитие",      "desc": "+1 пробитие",          "cost": 30, "max_level": 5,  "icon": "res://assets/icons/upg_pierce.png"},
	{"id": "lifesteal",    "name": "Жизнекража",    "desc": "+4% жизнекражи",       "cost": 35, "max_level": 5,  "icon": "res://assets/icons/upg_lifesteal.png"},
	{"id": "dodge",        "name": "Уклонение",     "desc": "+5% шанс уклонения",   "cost": 30, "max_level": 4,  "icon": "res://assets/icons/upg_dodge.png"},
]

# ─── Аксессуары (бывшие SHOP_ITEMS — только пассивные бонусы) ────────────────
const SHOP_ITEMS := [
	{"id": "boots",   "type": "accessory", "name": "Сапоги",         "desc": "+50 скорости",                  "cost": 30, "rarity": 1, "icon": "res://assets/icons/acc_boots.png",
		"stats": {"speed": 50.0}},
	{"id": "gloves",  "type": "accessory", "name": "Перчатки",       "desc": "+8% урон",                      "cost": 30, "rarity": 1, "icon": "res://assets/icons/acc_gloves.png",
		"stats": {"damage_pct": 0.08}},
	{"id": "medkit",  "type": "accessory", "name": "Аптечка",        "desc": "+40 макс. HP, +40 HP",          "cost": 35, "rarity": 1, "icon": "res://assets/icons/acc_medkit.png",
		"stats": {"max_hp": 40, "hp_heal": 40}},
	{"id": "vampire", "type": "accessory", "name": "Вампир",         "desc": "+8% жизнекражи",                "cost": 45, "rarity": 2, "icon": "res://assets/icons/acc_vampire.png",
		"stats": {"lifesteal": 0.08}},
	{"id": "shield",  "type": "accessory", "name": "Щит",            "desc": "+5 брони",                      "cost": 40, "rarity": 2, "icon": "res://assets/icons/acc_shield.png",
		"stats": {"armor": 5}},
	{"id": "ring",    "type": "accessory", "name": "Кольцо силы",    "desc": "+12% урон, +10 макс. HP",       "cost": 50, "rarity": 2, "icon": "res://assets/icons/acc_ring.png",
		"stats": {"damage_pct": 0.12, "max_hp": 10}},
	{"id": "amulet",  "type": "accessory", "name": "Амулет",         "desc": "+10% скор. атаки, +30 скорости","cost": 50, "rarity": 2, "icon": "res://assets/icons/acc_amulet.png",
		"stats": {"attack_speed_pct": 0.10, "speed": 30.0}},
	{"id": "scope",   "type": "accessory", "name": "Прицел",         "desc": "+25% дальности, +1 пробитие",   "cost": 55, "rarity": 2, "icon": "res://assets/icons/acc_scope.png",
		"stats": {"range_pct": 0.25, "pierce_bonus": 1}},
	{"id": "clover",  "type": "accessory", "name": "Клевер",         "desc": "+10% уклонение",                "cost": 55, "rarity": 3, "icon": "res://assets/icons/acc_clover.png",
		"stats": {"dodge": 0.10}},
	{"id": "crown",   "type": "accessory", "name": "Корона",         "desc": "+20% урон, +5 брони",           "cost": 70, "rarity": 3, "icon": "res://assets/icons/acc_crown.png",
		"stats": {"damage_pct": 0.20, "armor": 5}},
]

# Serial numbers belong to a single wave. Callbacks always carry the generation
# as well, so a delayed hit can never resolve against a reused serial.
var book := preload("res://scripts/spells/Grimoire.gd").new()
var reduced_motion := false
var run_id := 0
var run_seed := 0
var wave_id := 0
var visit_id := 0
var visit_open := false
var visual_rng := RandomNumberGenerator.new()
var enemies: Dictionary = {}
var material_drops := {}
var material_positions := {}
var _drop_serial := 0

func track_material(drop: Node2D) -> int:
	_drop_serial += 1
	material_drops[_drop_serial] = drop
	material_positions[_drop_serial] = drop.global_position
	return _drop_serial

func forget_material(id: int, drop: Node2D) -> void:
	if material_drops.get(id)!=drop: return
	material_drops.erase(id)
	material_positions.erase(id)

var _serial := 0
var active_tick := 0
# Real living population is the authority, not the number of warning markers.
const CAMPAIGN_ENEMY_CAP := 55
var guardian_reserved := false
var guardian_overtime := false
var campaign_ordinary_kills:=0
var campaign_clearing:=false

func campaign_enemy_cap() -> int:
	if not fidelity_mode or wave not in [5,10,15,20]: return CAMPAIGN_ENEMY_CAP
	return int({"cloister":26,"foundry":32,"observatory":38}.get(selected_map,26))

func campaign_spawn_room(boss:=false) -> int:
	if not fidelity_mode: return 2147483647
	return maxi(0,campaign_enemy_cap()-enemies.size()-int(guardian_reserved and not boss))

func campaign_summon_room() -> int:
	if not fidelity_mode: return 3
	var existing:=0
	for enemy in enemies.values():
		if is_instance_valid(enemy) and enemy.guardian_summoned: existing+=1
	var max_active:=3 if guardian_overtime else 6
	var burst:=1 if guardian_overtime else 2
	return mini(burst,mini(campaign_spawn_room(),maxi(0,max_active-existing)))

var arena_facts := []
var recovery := []
var grid := preload("res://scripts/spells/SpatialIndex.gd").new()

func next_serial() -> int:
	_serial += 1
	return _serial

func _clear_wave() -> void:
	campaign_ordinary_kills=0
	campaign_clearing=false
	guardian_reserved=false
	guardian_overtime=false
	grid.clear()
	material_drops.clear()
	material_positions.clear()
	_drop_serial = 0
	arena_facts.clear()
	enemies.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Explicit command-line practice/test launch only. A missing provider
	# or a disconnected credential never changes normal campaign mode.
	selected_offline_practice="--offline-test" in OS.get_cmdline_user_args() or explicit_fidelity_test()
	load_campaign_progress()

func begin_fight() -> void:
	wave_id += 1
	_serial = 0
	_clear_wave()
	guardian_reserved=fidelity_mode and wave in [5,10,15,20]
	game_state = "fight"
	if guardian_reserved and _last_guardian_gift_wave!=wave:
		_last_guardian_gift_wave=wave
		_campaign_gift_heal("guardian_heal")

func live(generation: int) -> bool:
	return game_state == "fight" and wave_id == generation

func register_enemy(enemy: Node) -> int:
	if fidelity_mode and campaign_spawn_room(enemy.is_boss)<=0: return 0
	if fidelity_mode and enemy.is_boss: guardian_reserved=false
	_serial += 1
	enemies[_serial] = enemy
	arena_facts.append({"kind": "birth", "enemy": _serial, "pos": enemy.global_position,
		"boss": enemy.is_boss, "credit": "arena", "time": active_tick})
	return _serial

func leave_fight(state: String) -> void:
	if fidelity_mode and game_state=="fight" and state in ["win","gameover"] and _terminal_chronicle_receipt.is_empty() and _recorded_chronicle_run!=run_id:
		_terminal_chronicle_receipt={"run":run_id,"generation":wave_id,"state":state,"wave":wave,"realm":run_map,"mode":run_difficulty,"pilgrim":run_pilgrim}
	game_state = state
	wave_id += 1
	_clear_wave()
	if state == "shop":
		visit_id += 1
		visit_open = true
		book.enter(visit_id)
	elif state in ["gameover", "win"]:
		book.reset(run_id, run_seed)

func close_visit() -> bool:
	if not visit_open or game_state != "shop":
		return false
	# Normal connected campaign cannot progress around the UI check.
	# Controlled offline authority fixtures may close a test visit.
	if fidelity_mode and not run_offline_practice and (not book.has_attack() or book.pending()>0):return false
	visit_open = false
	book.close()
	return true

func reset() -> void:
	if fidelity_mode:
		validate_campaign_selection()
		run_map=selected_map
		run_difficulty=selected_difficulty
		run_pilgrim=selected_character
		run_offline_practice=selected_offline_practice
	else:
		run_difficulty="normal"
		run_offline_practice=false
	_terminal_chronicle_receipt.clear()
	last_chronicle_marks.clear()
	last_chronicle_save_failed=false
	campaign_vigil_completed=false
	guardian_reserved=false
	guardian_overtime=false
	run_id += 1
	active_tick = 0
	recovery.clear()
	run_seed = randi()
	visit_id = 0
	book.reset(run_id, run_seed)
	if fidelity_mode: book.enable_loadout(run_offline_practice)
	wave_id += 1
	visit_open = false
	enemies.clear()
	wave = 1
	body_upgrades = {}
	owned_items = []
	campaign_gifts_owned.clear()
	campaign_gift_chapters.clear()
	_campaign_gift_pages.clear()
	_last_guardian_gift_wave=-1
	resonance_discoveries.clear()
	resonance_counts.clear()
	player_weapons = []
	player_stats = {
		"max_hp":       100,
		"hp":           100,
		"armor":        0,
		"speed":        200.0,
		"damage":       0,
		"attack_speed": 0.0,
		"range":        0.0,
		"pierce":       0,
		"damage_pct":       0.0,
		"attack_speed_pct": 0.0,
		"range_pct":        0.0,
		"pierce_bonus":     0,
		"lifesteal":    0.0,
		"dodge":        0.0,
		"materials_pct": 0.0,
		"level":        1,
		"xp":           0,
		"xp_next":      30,
		"materials":    0,
		"total_kills":  0,
		"total_damage": 0.0,
	}
	# The standard connected campaign front-loads its first earned
	# decision. An actual shrine alone remains insufficient; normal XP
	# from at least one defeat is still needed. Practice, Hard and legacy
	# preserve their historical thresholds.
	if fidelity_mode and not run_offline_practice and run_difficulty=="normal":player_stats.xp_next=20
	# Применяем трейты выбранного персонажа
	var ch := get_selected_character()
	_apply_stat_mods(ch.get("mods", {}))
	player_stats["hp"] = float(player_stats["max_hp"])
	if not fidelity_mode: add_weapon(String(ch.get("start_weapon", "pistol")), 1)

# ─── Персонажи: API ──────────────────────────────────────────────────────────
func get_character_def(char_id: String) -> Dictionary:
	for c in character_roster():
		if c["id"] == char_id:
			return c
	return {}

func get_selected_character() -> Dictionary:
	var ch := get_character_def(selected_character)
	if ch.is_empty() or (fidelity_mode and not character_unlocked(selected_character)):
		return character_roster()[0]
	return ch

func get_body_upgrade_level(stat_id: String) -> int:
	return body_upgrades.get(stat_id, 0)

# Универсальное применение модификаторов статов (персонажи, аксессуары)
func _apply_stat_mods(mods: Dictionary) -> void:
	var s := player_stats
	for key in mods:
		match String(key):
			"max_hp":           s["max_hp"] = int(s["max_hp"]) + int(mods[key])
			"armor":            s["armor"]  = int(s["armor"]) + int(mods[key])
			"speed":            s["speed"]  = float(s["speed"]) + float(mods[key])
			"damage_pct":       s["damage_pct"] = float(s["damage_pct"]) + float(mods[key])
			"attack_speed_pct": s["attack_speed_pct"] = float(s["attack_speed_pct"]) + float(mods[key])
			"range_pct":        s["range_pct"] = float(s["range_pct"]) + float(mods[key])
			"pierce_bonus":     s["pierce_bonus"] = int(s["pierce_bonus"]) + int(mods[key])
			"lifesteal":        s["lifesteal"] = float(s["lifesteal"]) + float(mods[key])
			"dodge":            s["dodge"]  = minf(float(s["dodge"]) + float(mods[key]), 0.80)
			"materials_pct":    s["materials_pct"] = float(s["materials_pct"]) + float(mods[key])

func apply_body_upgrade(upgrade: Dictionary) -> void:
	var sid: String = upgrade["id"]
	body_upgrades[sid] = get_body_upgrade_level(sid) + 1
	var s := player_stats
	match sid:
		"max_hp":       s["max_hp"] = int(s["max_hp"]) + 20; s["hp"] = float(s["hp"]) + 20.0
		"armor":        s["armor"]  = int(s["armor"]) + 2
		"speed":        s["speed"]  = float(s["speed"]) + 20.0
		"damage":       s["damage_pct"]       = float(s["damage_pct"]) + 0.08
		"attack_speed": s["attack_speed_pct"] = float(s["attack_speed_pct"]) + 0.10
		"range":        s["range_pct"]        = float(s["range_pct"]) + 0.15
		"pierce":       s["pierce_bonus"]     = int(s["pierce_bonus"]) + 1
		"lifesteal":    s["lifesteal"] = float(s["lifesteal"]) + 0.04
		"dodge":        s["dodge"]  = minf(float(s["dodge"]) + 0.05, 0.80)

func apply_shop_item(item: Dictionary) -> void:
	owned_items.append(item)
	var stats: Dictionary = item.get("stats", {})
	# Increase capacity first so the medkit can fill its added health.
	_apply_stat_mods(stats)
	if stats.has("hp_heal"):
		player_stats["hp"] = minf(float(player_stats["hp"]) + float(stats["hp_heal"]), float(player_stats["max_hp"]))

# The campaign market has a run-owned chapter page, never a UI-generated
# price or a global-RNG reroll. Definitions are canonical lookup by ID.
func campaign_gift_chapter() -> int:
	return RunGifts.chapter(wave)

func campaign_gift_offers() -> Array:
	if not fidelity_mode or not book.loadout_mode: return []
	var ch:=campaign_gift_chapter()
	if not _campaign_gift_pages.has(ch):
		_campaign_gift_pages[ch]=RunGifts.offers(run_seed,ch,campaign_gifts_owned)
	return _campaign_gift_pages[ch].duplicate(true)

func campaign_gift_choice() -> String:
	return campaign_gift_chapters.get(campaign_gift_chapter(),"")

func campaign_gift_block_reason(id:String) -> String:
	if not fidelity_mode or not book.loadout_mode or not visit_open or game_state!="shop": return "closed"
	if not campaign_gift_choice().is_empty(): return "chapter_claimed"
	if id in campaign_gifts_owned: return "owned"
	var offer:=RunGifts.definition(id)
	if offer.is_empty() or not campaign_gift_offers().any(func(g):return g.id==id): return "not_offered"
	if int(player_stats.materials)<int(offer.cost): return "unaffordable"
	if id=="pilgrim_balm" and float(player_stats.hp)>=float(player_stats.max_hp): return "full_health"
	return ""

func buy_campaign_gift(id:String,expected_run:int,expected_visit:int) -> bool:
	# Run/visit and canonical offered ID are mandatory; no caller-supplied
	# stats or prices. Validate before mutating, then commit exactly once.
	if expected_run!=run_id or expected_visit!=visit_id or not campaign_gift_block_reason(id).is_empty(): return false
	var gift:=RunGifts.definition(id)
	var ch:=campaign_gift_chapter()
	player_stats.materials-=int(gift.cost)
	campaign_gifts_owned.append(id)
	campaign_gift_chapters[ch]=id
	_apply_stat_mods(gift.stats)
	# A maximum-HP tradeoff cannot hurt beyond its declared capacity limit.
	player_stats.hp=minf(float(player_stats.max_hp),float(player_stats.hp)+float(gift.get("heal",0)))
	return true

func _campaign_gift_heal(effect:String) -> void:
	if not fidelity_mode: return
	var extra:=0
	for id in campaign_gifts_owned: extra+=int(RunGifts.definition(id).get(effect,0))
	if extra>0: player_stats.hp=minf(float(player_stats.max_hp),float(player_stats.hp)+float(extra))

# Run-local discovery names only, never raw wishes, inferred recipes or
# persistent power. Called after actual campaign-owned physical effect.
func record_daring_vigil(expected_run:int,expected_wave:int)->bool:
	# One paid run-local optional objective. The native director calls only
	# after its physical six-second state machine has committed completion.
	if not fidelity_mode or run_id!=expected_run or not live(expected_wave) or run_map!="cloister" or wave%5!=3 or campaign_vigil_completed:return false
	campaign_vigil_completed=true
	add_xp(6)
	return true

func record_resonance(id:String,expected_run:int,expected_wave:int)->bool:
	if not fidelity_mode or run_id!=expected_run or not live(expected_wave) or id not in ["moon_ferry","last_address"]:return false
	if id not in resonance_discoveries:resonance_discoveries.append(id)
	resonance_counts[id]=int(resonance_counts.get(id,0))+1
	return true

func get_wave_duration() -> float:
	if fidelity_mode: return Campaign.duration(selected_map,wave)
	return minf(20.0 + float(wave) * 3.0, 60.0)

func get_spawn_interval() -> float:
	if fidelity_mode: return Campaign.spawn_interval(selected_map,wave)
	return maxf(0.3, 1.2 - float(wave) * 0.04)

func next_xp_threshold(level:int,previous:int)->int:
	if fidelity_mode and not run_offline_practice and run_difficulty=="normal":
		# Rejoin the original integer thresholds from level four onward.
		if level in [2,3,4]:return {2:34,3:50,4:81}[level]
	return int(float(previous)*1.4)

func add_xp(amount: int) -> void:
	if game_state!="fight" or amount<=0: return
	player_stats["xp"] += amount
	while player_stats["xp"] >= player_stats["xp_next"]:
		player_stats["xp"] -= player_stats["xp_next"]
		player_stats["level"] += 1
		if book.earn_level(player_stats["level"]) and book.pending()==1 and book.equipped!=null and (fidelity_mode or wave<TOTAL_WAVES):
			upgrade_earned.emit(book)
		player_stats["xp_next"] = next_xp_threshold(player_stats["level"],player_stats["xp_next"])
		player_stats["max_hp"] = int(player_stats["max_hp"]) + 5
		player_stats["hp"] = minf(float(player_stats["hp"]) + 10.0, float(player_stats["max_hp"]))
		_campaign_gift_heal("level_heal")
		AudioBus.play("level_up")

# ─── Weapon API ──────────────────────────────────────────────────────────────

func get_weapon_def(def_id: String) -> Dictionary:
	for w in WEAPON_DEFS:
		if w["id"] == def_id:
			return w
	return {}

func add_weapon(def_id: String, tier: int = 1) -> bool:
	if fidelity_mode: return false
	if player_weapons.size() >= MAX_WEAPON_SLOTS:
		return false
	if get_weapon_def(def_id).is_empty():
		return false
	player_weapons.append({"def_id": def_id, "tier": clampi(tier, 1, MAX_TIER)})
	return true

func remove_weapon(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= player_weapons.size():
		return {}
	var w: Dictionary = player_weapons[slot_index]
	player_weapons.remove_at(slot_index)
	return w

func can_combine(def_id: String, tier: int) -> bool:
	if tier >= MAX_TIER:
		return false
	var count := 0
	for w in player_weapons:
		if w["def_id"] == def_id and int(w["tier"]) == tier:
			count += 1
			if count >= COMBINE_REQUIRED:
				return true
	return false

func combine_weapons(def_id: String, tier: int) -> bool:
	if not can_combine(def_id, tier):
		return false
	var removed := 0
	var i := 0
	while i < player_weapons.size() and removed < COMBINE_REQUIRED:
		var w: Dictionary = player_weapons[i]
		if w["def_id"] == def_id and int(w["tier"]) == tier:
			player_weapons.remove_at(i)
			removed += 1
		else:
			i += 1
	player_weapons.append({"def_id": def_id, "tier": tier + 1})
	return true

func get_weapon_sell_price(weapon: Dictionary) -> int:
	var def := get_weapon_def(String(weapon.get("def_id", "")))
	if def.is_empty():
		return 0
	var t := clampi(int(weapon.get("tier", 1)), 1, MAX_TIER)
	var full_price := float(def["base_cost"]) * float(TIER_COST_MULT[t - 1])
	return int(round(full_price * TIER_SELL_REFUND))

func get_weapon_buy_price(def_id: String, tier: int) -> int:
	var def := get_weapon_def(def_id)
	if def.is_empty():
		return 0
	var t := clampi(tier, 1, MAX_TIER)
	return int(round(float(def["base_cost"]) * float(TIER_COST_MULT[t - 1])))

# Predict the exact gap between volleys at 60 Hz with a foe in range.
# Match the player's repeated subtraction, including floating-point edges.
static func _fire_ticks(cooldown: float) -> int:
	var ticks := 0
	while cooldown>0.0:
		ticks += 1
		cooldown -= 1.0/60.0
	return ticks

func fire_intervals(points: int) -> Array:
	var result := []
	for weapon in player_weapons:
		var now := get_weapon_effective_stats(weapon)
		if now.is_empty(): continue
		var later := get_weapon_effective_stats(weapon,points/100.0)
		result.append([now.def_id,_fire_ticks(now.cooldown),_fire_ticks(later.cooldown)])
	return result

func get_weapon_effective_stats(weapon: Dictionary, bonus := 0.0) -> Dictionary:
	var def := get_weapon_def(String(weapon.get("def_id", "")))
	if def.is_empty():
		return {}
	var tier := clampi(int(weapon.get("tier", 1)), 1, MAX_TIER)
	var dmg_mult: float = TIER_DAMAGE_MULT[tier - 1]
	var cd_mult: float  = TIER_COOLDOWN_MULT[tier - 1]
	var s := player_stats
	var damage := float(def["base_damage"]) * dmg_mult * (1.0 + float(s["damage_pct"]))
	var cooldown := float(def["base_cooldown"]) * cd_mult / (1.0 + (float(s["attack_speed_pct"]) + bonus))
	var rng := float(def["base_range"]) * (1.0 + float(s["range_pct"]))
	var pierce := int(def["base_pierce"]) + int(s["pierce_bonus"])
	return {
		"def_id":          def["id"],
		"pattern":         def["pattern"],
		"damage":          damage,
		"cooldown":        cooldown,
		"range":           rng,
		"pierce":          pierce,
		"bullet_count":    int(def["bullet_count"]),
		"spread_deg":      float(def["spread_deg"]),
		"bullet_speed":    float(def["bullet_speed"]),
		"bullet_lifetime": float(def["bullet_lifetime"]),
		"color":           def["color"],
		"tier":            tier,
	}

func roll_shop_weapons(count: int) -> Array[Dictionary]:
	if fidelity_mode: return []
	# Тиры взвешены по волне: на ранних — почти всегда I, на поздних — больше II/III
	var offers: Array[Dictionary] = []
	for i in range(count):
		var def: Dictionary = WEAPON_DEFS[randi() % WEAPON_DEFS.size()]
		var tier := _roll_tier_for_wave(wave)
		offers.append({
			"def_id": def["id"],
			"tier":   tier,
			"cost":   get_weapon_buy_price(def["id"], tier),
		})
	return offers

func _roll_tier_for_wave(w: int) -> int:
	# 1..2 → почти всегда I; 5..9 → шанс II; 10+ → шанс III; 15+ → шанс IV
	var r := randf()
	if w >= 15 and r < 0.05:
		return 4
	if w >= 10 and r < 0.20:
		return 3
	if w >= 5 and r < 0.35:
		return 2
	return 1
