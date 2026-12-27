extends RefCounted
## The provider and the game's independent validator share these closed shapes.
## All times are 60 Hz ticks. All distances are arena pixels.

const VERSION := "forge-4"
const RULES := "ledger-15"
# The version above expires old combat approvals. Keep random streams for
# unchanged graphs stable across balance, logging and renderer revisions.
const DRAW_DOMAIN := "ledger-5"
const DRAFT_DOMAIN := "earned-7.0"
const HZ := 60
const TARGET_RADIUS := 480
const SHOT_RADII := {"small":5,"medium":9,"large":15}
const RATE := 14
const MAX_DECISIONS := 20
const WALK_EDGES := ["start_walking","stop_walking"]
const TRIGGERS := ["auto","invoke","hurt","weapon_hit"]+WALK_EDGES
const MAX_ART := 4
const PALETTES := ["ice","amber","violet","jade","rose","gold","ash","scarlet","prism","linen","copper"]
const MAX_HORIZON := 480
const IMMUNITY_TICKS := 90
const LIMITS := {"bodies": 12, "payloads": 12, "rules": 24, "channels": 8, "drawings": 4}
const ROOT := {"created": 48, "live": 24, "actors": 8, "sensors": 12, "shots": 16,
	"links": 16, "link_creations": 24, "traversals": 4, "arrivals": 32, "tracks": 2,
	"samples": 242, "applications": 64, "encounters": 128, "actions": 32, "executions": 256,
	"queued": 128, "statuses": 64, "pairs": 256, "conversions": 4, "catches": 3, "heal10": 80}
const AGGREGATE := {"live": 48, "actors": 12, "sensors": 20, "shots": 32, "links": 32,
	"samples": 484, "applications": 128, "queued": 256, "adjacency": 512,
	"pieces": 192, "requests": 32, "per_tick": 96}
const WEIGHTS := {"slow": 300, "push": 5, "pull": 5, "stun": 3, "hold": 3,
	"heal": 4, "guided": 1, "pierce": 1, "body": 1}
const EVENTS := ["cast", "spawn", "timer", "distance", "contact", "hit", "death",
	"enter", "stay", "exit", "cross", "threshold", "phase", "turn", "return", "release",
	"transfer", "arrival", "tick", "expire", "arena_death", "arena_birth", "coverage", "catch"]
const DESCRIPTIONS := {
	"set_cast": "Start or revise. Auto, manual invoke or surviving damage. Cooldown 60..360 by 6. requires_target checks living foes in 480px.",
	"draw_sprite": "Make a small original rig. Part IDs start at 1. Part 1 MUST be parent=0, role=body, mirror=none. Part 2 MUST attach to 1. On a 3x3 pivot/socket grid 4=center. x,y are local offsets. turn in sixteenths. Ink 0 dark to 3 bright. Keep every pose on canvas. size*scale<=4800.",
	"revise_sprite": "Redraw an existing rig with its original drawing ID.",
	"define_bodies": "Declare friendly bodies. Shots contact, actors move, zones sense, links attach. Life ticks. Art is a returned drawing ID. Center anchor chosen on creation. speed in px/s, angular in degrees/s.",
	"define_payloads": "Declare effects on enemies, or heal owner at return only. Neutral defaults scale=100 extra=0 share=0 neighbors=0 group=0 leech=0 bank=0. Share conserves damage; leech credits actual loss in a bank channel.",
	"add_rules": "Append channels and 1..4 rules. Source 0=root, positive body ID, negative payload ID for receipts. at=0 except timer age or distance. Each source fires <=each, <=quota total selected executions per cast. delay=0 repeat=1 gap=0 rehit=0 for immediate once. self for creation, subject for contacts. body 0 in queries means foes. Heading nearest aims at a nearby foe, aim follows the mouse, radial starts at world right. Single create count=1 spread=0 offset=0 angle=0 exclude=false. store refers to a handle channel. Outputs out1..out3 refer to earlier tuple actions.",
	"copy_ability": "Replay the latest actual non-copy launch once after the selected rule, from its live source or captured point. Change one rider or scale direct power.",
	"replace_node": "Atomically replace existing body, payload or rule records. Keep IDs. All references must remain valid.",
	"quote": "Optional detailed price check. Edits already report price. Skip this when ready to present.",
	"present": "Finish now. The game will check the price and test this in combat. Direct requires empty omissions. Approximate requires every applicable omission.",
	"ask": "End the turn with an authored question only for a blocking ambiguity or trade. Never repeat an answered question.",
	"decline": "End for unsafe or unrelated requests, or when no safe meaningful version is possible. Prefer a smaller playable design and list the omissions.",
	"browse": "Show another set of legal tools next decision. No edit. parts for art/bodies/payloads, logic for rules/copy, edit for replacement. Only if a needed tool is absent.",
}

# Corrections are emitted only for the failed constraint. They do not
# mutate a draft, add rules or choose a behavior on the player's behalf.
const HINTS := {
	"LINK_ORIGIN":"Use a living body event or a foe receipt with links in this group. A cast has no linked endpoint. Use impact as the site for a death reaction.",
	"COOLDOWN_GRID":"Use a cooldown divisible by 6 in 60..360 ticks.",
	"CAST_INTERVAL":"Keep an unconditional first action. Count casts on a simultaneous extra action or a reaction such as when_parent_appears.",
	"MEETING_DISK":"Use meeting between two disk forms with simple straight, seeking, fixed or following motion. Remove stages, ramps, walls and landing.",
	"MEETING_MOTION":"At least one of the pair must travel. Place one ahead and send the other from your position.",
	"SECTOR_BODY":"Use a sector only with a blade. Other bodies use a point, disk, annulus or strip.",
	"SECTOR_PATH":"Pair sector with swing or thrust. Other shapes need another path.",
	"SWEEP_TIME":"Set life to windup + active + recovery.",
	"BAND_MOTION":"Moving rings require different start and end radii. For a filled area use disk.",
	"SLOW_GRID":"Choose a slow percentage from 10 to 50 in steps of 5.",
	"SHORT_STATUS":"Give the victim status channel life greater than ticks times interval.",
	"CHANNEL":"Declare channels in add_rules. Use one-based IDs and matching channel types.",
	"ROOT_EVENT":"A cast uses source 0, event cast. Body events need a positive body ID.",
	"BODY_EVENT":"Use a declared positive body ID for spawn, contact, enter, cross or expire. Use a negative payload ID for hit or death.",
	"RECEIPT_EVENT":"Use a negated payload ID for hit, death, threshold or tick only.",
	"TIMER_LIFE":"The last delivery at + delay + (repeat-1)*gap needs its source alive. Reduce the delay or extend the source lifetime.",
	"BANK_SETTLEMENT":"Leech needs a returning body and a return rule with settle on its matching bank. Otherwise remove leech and bank.",
	"BANK_DEPOSIT":"Settle must use a bank funded by a leech packet on the same body.",
	"NO_PAYOFF":"Use the state to deliver an effect. Counters, marks and drawings alone do not help in combat.",
	"TIMER_AGE":"Use a positive at tick for timer. For immediate activation use cast or spawn.",
	"UNUSED_AGE":"Only timer age or distance step uses at. For a delayed reaction use delay.",
	"GAP":"For repeat=1 use gap=0. For repeats use gap>=6 ticks.",
	"UNUSED_REHIT":"Only interval uses rehit. Set rehit to zero for other policies.",
	"REHIT":"Interval requires rehit of at least 6 ticks.",
	"NO_SUBJECT":"Root casts and timers have no subject. Use self to create or near with body 0 to select enemies.",
	"NO_LIVE_SOURCE":"Source 0 has no body to follow. Choose world for a fixed point or owner to follow the player.",
	"ENEMY_RECIPIENT":"Apply enemy payloads to the subject of contact/enter/cross, or select near with body 0 for enemies.",
	"FAN":"A single creation uses spread 0. A fan needs count>=2 and spread>=5.",
	"OUTPUT_ORDER":"outN means the Nth earlier action of this rule. It must create, link or convert.",
	"RETIRED_REFERENCE":"That body has already retired. Apply or turn while it is live. Put retire last or omit it for returning bodies.",
	"HANDLE":"Use returned IDs only. For slots declare a handle or point channel and store a value first.",
	"LINK_BODY":"Link bodies require a link action with two distinct live endpoints. Other bodies require create or convert.",
	"NEED_SEED":"Travel starts from a live type. Use members with its body ID and a limit, or self on that body.",
	"NEED_ART_AND_BODY":"Draw a visible form and use its drawing ID in a body before presenting.",
	"INCOMPLETE":"Resolve open dependencies first. Create each body, apply each payload and use each drawing. Add a source 0 rule.",
	"OVER_POWER":"The rejected edit was not saved. Reduce quotas or effect values, or raise cooldown to min_cooldown when nonzero. Retry the corrected edit.",
	"OVER_HORIZON":"The last possible effect including delays and status tails must end by tick 480.",
	"UNCHANGED":"Change the selected draft with an edit before presenting it again.",
	"OMISSION":"Use direct only with no omissions. Use approximate and list every changed or missing part otherwise."
}

# Staging avoids echoing both the rule and replacement unions on every
# response. This is presentation only. The compiler still checks each edit.
const PAGES := {
	"parts":["draw_sprite","revise_sprite","define_bodies","define_payloads"],
	"logic":["add_rules","copy_ability","define_payloads"],
	"edit":["replace_node"]
}
const COMMON := ["ask","decline","set_cast","quote","present"]

static func surface(legal: Array, preferred: String, left: int) -> Dictionary:
	var visible := []
	var sections := []
	for name in legal:
		if name in COMMON or name in PAGES[preferred]: visible.append(name)
	if left>=3:
		for page in PAGES:
			for name in PAGES[page]:
				if name in legal and name not in visible:
					sections.append(page)
					break
		if not sections.is_empty(): visible.append("browse")
	return {"names":visible,"sections":sections}

static var _schemas := {}
static var _wire := {}

static func _integer(lo: int, hi: int) -> Dictionary:
	return {"type": "integer", "minimum": lo, "maximum": hi}

static func _enum(options: Array) -> Dictionary:
	return {"type": "integer" if options[0] is int else "string", "enum": options}

static func _object(fields: Dictionary) -> Dictionary:
	return {"type": "object", "properties": fields, "required": fields.keys(),
		"additionalProperties": false}

static func _list(schema: Dictionary, hi: int, lo := 1) -> Dictionary:
	return {"type": "array", "items": schema, "minItems": lo, "maxItems": hi}

static func _kind(variants: Dictionary) -> Dictionary:
	var shapes := []
	for key in variants:
		shapes.append(_object({"kind": _enum([key])}.merged(variants[key])))
	return {"anyOf": shapes}

static func schema(tool: String) -> Dictionary:
	if _schemas.is_empty():
		_schemas = _build_schemas()
		freeze(_schemas)
	return _schemas.get(tool, {})

static func _rig() -> Dictionary:
	var xy := _integer(-16, 16)
	var part := _object({"parent": _integer(0, 23).merged({"description":"Only the first part has parent 0. Part N>1 must use an earlier ID in 1..N-1. Use 1 to attach to the body."}), "role": _enum(["body", "head", "limb", "eye", "wing",
		"tail", "shell", "crest", "appendage", "ornament", "effect"]),
		"shape": _enum(["ellipse", "rectangle", "capsule", "diamond", "wedge", "triangle",
		"crescent", "arc", "line", "taper","ring","fork","star","trapezoid","chevron","drop","fringe","plume"]+preload("res://scripts/spells/ShapeInk.gd").PARTS
			+preload("res://scripts/spells/ShapeInk.gd").OUTLINES), "w": _integer(1, 32), "h": _integer(1, 32),
		"turn": _integer(0, 15), "pivot": _integer(0, 8), "socket": _integer(0, 8),
		"x": xy, "y": xy, "z": _integer(-8, 8), "ink": _integer(0, 3),
		"mirror": _enum(["none", "part", "tree"]).merged({"description":"Always none on the first part and inside a mirrored subtree. Mirror only a child."}),
		"pose": _enum(["still", "breathe", "blink", "stride", "sway", "flap", "extend", "rotate", "unfold", "perform"]).merged(
			{"description":"Perform is for the root only. It coordinates moving joints during a strike or recoil."}),
		"travel": _integer(0, 3), "swing": _integer(0, 2), "phase": _integer(0, 3)})
	var socket := _object({"name": _enum(["grip", "gaze", "emit", "trail"]),
		"part": _integer(1, 24), "x": _integer(-4, 4), "y": _integer(-4, 4)})
	return _object({"size": _enum([16, 24, 32]), "scale": _enum([100, 150, 200]),
		"palette": _enum(PALETTES), "period": _enum([12, 24, 36, 48]),
		"stride": _enum([8, 16, 24]), "motion": _enum(["still", "walk", "crawl", "fly", "bank"]),
		"parts": _list(part, 24).merged({"description":"First part is the only root. Use parent 0, role body, mirror none, pivot 4, socket 4, x 0, y 0. Give it visible ink 1..3."}), "sockets": _list(socket, 4, 0)})

static func _body() -> Dictionary:
	var speed := _integer(30, 900)
	var turn := _integer(30, 720)
	var reach := _integer(16, 480)
	var shape := _kind({"point": {}, "disk": {"radius": _integer(2, 180)},
		"annulus": {"start": _integer(2, 180), "end": _integer(2, 180), "width": _integer(2, 32)},
		"strip": {"width": _integer(2, 32), "points": _integer(2, 8)},
		"sector": {"reach": _integer(24, 144), "angle": _integer(15, 180), "windup": _integer(0, 30),
			"active": _integer(1, 30), "recovery": _integer(0, 60)}})
	var angular := _integer(-540, 540)
	var path := _kind({"fixed": {}, "line": {"speed": speed},
		"seek": {"speed": speed, "turn": turn, "reach": reach},
		"sortie": {"speed": speed, "turn": turn, "reach": reach, "out": _integer(1, 180), "back": _integer(1, 180)},
		"orbit": {"radius": _integer(8, 160), "angular": angular, "approach": _integer(0, 900)},
		"spiral": {"radius": _integer(0, 64), "growth": _integer(1, 240), "angular": angular},
		"rebound": {"speed": speed, "turn": _integer(0, 720), "reach": reach, "legs": _integer(1, 4)},
		"follow": {"speed": speed, "distance": _integer(0, 180)},
		"return": {"speed": speed, "age": _integer(1, 359)},
		"swing": {}, "thrust": {}, "playback": {"track": _integer(1, 2)}})
	var common := {"life": _integer(1, 360), "art": _integer(1, 4)}
	var moving := common.merged({"shape": shape, "path": path,
		"loss": _enum(["expire", "freeze", "detach"]), "track": _integer(0, 2)})
	return _kind({"shot": moving, "actor": moving, "zone": moving, "blade": moving,
		"point": common, "link": common.merged({"group": _integer(1, 8), "width": _integer(2, 32),
			"span": _integer(1, 480), "degree": _integer(1, 4),
			"relation": _enum(["both", "forward", "pair"]), "sense_until": _integer(0, 480)})})

static func _payload() -> Dictionary:
	var channel := _integer(1, 8)
	var effects := _kind({
		"damage": {"amount": _integer(1, 40)},
		"slow": {"amount": _integer(10, 50), "duration": _integer(12, 120)},
		"push": {"amount": _integer(1, 30)}, "pull": {"amount": _integer(1, 30)},
		"burn": {"amount": _integer(1, 8), "ticks": _integer(1, 5), "interval": _integer(12, 60),
			"channel": channel},
		"mark": {"channel": channel, "amount": _integer(1, 5)},
		"consume": {"channel": channel, "amount": _integer(1, 5)},
		"streak": {"channel": channel, "threshold": _integer(2, 6)},
		"stun": {"duration": _integer(6, 30)}, "hold": {"duration": _integer(6, 60)},
		"heal": {"amount": _integer(1, 8)}})
	return _object({"recipient": _enum(["enemy", "owner"]), "element": _enum(["neutral", "frost", "ember", "venom", "storm", "water"]),
		"scale": _integer(25, 150), "extra": _integer(0, 125), "share": _integer(0, 50),
		"neighbors": _integer(0, 4), "group": _integer(0, 8), "leech": _integer(0, 50),
		"bank": _integer(0, 8), "effects": _list(effects, 4)})

static func _rule() -> Dictionary:
	var num := _integer(1, 8)
	var group := _integer(1, 8)
	var body := _integer(1, 12)
	var channel := _integer(1, 8)
	var refs := _enum(["source", "target", "subject", "parent", "owner", "cast", "impact", "carried",
		"out1", "out2", "out3", "slot1", "slot2", "slot3", "slot4", "slot5", "slot6", "slot7", "slot8"])
	var filters := _kind({"phase": {"value": _integer(0, 3)}, "role": {"value": _integer(0, 3)},
		"leg": {"value": _enum(["out", "back"])}, "credit": {"value": _enum(["gun", "spell", "ally", "any"])},
		"generation": {"max": _integer(0, 3)}, "before": {"age": _integer(1, 480)},
		"mark": {"channel": channel, "min": _integer(1, 5)}, "amount": {"channel": channel, "min": _integer(1, 16)},
		"exists": {"ref": refs}, "ordinary": {}, "coverage": {"count": num, "rearm": _integer(6, 120)},
		"shot": {"max_hp": _integer(1, 40)}, "distance": {"reach": _integer(16, 480)}})
	var selector := _kind({"self": {}, "owner": {}, "subject": {}, "parent": {}, "carried": {},
		"stored": {"channel": channel}, "near": {"body": _integer(0, 12),
			"order": _enum(["nearest", "strongest", "largest", "smallest", "other", "unvisited", "nonadjacent", "free"]),
			"radius": _integer(16, 480), "limit": num},
		"members": {"body": body, "order": _enum(["first", "last"]), "limit": num},
		"incident": {"group": group, "limit": num}, "partner": {"group": group},
		"endpoints": {}, "connected": {"group": group, "hops": num, "limit": num}})
	var action := _kind({
		"create": {"body": body, "at": refs, "frame": _enum(["world", "owner", "source", "target", "subject"]),
			"heading": _enum(["aim", "move", "nearest", "strongest", "largest", "smallest", "tangent", "radial", "toward"]),
			"offset": _integer(0, 180), "angle": _integer(0, 15), "count": _integer(1, 6),
			"spread": _integer(0, 150), "exclude": {"type": "boolean"}},
		"convert": {"body": body}, "link": {"body": body, "a": refs, "b": refs},
		"store": {"channel": channel, "ref": refs}, "apply": {"payload": body, "origin": refs},
		"retire": {"ref": refs}, "phase": {"ref": refs, "value": _integer(0, 3)},
		"role": {"ref": refs, "value": _integer(0, 3)}, "swap": {"a": refs, "b": refs},
		"add": {"channel": channel, "amount": _integer(1, 16)},
		"consume": {"channel": channel, "amount": _integer(1, 16)},
		"travel": {"group": group, "hops": num, "delay": _integer(6, 60), "visits": _integer(1, 16), "fan": num},
		"transfer": {"group": group}, "turn": {}, "depart": {}, "settle": {"channel": channel},
		"anchor": {"frame": _enum(["world", "owner", "source", "target", "subject"])}})
	return _object({"source": _integer(-12, 12), "event": _enum(EVENTS), "at": _integer(0, 360),
		"tests": _list(filters, 3, 0), "select": selector, "delay": _integer(0, 180),
		"repeat": _integer(1, 6), "gap": _integer(0, 120), "each": _integer(1, 32),
		"quota": _integer(1, 64), "policy": _enum(["once", "pass", "pulse", "interval", "event"]),
		"rehit": _integer(0, 120), "actions": _list(action, 4)})

static func _build_schemas() -> Dictionary:
	var rig := _rig()
	var body := _body()
	var payload := _payload()
	var rule := _rule()
	var channel := _object({"scope": _enum(["root", "instance", "victim"]),
		"type": _enum(["handle", "point", "mark", "streak", "status", "bank", "count"]),
		"cap": _integer(1, 80), "life": _integer(1, 480), "stack": _enum(["target", "source"]),
		"loss": _enum(["time", "leave", "source"])})
	var replacements := {}
	for item in [["body", body, 12], ["payload", payload, 12], ["rule", rule, 24]]:
		replacements[item[0]] = {"id": _integer(1, item[2]), "record": item[1]}
	return {
		"set_cast": _object({"trigger": _enum(TRIGGERS), "cooldown": _integer(60, 360),
			"requires_target": {"type": "boolean"}}),
		"draw_sprite": rig, "revise_sprite": _object({"id": _integer(1, 4), "drawing": rig}),
		"define_bodies": _object({"bodies": _list(body, 4)}),
		"define_payloads": _object({"payloads": _list(payload, 4)}),
		"add_rules": _object({"channels": _list(channel, 4, 0), "rules": _list(rule, 4)}),
		"copy_ability": _object({"source": _enum([1]), "rule": _integer(1, 24), "delay": _integer(1, 180),
			"origin": _enum(["source", "owner", "impact"]), "transform": _kind({
				"scale": {"percent": _integer(25, 100)},
				"ember": {"payload": _integer(1, 12), "amount": _integer(1, 8),
					"ticks": _integer(1, 5), "interval": _integer(12, 60)}})}),
		"replace_node": _object({"changes": _list(_kind(replacements), 4)}),
		"quote": _object({}),
		"browse": _object({"section":_enum(PAGES.keys())}),
		"present": _object({"trail": _enum(["none", "dots", "ribbon"]), "sound": _enum(["quiet", "chime", "crack"]),
			"emphasis": _enum(["motion", "control", "force", "timing"]),
			"fit": _enum(["direct", "approximate"]),
			"omissions": _list(_enum(["shape", "motion", "target", "effect", "timing", "scale", "history"]), 7, 0)}),
		"ask": _object({"axis": _enum(["trigger", "target", "trade", "appearance", "timing", "history"])}),
		"decline": _object({"reason": _enum(["scope", "unsupported", "unaffordable"])}),
	}

# Responses may echo all tools with indentation. Keep nested tagged unions
# shallow. Merge tags only when all fields, types and bounds are identical.
static func _variants(variants: Array) -> Array:
	var choices := []
	var groups := []
	for variant in variants:
		var fields: Dictionary = variant.properties.duplicate()
		var tag: String = fields.kind.enum[0]
		fields.erase("kind")
		var index := groups.find(fields)
		if index<0:
			groups.append(fields)
			choices.append(_object({"kind":_enum([tag])}.merged(fields)))
		else:
			choices[index].properties.kind.enum.append(tag)
	return choices

static func _reference(name: String, shape: Dictionary, defs: Dictionary) -> Dictionary:
	if not defs.has(name): defs[name] = _compact(shape,defs)
	return {"$ref":"#/$defs/"+name}

static func _compact(shape: Dictionary, defs: Dictionary) -> Dictionary:
	if shape.has("anyOf"):
		return {"anyOf":_variants(shape.anyOf).map(func(part): return _compact(part,defs))}
	if shape.type == "array":
		return shape.merged({"items":_compact(shape.items,defs)},true)
	if shape.type != "object":
		if shape.type=="string" and shape.get("enum",[]).size() > 8 and shape.enum[0] == "source":
			defs.handle = shape
			return {"$ref":"#/$defs/handle"}
		if shape.get("enum",[]).size()==1:
			return {"type":shape.type, "const":shape.enum[0]}
		if shape.has("minimum") and shape.size()==3 and [shape.minimum,shape.maximum] in [
				[1,8],[1,12],[1,16],[1,24],[1,360],[1,4],[1,5],[2,32],[2,180],
				[0,3],[0,180],[16,480],[30,900]]:
			var key := "n%d_%d"%[shape.minimum,shape.maximum]
			defs[key] = shape
			return {"$ref":"#/$defs/"+key}
		return shape
	var properties := {}
	for key in shape.properties:
		var value: Dictionary = shape.properties[key]
		if key=="record":
			properties[key] = _reference(shape.properties.kind.enum[0],value,defs)
		elif value.has("anyOf"):
			properties[key] = _reference(key,value,defs)
		elif value.type=="array" and value.items.has("anyOf"):
			properties[key] = value.merged({"items":_reference(key,value.items,defs)},true)
		else: properties[key] = _compact(value,defs)
	return _object(properties)

static func wire_schema(name: String) -> Dictionary:
	if not _wire.has(name):
		var definitions := {}
		var compressed := _compact(schema(name),definitions)
		if not definitions.is_empty(): compressed["$defs"] = definitions
		_wire[name] = freeze(compressed)
	return _wire[name]

# Build a restricted precision schema from a private copy. The canonical
# schema and the cached wire format must stay usable by unrelated wishes.
static func _limited_record(kind: String, shape: Dictionary, avoid: Array) -> void:
	if kind=="body" and "companion" in avoid:
		shape.anyOf = shape.anyOf.filter(func(s):return "actor" not in s.properties.kind.enum)
	elif kind=="payload":
		var props: Dictionary = shape.properties
		var blocked := []
		if "damage" in avoid: blocked.append_array(["damage","burn"])
		if "heal" in avoid:
			blocked.append("heal")
			props.recipient = _enum(["enemy"])
			props.leech = _enum([0])
		props.effects.items.anyOf = props.effects.items.anyOf.filter(func(s):return s.properties.kind.enum[0] not in blocked)
	elif kind=="rule" and "heal" in avoid:
		var actions: Dictionary = shape.properties.actions.items
		actions.anyOf = actions.anyOf.filter(func(s):return "settle" not in s.properties.kind.enum)

static func restricted(name: String, avoid: Array) -> Dictionary:
	if avoid.is_empty() or name not in ["set_cast","define_bodies","define_payloads","add_rules","copy_ability","replace_node"]:
		return wire_schema(name)
	var allowed: Dictionary = schema(name).duplicate(true)
	var props: Dictionary = allowed.properties
	match name:
		"set_cast":
			if "automatic" in avoid: props.trigger = _enum(TRIGGERS.slice(1))
		"define_bodies": _limited_record("body",props.bodies.items,avoid)
		"define_payloads": _limited_record("payload",props.payloads.items,avoid)
		"add_rules": _limited_record("rule",props.rules.items,avoid)
		"replace_node":
			for option in props.changes.items.anyOf:
				_limited_record(option.properties.kind.enum[0],option.properties.record,avoid)
		"copy_ability":
			if "damage" in avoid: props.transform.anyOf = props.transform.anyOf.filter(func(s):return "ember" not in s.properties.kind.enum)
	var definitions := {}
	var result := _compact(allowed,definitions)
	if not definitions.is_empty(): result["$defs"] = definitions
	return result

static func tools(names: Array, sections := [], avoid := []) -> Array:
	var result := []
	for name in names:
		var params := restricted(name,avoid)
		if name=="browse" and not sections.is_empty():
			params = _object({"section":_enum(sections)})
		result.append({"type": "function", "name": name, "strict": true,
			"description": DESCRIPTIONS[name], "parameters": params})
	return result

static func validate(name: String, args: Variant) -> Dictionary:
	var shape := schema(name)
	if shape.is_empty():
		return {"code": "UNKNOWN_TOOL"}
	return _check(shape, args, "")

static func _check(shape: Dictionary, value: Variant, field: String) -> Dictionary:
	var error := {"code": "TYPE", "field": field}
	if shape.has("anyOf"):
		var choices := []
		for option in shape.anyOf:
			choices.append(option.properties.kind.enum[0])
			if value is Dictionary and value.get("kind") == choices.back():
				return _check(option, value, field)
		return {"code": "KIND", "field": field, "choices": choices}
	match shape.type:
		"object":
			if not value is Dictionary: return error
			for key in shape.required:
				var path: String = key if field.is_empty() else field + "." + key
				if not value.has(key):
					return {"code": "MISSING", "field": path}
				var child := _check(shape.properties[key], value[key], path)
				if not child.is_empty(): return child
			if value.size() != shape.required.size():
				return {"code": "EXTRA", "field": field}
		"array":
			if not value is Array: return error
			if value.size() < shape.minItems or value.size() > shape.maxItems:
				return {"code": "LENGTH", "field": field, "min": shape.minItems, "max": shape.maxItems}
			for i in value.size():
				var child := _check(shape.items, value[i], field + "[%d]" % i)
				if not child.is_empty(): return child
		"integer":
			if not value is int: return error
			if shape.has("minimum") and (value < shape.minimum or value > shape.maximum):
				return {"code": "RANGE", "field": field, "min": shape.minimum, "max": shape.maximum}
		"boolean":
			if not value is bool: return error
		"string":
			if not value is String: return error
	if shape.has("enum") and not value in shape.enum:
		return {"code": "OPTION", "field": field, "choices": shape.enum}
	return {}

static func freeze(value: Variant) -> Variant:
	if value is Dictionary or value is Array:
		if value.is_read_only():
			return value
		for child in (value.values() if value is Dictionary else value):
			freeze(child)
		value.make_read_only()
	return value

static func fingerprint(value: Variant) -> String:
	return JSON.stringify(value, "", true).sha256_text()

static func damage_units(base: int, scale: int, extra: int, spent: int) -> int:
	@warning_ignore("integer_division")
	return maxi(1,base*(scale+extra*spent)/100) if base>0 else 0

static func ceil_div(n: int, d: int) -> int:
	@warning_ignore("integer_division")
	return (n + d - 1) / d
