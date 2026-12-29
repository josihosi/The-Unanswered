extends RefCounted
## Campaign data only. Combat keeps its existing rectangular arena and ledger.
const MAPS := [
	{"id":"cloister","name":"Moonwell Cloister","difficulty":"I · Initiate","desc":"A garden of broken vows. Hold moonwells and find the reliquary.","palette":["111f28","263b36","648a70","e4b56d"],"shrines":[Vector2(-360,-230),Vector2(350,-140),Vector2(-50,390)],"secret":Vector2(-470,360),"altars":[Vector2(0,-160),Vector2(-340,225),Vector2(310,220)],"scale":1.0},
	{"id":"foundry","name":"Cinder Foundry","difficulty":"II · Trial","desc":"Quench warned furnaces in two chapters to uncover the seal.","palette":["271c23","4d3031","b3704e","ffd080"],"shrines":[Vector2(-415,70),Vector2(380,-275),Vector2(330,330)],"secret":Vector2(490,410),"valve":Vector2(-235,-385),"altars":[Vector2(0,-155),Vector2(-360,265),Vector2(385,-340)],"scale":1.17},
	{"id":"observatory","name":"Eclipse Observatory","difficulty":"III · Ascendant","desc":"The active star moves. Trace the sky and reveal its missing vertex.","palette":["10152c","28314c","8383bd","d7e6ff"],"shrines":[Vector2(-380,-235),Vector2(355,-200),Vector2(30,405)],"secret":Vector2(415,390),"altars":[Vector2(0,-150),Vector2(333,300),Vector2(-340,-220)],"scale":1.32}
]
const Pacing:=preload("res://scripts/campaign/EncounterPacing.gd")
const PHASES:=Pacing.PHASES
static func get_map(id: String) -> Dictionary:
	for map in MAPS:
		if map.id == id: return map
	return MAPS[0]
static func phase(wave: int) -> String:
	return Pacing.phase_name(wave)
static func duration(id: String, wave: int) -> float:
	var chapter := floori(float(maxi(0,wave-1))/5.0)
	return float([23,28,34,38,44][posmod(wave-1,5)]) + chapter*3.0 + (get_map(id).scale-1.0)*12.0
static func spawn_interval(id: String,wave: int) -> float:
	var base := maxf(0.39,1.35-float(wave)*0.043)
	return base / float(get_map(id).scale)
static func unlocked(id: String, completed: Array) -> bool:
	return id != "observatory" or ("cloister" in completed and "foundry" in completed)
