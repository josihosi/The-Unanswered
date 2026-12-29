extends RefCounted
## Pure, bounded campaign record. This module never awards progression,
## unlocks, currency, recipes, or gameplay power. GameManager is responsible
## for passing one genuine terminal receipt per native run and saving it.
const VERSION:=1
const REALMS:=["cloister","foundry","observatory"]
const MODES:=["normal","hard"]
const PILGRIMS:=["pilgrim","warden","emberbound","seer","penitent","nomad","thorn","fateweaver","moonward","ash_courier","starbound"]
const PHENOMENA:=["moon_ferry","last_address"]
const TOTAL_TRIALS:=20

static func _record() -> Dictionary:
	return {"best_trials":0,"cleared":false,"relic":false,"vigil":false,"clear_roles":[]}

static func empty() -> Dictionary:
	var realms:={}
	for realm in REALMS:
		realms[realm]={"normal":_record(),"hard":_record()}
	return {"version":VERSION,"realms":realms,"discoveries":[]}

static func _known(value:Variant,allow:Array) -> Array:
	var result:=[]
	if not value is Array:return result
	# Canonical fixed order and bounded set, independent of user input order.
	for id in allow:
		if value.any(func(v):return v is String and v==id):result.append(id)
	return result

static func normalize(saved:Variant,legacy_normal:Variant=[],legacy_hard:Variant=[]) -> Dictionary:
	var state:=empty()
	if saved is Dictionary and saved.get("version") is int and saved.get("version")==VERSION:
		var old=saved.get("realms",{})
		if old is Dictionary:
			for realm in REALMS:
				var entry=old.get(realm,{})
				if not entry is Dictionary:continue
				for mode in MODES:
					var item=entry.get(mode,{})
					if not item is Dictionary:continue
					var row:Dictionary=state.realms[realm][mode]
					var best=item.get("best_trials",0)
					if best is int and best>=0 and best<=TOTAL_TRIALS:row.best_trials=best
					row.cleared=item.get("cleared") is bool and item.get("cleared") and row.best_trials==TOTAL_TRIALS
					if not row.cleared and row.best_trials==TOTAL_TRIALS:row.best_trials=0
					row.relic=item.get("relic") is bool and item.get("relic")
					row.vigil=realm=="cloister" and item.get("vigil") is bool and item.get("vigil")
					if row.cleared:row.clear_roles=_known(item.get("clear_roles"),PILGRIMS)
		state.discoveries=_known(saved.get("discoveries"),PHENOMENA)
	# v1 campaign saves historically held only two authoritative clear arrays.
	# Preserve those known completions without guessing role, relic, or discovery.
	var normal:=_known(legacy_normal,REALMS)
	var hard:=_known(legacy_hard,REALMS)
	for realm in REALMS:
		if realm in normal:
			state.realms[realm].normal.best_trials=TOTAL_TRIALS
			state.realms[realm].normal.cleared=true
		if realm in hard and realm in normal:
			state.realms[realm].hard.best_trials=TOTAL_TRIALS
			state.realms[realm].hard.cleared=true
		# A hard clear cannot exist in a chronicle without a prior normal clear.
		if not state.realms[realm].normal.cleared:
			state.realms[realm].hard=_record()
	return state

static func migrate_clears(saved:Variant,normal:Array,hard:Array) -> Dictionary:
	# The existing completion arrays are the authoritative historical record.
	# Chronicle progress may add context (relic, best loss, known winning role),
	# never a clear absent from those independently earned arrays.
	var normal_ids:=_known(normal,REALMS)
	var hard_ids:=_known(hard,REALMS)
	var state:=normalize(saved,normal_ids,hard_ids)
	for realm in REALMS:
		var record:Dictionary=state.realms[realm]
		if realm not in normal_ids:
			if record.normal.cleared:
				record.normal.cleared=false
				record.normal.best_trials=0
				record.normal.clear_roles=[]
			record.hard=_record()
		elif realm not in hard_ids and record.hard.cleared:
			record.hard.cleared=false
			record.hard.best_trials=0
			record.hard.clear_roles=[]
	return state

static func record_terminal(saved:Variant,realm:String,mode:String,completed_trials:int,won:bool,pilgrim:String,relic:bool,observed:Array,vigil:=false) -> Dictionary:
	var state:=normalize(saved)
	var marks:=[]
	var result:={"state":state,"new_marks":marks,"accepted":false}
	# Reject impossible receipts rather than clamp a forged trial count into
	# victory. A defeated player can complete at most nineteen trials.
	if realm not in REALMS or mode not in MODES or pilgrim not in PILGRIMS:return result
	if completed_trials<0 or completed_trials>TOTAL_TRIALS or won!=(completed_trials==TOTAL_TRIALS):return result
	if mode=="hard" and not state.realms[realm].normal.cleared:return result
	var row:Dictionary=state.realms[realm][mode]
	result.accepted=true
	if completed_trials>row.best_trials:
		row.best_trials=completed_trials
		marks.append({"kind":"best_trials","realm":realm,"mode":mode,"trials":completed_trials})
	if won and not row.cleared:
		row.cleared=true
		marks.append({"kind":"clear","realm":realm,"mode":mode})
	if won and pilgrim not in row.clear_roles:
		row.clear_roles.append(pilgrim)
		row.clear_roles=_known(row.clear_roles,PILGRIMS)
		marks.append({"kind":"pilgrim_clear","realm":realm,"mode":mode,"id":pilgrim})
	if relic and not row.relic:
		row.relic=true
		marks.append({"kind":"relic","realm":realm,"mode":mode})
	if vigil and realm=="cloister" and not row.vigil:
		row.vigil=true
		marks.append({"kind":"vigil","realm":realm,"mode":mode})
	for id in _known(observed,PHENOMENA):
		if id in state.discoveries:continue
		state.discoveries.append(id)
		marks.append({"kind":"phenomenon","id":id})
	state.discoveries=_known(state.discoveries,PHENOMENA)
	return result

static func realm_record(saved:Variant,realm:String,mode:String) -> Dictionary:
	if realm not in REALMS or mode not in MODES:return _record()
	return normalize(saved).realms[realm][mode]

static func record_for(saved:Variant,realm:String,mode:String) -> Dictionary:
	return realm_record(saved,realm,mode)
