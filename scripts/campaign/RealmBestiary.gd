extends RefCounted
## Realm fauna is campaign-only. tex retains the original spell receipt
## archetype; realm_kind owns the new visual/AI and descriptive telemetry.
const ENTRIES := {
	"cloister":[
		{"realm_kind":"moon_wisp","name":"Moon Wisp","base_hp":10,"hp_per_wave":2,"speed":96,"damage":5,"xp":2,"mat":1,"tex":"light","color":Color.WHITE,"first":1,"weight":3,"telegraph":false},
		{"realm_kind":"veil_acolyte","name":"Veiled Acolyte","base_hp":23,"hp_per_wave":4,"speed":50,"damage":6,"xp":3,"mat":2,"tex":"fast","color":Color.WHITE,"first":3,"weight":2,"telegraph":true}],
	"foundry":[
		{"realm_kind":"kiln_ram","name":"Kiln Ram","base_hp":42,"hp_per_wave":7,"speed":48,"damage":10,"xp":5,"mat":4,"tex":"tank","color":Color.WHITE,"first":1,"weight":3,"telegraph":true},
		{"realm_kind":"cinder_vent","name":"Cinder Vent","base_hp":34,"hp_per_wave":6,"speed":40,"damage":7,"xp":4,"mat":3,"tex":"tank","color":Color.WHITE,"first":3,"weight":2,"telegraph":true}],
	"observatory":[
		{"realm_kind":"beacon_moth","name":"Beacon Moth","base_hp":12,"hp_per_wave":3,"speed":102,"damage":5,"xp":2,"mat":1,"tex":"light","color":Color.WHITE,"first":1,"weight":3,"telegraph":false},
		{"realm_kind":"astral_watcher","name":"Astral Watcher","base_hp":28,"hp_per_wave":5,"speed":57,"damage":6,"xp":4,"mat":3,"tex":"fast","color":Color.WHITE,"first":2,"weight":2,"telegraph":true}]
}
static func entries(map_id:String)->Array:
	return ENTRIES.get(map_id,[])
static func capacity(def:Dictionary,wave:int,hard:bool)->int:
	if not def.telegraph:return 10 if hard else 8
	return 3 if hard or wave>=11 else 2
static func weight(def:Dictionary,wave:int,hard:bool,guardian_warning:bool,count:int)->int:
	if (not hard and wave<int(def.first)) or count>=capacity(def,wave,hard): return 0
	var result:int=def.weight+int(hard)*2
	var phase:=posmod(wave-1,5)
	if phase==1 and not def.telegraph: result+=2
	if phase==3 and def.telegraph: result+=2
	if guardian_warning and def.telegraph: result=maxi(1,ceili(float(result)*0.5))
	return result
