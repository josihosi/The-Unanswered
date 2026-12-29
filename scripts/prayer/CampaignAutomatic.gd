extends RefCounted
## Campaign-only admission policy. No compiler, schema, or evaluator changes.
## Resolve the actual submitted tool arguments before their native compile.
const HINT := "Normal campaigns have no cast key or manual A/B switch. Use automatic or a real reactive trigger, nearest/strongest foe, movement, or a self-centered effect. Explicit cursor placement and player-selected modes are not available."

static func normalize(value: Variant) -> Dictionary:
	if not value is Dictionary: return {"args":value,"omissions":[]}
	var args:Dictionary=value.duplicate(true)
	var changes:Array=[]
	var failed:=_record(args,changes)
	if failed!="": return {"code":"CAMPAIGN_AUTOMATIC","field":failed,"hint":HINT}
	return {"args":args,"omissions":changes}

static func _add(changes:Array,item:String)->void:
	if item not in changes: changes.append(item)

static func _record(record:Dictionary,changes:Array)->String:
	# These keys are closed editor fields, not player text or cited words.
	if record.get("start")=="press_to_cast":
		record.start="automatic"
		_add(changes,"timing")
	if record.get("trigger")=="invoke":
		record.trigger="auto"
		_add(changes,"timing")
	if record.get("group") in ["choose_A_or_B","switch_A_B"] or record.get("cast_parts")=="switch_A_B" or record.get("mode")=="manual":
		return "manual_modes"
	for key in ["travel","source_travel","child_travel"]:
		if record.get(key) in ["arc_to_aim","rain_at_aim","rise_at_aim","at_aim"]: return key
		if record.get(key)=="along_aim":
			# Hero displacement cannot silently become an automatic dash toward a foe.
			if record.get("support","none") in ["dash","glide","recoil"]: return key
			record[key]="straight_at_enemy"
			_add(changes,"target")
	for key in ["toward","aim"]:
		if record.get(key)!="cursor": continue
		var form:Variant=record.get("form",{})
		var motion:String=str(record.get("motion",form.get("path","") if form is Dictionary else ""))
		if motion in ["arc_to_target","drop_from_above","rise_from_below","place_at_target","lob","fall","rise","target_site"] or record.get("hero","nothing") in ["dash_toward","glide_toward","move_opposite"]:
			return key
		record[key]="nearest"
		_add(changes,"target")
	for key in record:
		var child:Variant=record[key]
		if child is Dictionary:
			var fail:=_record(child,changes)
			if fail!="":return fail
		elif child is Array:
			for item in child:
				if item is Dictionary:
					var fail:=_record(item,changes)
					if fail!="":return fail
	return ""

static func allowed_source(source:Dictionary)->bool:
	if source.get("cast",{}).get("trigger")=="invoke": return false
	for rule in source.get("rules",[]):
		if rule.get("branch",{}).get("mode")=="manual":return false
	return true

static func allowed_spell(spell)->bool:
	return spell!=null and allowed_source(spell.data.source) and allowed_source(spell.data.effective) and spell.data.trigger!="invoke" and spell.data.choice.get("mode")!="manual"
