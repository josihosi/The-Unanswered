extends RefCounted
## Hand-authored typed offline inputs, never player data. None of this file
## or the test transport is included in a release or visible to the provider.
const PASSIVE := {"kind":"passive"}

static func detail(role: String, shape: String, place: String, pose: String, ink := "accent", size := "normal", direction := "auto") -> Dictionary:
	return {"role":role,"shape":shape,"place":place,"pose":pose,"ink":ink,"size":size,"direction":direction}

static func sketch(trigger := "invoke", shape := "diamond", motion := "still", palette := "ice", details := []) -> Dictionary:
	return {"trigger":trigger,"cadence":"adaptive","signature":[],"interactions":[],"essentials":[],"avoid":[],
		"figure":{"silhouette":shape,"aspect":"wide","motion":motion,"palette":palette,"details":details}}

static func touch(hits: int, effects: Array, element := "neutral", mode := "touch") -> Dictionary:
	return {"kind":mode,"element":element,"hits":hits,"effects":effects}

static func piece(kind: String, path: String, contact: Dictionary, opts := {}) -> Dictionary:
	var form := {"kind":kind}
	if kind not in ["pin","sweep","closing_sweep","thrust","retrace"]:
		form.path = path
		form.speed = "normal"
	return {"form":form,"aim":"nearest","copies":1,"duration":"medium",
		"size":"medium","contact":contact,"options":[]}.merged(opts,true)

static func child(when: String, part: Dictionary, look: Variant = "reuse", source := "previous") -> Dictionary:
	if look is String:
		look = {"kind":"reuse"} if look=="reuse" else {"kind":"accent","shape":look,"palette":"inherit"}
	return {"from":source,"when":when,"part":part,"appearance":look}

static func behavior(main: Dictionary, reactions := [], connections := [], handle := 1) -> Dictionary:
	return {"drawing":handle,"main":main,"reactions":reactions,"connections":connections}

static func offer(id := 2, missing := []) -> Dictionary:
	return {"proposal":id,"trail":"ribbon","sound":"chime","omissions":missing}

static func steps(first: Dictionary, parts: Dictionary) -> Array:
	return [["sketch",first],["compose",parts],["offer",offer()]]

static func frost() -> Array:
	return steps(sketch(),behavior(piece("projectile","straight",touch(1,["damage","slow"],"frost"))))

static func threads(order := "oldest", handle := 1) -> Dictionary:
	var orbit := piece("companion","orbit",PASSIVE,{"aim":"radial"})
	var anchor := piece("pin","",PASSIVE,{"aim":"radial","duration":"lasting"})
	return behavior(orbit,[child("drop_five",anchor,"diamond")],
		[{"among":"last","neighbors":2,"crossing":["slow"],"element":"neutral",
			"pulse":[{"start":order,"speed":"normal","effects":["damage"],"after":"source_expires"}]}],handle)

static func spinner() -> Array:
	var details := [detail("eye","ellipse","face","blink","glow")]
	for place in ["horn_pair","upper_pair","lower_pair","feet_pair"]:
		details.append(detail("limb","taper",place,"stride"))
	return steps(sketch("invoke","ellipse","crawl","amber",details),threads())
