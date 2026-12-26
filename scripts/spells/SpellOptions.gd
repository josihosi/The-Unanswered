extends RefCounted
## Optional, bounded operations on compact parts. The expanded draft is
## revalidated separately, including when it is upgraded or loaded for replay.
const C := preload("res://scripts/spells/SpellContract.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const Utility := preload("res://scripts/spells/SpellUtility.gd")
const Progress := preload("res://scripts/spells/SpellProgress.gd")
const Geometry := preload("res://scripts/spells/SpellGeometry.gd")
const AXES := ["along_aim","away_from_owner","scatter"]
const AGES := [6,12,18,24,30,36,45,60,75,90,120]
const PHASES := ["straight","homing","dwell","return"]
const ORDERS := ["nearest","strongest","weakest","farthest","largest","smallest"]
const MARKERS := ["spawn","hit","catch","turn","return","retire","wall","absorb","blocked","retrieve","destroyed","acquire"]
const EXTRA_EVENTS := ["alarm","surrounded","meet","miss","wall","blocked","destroyed","absorb","slam","land","reclaim","lap","visited"]
const LIFE := [8,16,24]
# Durations in ticks for up to two, three, or four or more applications.
# The shortest panic still includes at least two changes of direction.
const INFLUENCE := {"fear":[36,30,24],"panic":[42,33,24],"charm":[54,42,30],
	"shrink":[48,36,24],"transfigure":[54,42,30]}
const ALLY_DAMAGE := 6
const PATTERNS := ["rain","rays","confetti","ripples","flash","pulse","shatter","recolor","swell","trail"]
const SIGNALS := ["touch","wound","expiry","emit","land","visited","arrival","crossing","recovery","exchange","pursuit",
	"dash","recoil","glide","evade","steer","grapple","backtrack","divert"]
const ANCHORS := ["actor","impact","recipient","parent"]
const PAYMENTS := ["damage","slow","stun","panic","charm","hold","fear","shrink","transfigure","push","pull","burn"]

static func phase() -> Dictionary:
	return {"age":C._enum(AGES),"motion":C._enum(PHASES)}

static func guidance() -> Dictionary:
	return {"order":C._enum(ORDERS),"contact":C._enum(["any","locked"])}

static func cue() -> Dictionary:
	return {"when":C._enum(MARKERS),"pattern":C._enum(PATTERNS),"pose":C._enum(["action","impact"])}

static func signal_shape(avoid := []) -> Dictionary:
	# A cue can only describe a possible event. Excluding the effect
	# also removes its marker and payment from the authoring surface.
	var moments := MARKERS+SIGNALS
	if "movement" in avoid:
		for key in Utility.DRIVES+["backtrack","exchange"]: moments.erase(key)
	if "heal" in avoid: moments.erase("recovery")
	var allowed := PAYMENTS.filter(func(k):return ("damage" not in avoid or k not in ["damage","burn","charm"]) and ("companion" not in avoid or k!="hold"))
	return {"when":C._enum(moments),"pattern":C._enum(PATTERNS+["glow"]),"pose":C._enum(["action","impact"]),
		"anchor":C._enum(ANCHORS),"requires":C._enum(["any"]+allowed)}

# The exterior is a finite belt around the same visible boundary.
const BELT := 48

static func boundary(body: Dictionary) -> int:
	return body.shape.radius-(BELT if body.region=="outside" else 0)

static func home() -> Dictionary:
	return {"destination":C._enum(["hero","launch"]),"turn":C._enum(["paid_hit","timed"])}

static func walls() -> Dictionary:
	return {"bounces":C._enum([0,1,2,3,4]),"gain":C._enum([0,15,30]),"reset":C._enum(["cast","hit"])}

static func schema(avoid := []) -> Dictionary:
	var variants := {
		"delay":{"ticks":C._enum(AGES)},
		"axis_site":{"where":C._enum(Geometry.AXIAL)},
		"winding":{"turn":C._enum(["clockwise","counterclockwise"])},
		"placement":{"offset":C._enum([0,36,60,96,144,180]),"spacing":C._enum(["normal","wide","circle","row","column"])},
		"push_direction":{"basis":C._enum(AXES.filter(func(k):return k!="scatter" or "random" not in avoid))},
		"art_extent":{"percent":C._enum([70,135])},
		"fear_center":{"reference":C._enum(["object"])},
		"force":{"distance":C._enum([10,15,20,25,30])},
		"attach":{"to":C._enum(["ground","owner","source","victim","victim_only","launch_from_owner","until_pickup"])},
		"then":phase(),
		"guidance":guidance(),
		"walls":walls(),"home":home(),"region":{"side":C._enum(["inside","outside"])},
		"ramp":Progress.schema(),
		"vitality":{"hp":C._enum(LIFE)},
		"choice":{"mode":C._enum(Choices.MODES.filter(func(m):return m!="seeded" or "random" not in avoid))},
		"only_if":{"test":C._enum(Choices.FOE+Choices.GENERAL),"on":C._enum(["create","hit"])},
		"cue":cue(),"cue_at":signal_shape(avoid),"cross_only":{},"replace_source":{},"split_source":{}
	}.merged(Utility.options())
	if "movement" in avoid:
		for kind in Utility.DRIVES: variants.erase(kind)
		variants.erase("backtrack")
		variants.erase("exchange")
	if "heal" in avoid:
		variants.erase("restore")
		variants.erase("sanctuary")
		variants.erase("mend")
	if "companion" in avoid:
		variants.erase("vitality")
		variants.erase("guard_helper")
		variants.erase("mend")
	return C._list(C._kind(variants),6,0)

static func group(items: Array) -> Dictionary:
	var result := {}
	for raw in items:
		var key: String = "cue" if raw.kind=="cue_at" else raw.kind
		var value: Dictionary = raw.duplicate(true)
		value.erase("kind")
		if key=="then":
			if not result.has(key): result[key] = []
			if result[key].size()>=2: return {"code":"STAGE_LIMIT","hint":"Use at most two then steps, ordered by body age."}
			result[key].append(value)
		elif result.has(key):
			return {"code":"DUPLICATE_OPTION","hint":"Use one "+key+" option per body."}
		else: result[key] = value
	return result

static func returns(b: Dictionary) -> bool:
	return b.get("path",{}).get("kind") in ["return","sortie"] or \
		(b.has("steps") and b.steps.back().motion=="return")

static func guided(b: Dictionary) -> bool:
	for step in b.get("steps",[]):
		if step.motion=="homing": return true
	return false

static func seeks(b: Dictionary) -> bool:
	var motion: Dictionary = b.get("path",{})
	return motion.get("kind") in ["seek","sortie"] or (motion.get("kind")=="rebound" and motion.turn>0) or guided(b)

# These fields have no direct writable counterpart in the precision tools.
# Validate the original record without them too. Unknown keys always fail.
static func _rule(record: Dictionary, base: Dictionary) -> Dictionary:
	var shape: Dictionary = base.properties.duplicate()
	shape.event = C._enum(C.EVENTS+EXTRA_EVENTS)
	if record.has("peer"): shape.peer = C._integer(1,C.LIMITS.bodies)
	if record.has("branch"):
		shape.branch = C._object({"slot":C._integer(1,4),"mode":C._enum(Choices.MODES)})
	if record.has("condition"): shape.condition = C._enum(Choices.FOE+Choices.GENERAL)
	if record.has("hit_number"): shape.hit_number = C._enum([2,3,4])
	if record.has("one_in"): shape.one_in = C._enum([2])
	return C._check(C._object(shape),record,"rules")

static func validate(record: Variant, base: Dictionary, key: String) -> Dictionary:
	if key=="rules" and record is Dictionary: return _rule(record,base)
	if key=="payloads":
		var extra := {}
		for kind in INFLUENCE: extra[kind] = {"duration":C._enum(INFLUENCE[kind])}
		var spec: Dictionary = base.properties.duplicate()
		var old: Dictionary = spec.effects
		spec.effects = C._list({"anyOf":old.items.anyOf+C._kind(extra).anyOf},old.maxItems)
		return C._check(C._object(spec),record,key)
	if not record is Dictionary or key!="bodies": return C._check(base,record,key)
	var plain: Dictionary = record.duplicate()
	for field in ["steps","home","region","cue","only_victim","walls","utility","vitality","guidance","ramp","handoff","recipient","orbit_shift","flight","layout","hinge","pair_center","recoverable","band","curve","push_direction","art_extent","at_site","at_center","axis_site","fear_center","visits","fetch"]: plain.erase(field)
	var error := C._check(base,plain,key)
	if not error.is_empty(): return error
	error = Geometry.validate(record)
	if not error.is_empty(): return error
	if record.has("region"):
		if record.region not in ["inside","outside"] or plain.kind!="zone" or plain.shape.kind!="disk" or boundary(record)<2 or record.has("ramp") or record.has("flight") or record.has("utility"):
			return {"code":"REGION","hint":"Use a grounded disk field with an enemy contact, without a utility or size change."}
	if record.has("home"):
		error = C._check(C._object(home()),record.home,"home")
		if not error.is_empty(): return error
		if plain.get("path",{}).get("kind") not in ["return","sortie"] or record.has("steps"):
			return {"code":"RETURN_PATH","hint":"Use return or seek_return, without additional stages."}
	if record.has("fetch"):
		if not record.fetch is bool or not record.fetch or plain.kind!="actor" or plain.path.kind!="follow" or plain.shape.kind!="disk" or record.has("visits") or not record.get("utility") is Dictionary or record.utility.get("kind")!="retrieve":
			return {"code":"PHYSICAL_COLLECTOR","hint":"Use a following companion with retrieve and no other destination."}
	if record.has("visits") and (not record.visits is int or record.visits!=2 or plain.kind not in ["actor","shot","zone"] or plain.get("path",{}).get("kind","")!="follow" or plain.shape.kind!="disk"):
		return {"code":"WAYPOINT","hint":"Visits require a following disk."}
	if record.has("art_extent") and (not record.art_extent is int or record.art_extent not in [70,135]): return {"code":"ART_EXTENT"}
	if record.has("fear_center") and (record.fear_center!="object" or plain.kind in ["link","point"]):
		return {"code":"FEAR_ORIGIN"}
	if record.has("push_direction") and (record.push_direction not in AXES or plain.kind=="point" or (plain.kind=="link" and record.push_direction!="away_from_owner")):
		return {"code":"FORCE_AXIS"}
	if record.has("only_victim"):
		if not record.only_victim is bool or not record.only_victim or plain.kind in ["link","point"]:
			return {"code":"VICTIM_LOCK"}
	if record.has("cue"):
		var located: bool = record.cue is Dictionary and record.cue.has("anchor")
		error = C._check(C._object(signal_shape() if located else cue()),record.cue,"cue")
		if not error.is_empty(): return error
		if located:
			if record.cue.pattern=="glow" and (record.cue.anchor!="recipient" or record.cue.when not in ["hit","crossing"]): return {"code":"CUE_RECIPIENT"}
			if record.cue.requires!="any" and record.cue.when not in ["hit","crossing"]: return {"code":"CUE_PAYMENT"}
			if record.cue.when=="crossing" and record.kind!="link": return {"code":"CUE_LINK"}
			if record.cue.anchor=="recipient" and record.cue.when not in ["hit","crossing","touch","recovery"]: return {"code":"CUE_RECIPIENT"}
	if record.has("utility"):
		error = C._check(C._kind(Utility.options()),record.utility,"utility")
		if not error.is_empty(): return error
		if plain.kind=="link": return {"code":"UTILITY_BODY"}
		if record.utility.kind in ["sanctuary","mend"] and (plain.kind not in ["actor","zone"] or plain.shape.kind!="disk" or record.has("flight")):
			return {"code":"SANCTUARY","hint":"Proximity healing requires a grounded disk or familiar. It can move."}
		if record.utility.kind=="lure" and (plain.kind not in ["actor","zone"] or plain.shape.kind!="disk" or plain.life<record.utility.ticks or record.has("flight")):
			return {"code":"LURE_FORM","hint":"A decoy needs one grounded familiar or disk area. It may move. Use stay_here to leave it behind."}
		if record.utility.kind=="veil" and (plain.kind!="zone" or plain.shape.kind!="disk" or plain.path.kind!="fixed" or plain.life<record.utility.ticks):
			return {"code":"VEIL_FORM","hint":"Use veil on one field, fixed at your feet or follow_owner. You must start inside it."}
		if record.utility.kind in ["glide","steer"] and plain.life<48:
			return {"code":"GLIDE_LIFE","hint":"Glide or steer needs a body lasting at least 48 ticks. Use a non-melee form."}
		if record.utility.kind=="grapple" and record.get("recipient")!="same_foe":
			return {"code":"NO_LATCH","hint":"Pull the player on contact or hit with aim same_foe. The enemy must still be alive."}
	if record.has("vitality"):
		error = C._check(C._enum(LIFE),record.vitality,"vitality")
		if not error.is_empty(): return error
		if plain.kind!="actor" or plain.shape.kind!="disk": return {"code":"VITALITY_FORM","hint":"Use vitality on a companion."}
	if record.has("walls"):
		error = C._check(C._object(walls()),record.walls,"walls")
		if not error.is_empty(): return error
		if plain.get("path",{}).get("kind")!="line" or plain.shape.kind!="disk" or record.has("steps"):
			return {"code":"WALL_MOTION","hint":"Use walls on a straight projectile, companion or disk field without then steps."}
		if record.walls.bounces==0 and record.walls.gain>0:
			return {"code":"WALL_SPEED","hint":"Use gain=0 when stopping at the first wall."}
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
	if record.has("guidance"):
		error = C._check(C._object(guidance()),record.guidance,"guidance")
		if not error.is_empty(): return error
		if not seeks(record) or record.has("only_victim"):
			return {"code":"GUIDANCE","hint":"Use guidance on homing, seek_return, homing_bounce or a then homing step. Remove victim_only attachment."}
	if record.has("ramp"):
		error = Progress.check(record)
		if not error.is_empty(): return error
		if record.ramp.on=="return" and not returns(record):
			return {"code":"NO_RETURN","hint":"A return ramp needs a return, seek_return or final return step."}
	if record.has("orbit_shift"):
		if record.orbit_shift not in ["out","in"] or plain.get("path",{}).get("kind")!="orbit" or \
				plain.path.approach or plain.path.radius<36 or plain.path.radius>120 or absi(plain.path.angular)>360:
			return {"code":"ORBIT_SHIFT","hint":"A variable orbit needs 36-120 px radius, up to 360 degrees per second, and no approach."}
	if record.has("handoff"):
		if not record.handoff is int or record.handoff!=12 or plain.kind not in ["shot","actor"] or \
				plain.path.kind!="rebound" or plain.path.turn==0 or plain.path.legs<2 or \
				record.get("guidance",{}).get("contact")!="locked":
			return {"code":"RELAY"}
	if record.has("recipient"):
		if record.recipient not in ["same_foe","another_foe"] or plain.kind in ["point","link"] or \
				(record.recipient=="same_foe" and plain.path.kind=="rebound") or \
				(seeks(record) and record.get("guidance",{}).get("contact")!="locked"):
			return {"code":"FOLLOWUP_TARGET"}
	return {}
