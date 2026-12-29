extends RefCounted
## Run-only market sidegrades. One choice per chapter, never meta currency
## or a prayer-engine modifier. The manager owns the actual transaction.
const DEFINITIONS := [
	{"id":"wind_sandals","name":"Wind Sandals","ru":"Сандалии ветра","desc":"+36 move speed · −14 max HP","ru_desc":"+36 скорость · −14 макс. HP","cost":48,"icon":"res://assets/icons/gift_wind_sandals.png","stats":{"speed":36.0,"max_hp":-14}},
	{"id":"iron_rosary","name":"Iron Rosary","ru":"Железные чётки","desc":"+4 armor · −32 move speed","ru_desc":"+4 брони · −32 скорость","cost":54,"icon":"res://assets/icons/gift_iron_rosary.png","stats":{"armor":4,"speed":-32.0}},
	{"id":"moth_silk","name":"Moth Silk","ru":"Шёлк мотылька","desc":"+12% dodge chance · −12 max HP","ru_desc":"+12% уклонение · −12 макс. HP","cost":58,"icon":"res://assets/icons/gift_moth_silk.png","stats":{"dodge":0.12,"max_hp":-12}},
	{"id":"alms_seal","name":"Alms Seal","ru":"Печать милостыни","desc":"+25% direct defeat offerings (rounded) · −25 move speed","ru_desc":"+25% подношений за победы (округл.) · −25 скорость","cost":55,"icon":"res://assets/icons/gift_alms_seal.png","stats":{"materials_pct":0.25,"speed":-25.0}},
	{"id":"pilgrim_balm","name":"Pilgrim Balm","ru":"Бальзам паломника","desc":"Restore up to 45 HP now · no permanent benefit","ru_desc":"Восстанови до 45 HP сейчас · без постоянного бонуса","cost":30,"icon":"res://assets/icons/gift_pilgrim_balm.png","stats":{},"heal":45},
	{"id":"mercy_lantern","name":"Mercy Lantern","ru":"Фонарь милосердия","desc":"Level-ups restore up to 8 extra HP · −12 max HP","ru_desc":"Уровни восстанавливают до +8 HP · −12 макс. HP","cost":44,"icon":"res://assets/icons/gift_mercy_lantern.png","stats":{"max_hp":-12},"level_heal":8},
	{"id":"eclipse_bell","name":"Eclipse Bell","ru":"Колокол затмения","desc":"Restore up to 22 HP at the start of each guardian trial","ru_desc":"Восстанови до 22 HP в начале испытания со стражем","cost":52,"icon":"res://assets/icons/gift_eclipse_bell.png","stats":{},"guardian_heal":22},
	{"id":"amber_heart","name":"Amber Heart","ru":"Янтарное сердце","desc":"+28 max HP · heal up to 14 now · −15 move speed","ru_desc":"+28 макс. HP · до 14 HP сейчас · −15 скорость","cost":60,"icon":"res://assets/icons/gift_amber_heart.png","stats":{"max_hp":28,"speed":-15.0},"heal":14},
]
const OFFER_COUNT:=3
static func definition(id:String) -> Dictionary:
	for gift in DEFINITIONS:
		if gift.id==id: return gift.duplicate(true)
	return {}

static func chapter(cleared_trials:int) -> int:
	# Altar after trial 5 starts chapter II; realm entry has cleared zero.
	return clampi(floori(float(maxi(0,cleared_trials))/5.0),0,3)

static func offers(run_seed:int,chapter_index:int, already_owned:Array) -> Array:
	var pool:=[]
	for gift in DEFINITIONS:
		if gift.id not in already_owned: pool.append(gift.id)
	var rng:=RandomNumberGenerator.new()
	rng.seed=run_seed+235117*(chapter_index+1)
	# Isolated Fisher-Yates: does not perturb encounter, dodge, or loot RNG.
	for i in range(pool.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var tmp=pool[i]
		pool[i]=pool[j]
		pool[j]=tmp
	var result:=[]
	for id in pool.slice(0,OFFER_COUNT): result.append(definition(id))
	return result
