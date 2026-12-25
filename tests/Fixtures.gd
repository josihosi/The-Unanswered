extends RefCounted
## Synthetic design inputs. Nothing in this file is visible to a live model.
const STYLE := {"trail": "ribbon", "sound": "chime", "emphasis": "motion", "fit": "direct", "omissions": []}
const SHOT := {"kind": "shot", "life": 60, "art": 1, "shape": {"kind": "disk", "radius": 4},
	"path": {"kind": "line", "speed": 600}, "loss": "expire", "track": 0}
const ACTOR := {"kind": "actor", "life": 120, "art": 1, "shape": {"kind": "disk", "radius": 12},
	"path": {"kind": "fixed"}, "loss": "expire", "track": 0}
const ZONE := {"kind": "zone", "life": 90, "art": 1, "shape": {"kind": "disk", "radius": 72},
	"path": {"kind": "fixed"}, "loss": "expire", "track": 0}
const EDGE := {"kind": "link", "art": 1, "life": 90, "group": 1, "width": 4,
	"span": 180, "degree": 4, "relation": "both", "sense_until": 0}
const SELF := {"kind": "self"}
const SUBJECT := {"kind": "subject"}
const RETIRE := {"kind": "retire", "ref": "source"}

static func part(parent: int, role: String, shape: String, w: int, h: int, x := 0, y := 0, args := {}) -> Dictionary:
	return {"parent": parent, "role": role, "shape": shape, "w": w, "h": h, "x": x, "y": y,
		"turn": 0, "pivot": 4, "socket": 4, "z": 0, "ink": 2, "mirror": "none",
		"pose": "still", "travel": 0, "swing": 0, "phase": 0}.merged(args, true)

static func art(motion := "still", palette := "ice") -> Dictionary:
	var drawing := {"size": 16, "scale": 100, "palette": palette, "period": 24, "stride": 16,
		"motion": motion, "sockets": [], "parts": [part(0, "body", "diamond", 12, 8),
		part(1, "ornament", "diamond", 4, 10, 0, 0, {"ink": 3, "pose": "rotate", "swing": 1})]}
	if motion == "still": return drawing
	drawing.size = 32
	drawing.parts = [
		part(0, "body", "ellipse", 13, 11, -2, 0, {"ink": 1, "pose": "breathe", "travel": 1}),
		part(1, "head", "ellipse", 8, 8, 8, 0, {"pose": "extend", "travel": 1}),
		part(2, "eye", "ellipse", 2, 3, 2, -1, {"ink": 3, "pose": "blink"}),
		part(1, "shell", "ellipse", 8, 8, 0, 0, {"ink": 2}),
		part(4, "ornament", "rectangle", 2, 5, 0, -1, {"ink": 0, "pose": "rotate", "swing": 2})]
	drawing.sockets = [{"name": "emit", "part": 1, "x": -4, "y": 0},
		{"name": "gaze", "part": 3, "x": 0, "y": 0}]
	if motion == "fly" or motion == "bank":
		drawing.parts.append(part(1, "wing", "wedge", 11, 10, 0, -7, {"turn": 11, "ink": 2, "z": -1,
			"pose": "flap", "travel": 1, "swing": 1}))
		drawing.parts.append(part(1, "wing", "wedge", 11, 10, 0, 7, {"turn": 5, "ink": 1, "z": -1,
			"pose": "flap", "travel": 1, "swing": 1, "phase": 2}))
	else:
		for i in (4 if motion == "crawl" else 2):
			drawing.parts.append(part(1, "limb", "capsule", 3, 10, 2 + 3*(i % 2), -7 if i < 2 else 7,
				{"z": -1, "turn": 15 if i < 2 else 1, "mirror": "part", "pose": "stride", "travel": 1,
					"swing": 1, "phase": i, "ink": 2 if i % 2 else 1}))
	return drawing

static func channel(type: String, cap := 1, life := 180, scope := "root", opts := {}) -> Dictionary:
	return {"scope": scope, "type": type, "cap": cap, "life": life, "stack": "target", "loss": "time"}.merged(opts, true)

static func damage(amount: int) -> Dictionary:
	return {"kind": "damage", "amount": amount}

static func packet(effects: Array, opts := {}) -> Dictionary:
	return {"recipient": "enemy", "element": "neutral", "scale": 100, "extra": 0, "share": 0,
		"neighbors": 0, "group": 0, "leech": 0, "bank": 0, "effects": effects}.merged(opts, true)

static func apply(id := 1, origin := "source") -> Dictionary:
	return {"kind": "apply", "payload": id, "origin": origin}

static func near(radius: int, limit := 1, order := "nearest", body := 0) -> Dictionary:
	return {"kind": "near", "radius": radius, "limit": limit, "order": order, "body": body}

static func members(body: int, order := "first", limit := 1) -> Dictionary:
	return {"kind": "members", "body": body, "order": order, "limit": limit}

static func make(body: int, opts := {}) -> Dictionary:
	return {"kind": "create", "body": body, "at": "source", "frame": "world", "heading": "aim",
		"offset": 0, "angle": 0, "count": 1, "spread": 0, "exclude": false}.merged(opts, true)

static func edge(body: int, a: String, b: String) -> Dictionary:
	return {"kind": "link", "body": body, "a": a, "b": b}

static func store(id: int, ref: String) -> Dictionary:
	return {"kind": "store", "channel": id, "ref": ref}

static func rule(source: int, event: String, selector: Dictionary, actions: Array, quota := 1, opts := {}) -> Dictionary:
	return {"source": source, "event": event, "at": 0, "tests": [], "select": selector,
		"delay": 0, "repeat": 1, "gap": 0, "each": 1, "quota": quota, "policy": "event", "rehit": 0,
		"actions": actions}.merged(opts, true)

static func cast(actions: Array) -> Dictionary:
	return rule(0, "cast", SELF, actions)

static func definition(bodies: Array, payloads: Array, rules: Array, options := {}) -> Dictionary:
	return {"cast": {"trigger": "invoke", "cooldown": options.get("cooldown", 300), "requires_target": false},
		"drawings": options.get("drawings", [art()]), "bodies": bodies, "payloads": payloads,
		"rules": rules, "channels": options.get("channels", []), "copy": options.get("copy", {})}

static func edits(d: Dictionary) -> Array:
	var result := [["set_cast", d.cast]]
	for rig in d.drawings: result.append(["draw_sprite", rig])
	for key in ["bodies", "payloads", "rules"]:
		for i in range(0, d[key].size(), 4):
			var group := {key: d[key].slice(i, i + 4)}
			if key == "rules": group.channels = d.channels if i == 0 else []
			result.append(["add_rules" if key == "rules" else "define_" + key, group])
	if not d.copy.is_empty(): result.append(["copy_ability", d.copy])
	result.append(["present", STYLE])
	return result

static func mesh(order := "first", delay := 12) -> Dictionary:
	return definition([
		ACTOR.merged({"life": 108, "path": {"kind": "orbit", "radius": 60, "angular": 180, "approach": 0}}, true),
		{"kind": "point", "art": 2, "life": 192},
		EDGE.merged({"life": 192, "art": 2, "sense_until": 120}, true)],
		[packet([{"kind": "slow", "amount": 10, "duration": 12}]), packet([damage(3)])], [
		cast([make(1)]),
		rule(1, "spawn", SELF, [make(2), store(1, "out1")]),
		rule(1, "timer", SELF, [make(2), edge(3, "slot1", "out1"), store(1, "out1")], 5,
			{"at": 20, "repeat": 5, "gap": 20}),
		rule(2, "spawn", near(108, 1, "nonadjacent", 2), [edge(3, "source", "target")]),
		rule(3, "cross", SUBJECT, [apply(1)], 6, {"policy": "once"}),
		rule(0, "timer", members(3, order), [{"kind": "travel", "group": 1, "hops": 5, "visits": 6,
			"delay": delay, "fan": 4}], 1, {"at": 120}),
		rule(3, "arrival", near(32, 2), [apply(2)], 12)],
		{"channels": [channel("handle", 1, 300)], "drawings": [art("crawl", "amber"), art()]})

static func bell() -> Dictionary:
	return definition([ACTOR, ZONE.merged({"life": 24,
		"shape": {"kind": "annulus", "start": 8, "end": 128, "width": 5}}, true)],
		[packet([damage(1), {"kind": "streak", "channel": 1, "threshold": 3}]),
		packet([{"kind": "stun", "duration": 18}])], [
		cast([make(1)]),
		rule(1, "timer", SELF, [make(2)], 3, {"at": 12, "repeat": 3, "gap": 30}),
		rule(2, "enter", SUBJECT, [apply(1)], 6, {"each": 2, "policy": "pulse"}),
		rule(-1, "threshold", SUBJECT, [apply(2)], 2)],
		{"channels": [channel("streak", 3, 48, "victim")], "cooldown": 180})
