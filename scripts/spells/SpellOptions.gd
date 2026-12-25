extends RefCounted
## Optional, bounded operations on compact parts. The expanded draft is
## revalidated separately, including when it is upgraded or loaded for replay.
const C := preload("res://scripts/spells/SpellContract.gd")
const AGES := [6,12,18,24,30,36,45,60,75,90,120]
const PHASES := ["straight","homing","dwell","return"]
const MARKERS := ["spawn","hit","catch","turn","return","retire"]
const PATTERNS := ["rain","rays","confetti","ripples"]

static func phase() -> Dictionary:
	return {"age":C._enum(AGES),"motion":C._enum(PHASES)}

static func cue() -> Dictionary:
	return {"when":C._enum(MARKERS),"pattern":C._enum(PATTERNS),"pose":C._enum(["action","impact"])}

static func schema(motif: Dictionary) -> Dictionary:
	return C._list(C._kind({
		"delay":{"ticks":C._enum(AGES)},
		"attach":{"to":C._enum(["ground","owner","source","victim","victim_only"])},
		"then":phase(),
		"tint":{"palette":motif.properties.palette},
		"figure":motif.properties,
		"cue":cue()
	}),6,0)

static func group(items: Array) -> Dictionary:
	var result := {}
	for raw in items:
		var key: String = raw.kind
		var value: Dictionary = raw.duplicate(true)
		value.erase("kind")
		if key=="then":
			if not result.has(key): result[key] = []
			if result[key].size()>=2: return {"code":"STAGE_LIMIT","hint":"Use at most two then steps, ordered by body age."}
			result[key].append(value)
		elif result.has(key):
			return {"code":"DUPLICATE_OPTION","hint":"Use one "+key+" option per body."}
		else: result[key] = value
	if result.has("tint") and result.has("figure"):
		return {"code":"ART_CONFLICT","hint":"Set the palette on the new figure and remove tint."}
	return result

static func returns(b: Dictionary) -> bool:
	return b.get("path",{}).get("kind") in ["return","sortie"] or \
		(b.has("steps") and b.steps.back().motion=="return")

static func guided(b: Dictionary) -> bool:
	for step in b.get("steps",[]):
		if step.motion=="homing": return true
	return false

# These fields have no direct writable counterpart in the precision tools.
# Validate the original record without them too. Unknown keys always fail.
static func validate(record: Variant, base: Dictionary, key: String) -> Dictionary:
	if not record is Dictionary or key!="bodies": return C._check(base,record,key)
	var plain: Dictionary = record.duplicate()
	for field in ["steps","cue","only_victim"]: plain.erase(field)
	var error := C._check(base,plain,key)
	if not error.is_empty(): return error
	if record.has("only_victim"):
		if not record.only_victim is bool or not record.only_victim or plain.kind in ["link","point"]:
			return {"code":"VICTIM_LOCK"}
	if record.has("cue"):
		error = C._check(C._object(cue()),record.cue,"cue")
		if not error.is_empty(): return error
	if record.has("steps"):
		error = C._check(C._list(C._object(phase()),2),record.steps,"steps")
		if not error.is_empty(): return error
		if plain.get("path",{}).get("kind") not in ["line","seek"]:
			return {"code":"STAGE_PATH","hint":"Start then steps with straight or homing."}
		var last := 0
		var motion := "straight" if plain.path.kind=="line" else "homing"
		for step in record.steps:
			if step.age<=last or step.age>=plain.life or step.motion==motion or motion=="return":
				return {"code":"STAGE_ORDER","hint":"Change motion at increasing ages below %d ticks. Return must be last."%plain.life}
			motion = step.motion
			last = step.age
	return {}
