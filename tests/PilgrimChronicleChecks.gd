extends Node
## Native pure record fixture. Manager integration is separately verified.
const Journal:=preload("res://scripts/campaign/PilgrimChronicle.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:print("PASS "+what)
	if not ok:
		failures+=1
		printerr("FAIL ",what)

func mark_kinds(marks:Array)->Array:
	return marks.map(func(mark):return mark.kind)

func _ready()->void:
	var fresh:=Journal.empty()
	check(fresh.version==1 and fresh.realms.size()==3 and fresh.discoveries.is_empty(),"bounded empty schema")
	for realm in Journal.REALMS:
		for mode in Journal.MODES:
			check(fresh.realms[realm][mode]=={"best_trials":0,"cleared":false,"relic":false,"vigil":false,"clear_roles":[]},"empty realm-mode record")
	check(Journal.normalize(null)==fresh and Journal.normalize({"version":999})==fresh,"unknown version and null handled")
	var malformed:={"version":1,"realms":{"outside":{"normal":{"best_trials":20,"cleared":true}},
		"cloister":{"normal":{"best_trials":40,"cleared":"yes","relic":1,"clear_roles":["pilgrim"],"raw_wish":"private"}},
		"foundry":{"normal":{"best_trials":20,"cleared":false,"relic":true,"clear_roles":["warden"]},
			"hard":{"best_trials":20,"cleared":true,"clear_roles":["warden"]}},
		"observatory":{"normal":{"best_trials":20,"cleared":true,"relic":true,"clear_roles":["nomad","nomad","unknown",123,"pilgrim"]}}},
		"discoveries":["last_address","last_address","invented",1,"moon_ferry"],"private":"never retain"}
	var clean:=Journal.normalize(malformed)
	check(clean.realms.size()==3 and not clean.has("private"),"unknown fields/realms omitted")
	check(clean.realms.cloister.normal==fresh.realms.cloister.normal,"invalid types/out-of-bounds produce no fabricated progress")
	check(clean.realms.foundry.normal.best_trials==0 and not clean.realms.foundry.normal.cleared and clean.realms.foundry.normal.clear_roles.is_empty(),"20 without cleared marker cannot claim clear")
	check(clean.realms.foundry.hard.best_trials==0 and not clean.realms.foundry.hard.cleared and clean.realms.foundry.hard.clear_roles.is_empty(),"hard clear requires normal history")
	check(clean.realms.observatory.normal.clear_roles==["pilgrim","nomad"] and clean.realms.observatory.normal.relic,"known role clear IDs bounded and deduplicated")
	check(clean.discoveries==["moon_ferry","last_address"],"only known physical discovery IDs accepted")
	check(Journal.normalize(clean)==clean,"normalization idempotent")
	# Migrate old authoritative completion arrays, never infer a relic or role.
	var migrated:=Journal.normalize(null,["cloister","cloister","unknown",9],["cloister","foundry"])
	check(migrated.realms.cloister.normal.cleared and migrated.realms.cloister.hard.cleared,"known legacy normal+hard clear preserved")
	check(migrated.realms.cloister.normal.clear_roles.is_empty() and not migrated.realms.cloister.normal.relic and migrated.discoveries.is_empty(),"migration invents no role/relic/phenomenon")
	check(not migrated.realms.foundry.hard.cleared,"legacy hard without real normal rejected")
	check(Journal.migrate_clears(migrated,["cloister"],["cloister"])==migrated,"legacy migration idempotent")
	var conflicting:=Journal.empty()
	conflicting.realms.cloister.normal={"best_trials":20,"cleared":true,"relic":true,"clear_roles":["pilgrim"]}
	conflicting.realms.cloister.hard={"best_trials":20,"cleared":true,"relic":true,"clear_roles":["warden"]}
	conflicting.realms.foundry.normal={"best_trials":20,"cleared":true,"relic":true,"clear_roles":["nomad"]}
	conflicting.realms.foundry.hard={"best_trials":12,"cleared":false,"relic":true,"vigil":false,"clear_roles":[]}
	var reconciled:=Journal.migrate_clears(conflicting,["cloister"],[])
	check(reconciled.realms.cloister.normal.cleared and reconciled.realms.cloister.normal.clear_roles==["pilgrim"],"authoritative existing normal clear keeps known role")
	check(reconciled.realms.cloister.hard=={"best_trials":0,"cleared":false,"relic":true,"vigil":false,"clear_roles":[]},"unsupported Hard clear removed, independent relic retained")
	check(reconciled.realms.foundry.normal=={"best_trials":0,"cleared":false,"relic":true,"vigil":false,"clear_roles":[]},"unsupported normal clear removed, independent relic retained")
	check(reconciled.realms.foundry.hard==fresh.realms.foundry.hard,"hard loss record cannot exist without authoritative Normal clear")
	check(Journal.migrate_clears(reconciled,["cloister"],[])==reconciled,"authoritative reconciliation idempotent")
	check(Journal.normalize(conflicting).realms.foundry.normal.cleared,"pure normalize preserves valid accepted terminal state when no authoritative arrays supplied")
	var loss:=Journal.record_terminal(fresh,"cloister","normal",7,false,"warden",true,["moon_ferry","unknown","moon_ferry"])
	check(loss.accepted and loss.state.realms.cloister.normal.best_trials==7,"losing terminal records actual seven completed trials")
	check(not loss.state.realms.cloister.normal.cleared and loss.state.realms.cloister.normal.clear_roles.is_empty(),"losing run cannot claim victory or role clear")
	check(loss.state.realms.cloister.normal.relic and loss.state.discoveries==["moon_ferry"],"actual relic/discovery retained even on loss")
	check(mark_kinds(loss.new_marks)==["best_trials","relic","phenomenon"],"only actual first-earned marks surfaced")
	check(fresh==Journal.empty(),"record does not mutate prior input")
	var repeat:=Journal.record_terminal(loss.state,"cloister","normal",3,false,"pilgrim",true,["moon_ferry"])
	check(repeat.accepted and repeat.state==loss.state and repeat.new_marks.is_empty(),"same/lower record does not duplicate discovery or best marks")
	var early:=Journal.record_terminal(loss.state,"cloister","normal",19,true,"warden",false,[])
	var fabricated:=Journal.record_terminal(loss.state,"cloister","normal",100,true,"warden",false,[])
	var wrong_loss:=Journal.record_terminal(loss.state,"cloister","normal",20,false,"warden",false,[])
	check(not early.accepted and not fabricated.accepted and not wrong_loss.accepted and early.state==loss.state,"impossible terminal receipts rejected without mutation")
	check(not Journal.record_terminal(loss.state,"cloister","hard",20,true,"warden",false,[]).accepted,"uncleared normal cannot record hard win")
	check(not Journal.record_terminal(loss.state,"cloister","normal",4,false,"fake_role",false,[]).accepted,"unknown role receipt refused")
	var victory:=Journal.record_terminal(loss.state,"cloister","normal",20,true,"warden",false,[])
	check(victory.accepted and victory.state.realms.cloister.normal.cleared,"actual twenty-trial win records clear")
	check(victory.state.realms.cloister.normal.clear_roles==["warden"] and victory.state.realms.cloister.normal.relic,"role clear on genuine win and prior relic preserved")
	check(mark_kinds(victory.new_marks)==["best_trials","clear","pilgrim_clear"],"new clear marks exactly once")
	var duplicate:=Journal.record_terminal(victory.state,"cloister","normal",20,true,"warden",true,["moon_ferry"])
	check(duplicate.state==victory.state and duplicate.new_marks.is_empty(),"duplicate terminal content does not repeat marks")
	var another:=Journal.record_terminal(victory.state,"cloister","normal",20,true,"nomad",false,[])
	check(another.state.realms.cloister.normal.clear_roles==["warden","nomad"] and mark_kinds(another.new_marks)==["pilgrim_clear"],"different real role victory adds only new role mark")
	var hard_loss:=Journal.record_terminal(another.state,"cloister","hard",12,false,"nomad",false,["last_address"])
	check(hard_loss.state.realms.cloister.hard.best_trials==12 and not hard_loss.state.realms.cloister.hard.cleared,"hard loss progress remains distinct")
	check(hard_loss.state.discoveries==["moon_ferry","last_address"],"new actually observed phenomenon added globally")
	var hard_win:=Journal.record_terminal(hard_loss.state,"cloister","hard",20,true,"nomad",false,[])
	check(hard_win.state.realms.cloister.hard.cleared and hard_win.state.realms.cloister.hard.clear_roles==["nomad"],"actual hard win independently recorded")
	check(Journal.normalize(hard_win.state)==hard_win.state,"record serialization roundtrip normalization")
	check(Journal.record_for(hard_win.state,"cloister","hard")==hard_win.state.realms.cloister.hard and Journal.record_for(hard_win.state,"fake","hard").best_trials==0,"safe UI record accessor")
	var kept:=Journal.record_terminal(fresh,"cloister","normal",3,false,"pilgrim",false,[],true)
	check(kept.accepted and kept.state.realms.cloister.normal.vigil and mark_kinds(kept.new_marks)==["best_trials","vigil"],"actual earned optional vigil records even on later loss")
	var repeated:=Journal.record_terminal(kept.state,"cloister","normal",3,false,"pilgrim",false,[],true)
	check(repeated.new_marks.is_empty(),"vigil cannot generate duplicate mastery mark")
	var other:=Journal.record_terminal(fresh,"foundry","normal",3,false,"pilgrim",false,[],true)
	check(not other.state.realms.foundry.normal.vigil and "vigil" not in mark_kinds(other.new_marks),"no invented vigil in unrelated realm")
	check(Journal.normalize(kept.state)==kept.state and not migrated.realms.cloister.normal.vigil,"vigil persistence and old clear migration do not invent mark")
	print("RESULT Pilgrim Chronicle checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
