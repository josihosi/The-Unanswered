extends RefCounted
## Synthetic design inputs. Nothing in this file is visible to a live model.
const D := preload("res://tests/Drawings.gd")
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
			drawing.parts.append(part(1, "limb", "capsule", 3, 10, 2 + 3*(i % 2), -7 if i < 2 and motion == "crawl" else 7,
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
		{"channels": [channel("handle", 1, 300)], "drawings": [D.silk(), art()]})

static func bell() -> Dictionary:
	return definition([ACTOR, ZONE.merged({"life": 24, "art": 2,
		"shape": {"kind": "annulus", "start": 8, "end": 128, "width": 5}}, true)],
		[packet([damage(1), {"kind": "streak", "channel": 1, "threshold": 3}]),
		packet([{"kind": "stun", "duration": 18}])], [
		cast([make(1)]),
		rule(1, "timer", SELF, [make(2)], 3, {"at": 12, "repeat": 3, "gap": 30}),
		rule(2, "enter", SUBJECT, [apply(1)], 6, {"each": 2, "policy": "pulse"}),
		rule(-1, "threshold", SUBJECT, [apply(2)], 2)],
		{"drawings":[D.chime(),art("still","amber")], "channels": [channel("streak", 3, 48, "victim")], "cooldown": 180})

static func launch(id := 1, opts := {}) -> Dictionary:
	return make(id,{"heading":"radial"}.merged(opts,true))

static func mobile(prototype: Dictionary, life: int, path: Dictionary, opts := {}) -> Dictionary:
	return prototype.merged({"life":life,"path":path}.merged(opts,true),true)

static func disk(r: int) -> Dictionary:
	return {"kind":"disk","radius":r}

static func ring(life: int, start: int, end: int, width: int) -> Dictionary:
	return ZONE.merged({"life":life,"shape":{"kind":"annulus","start":start,"end":end,"width":width}},true)

static func repeat_at(age: int, count := 1, gap := 0, opts := {}) -> Dictionary:
	return {"at":age,"repeat":count,"gap":gap}.merged(opts,true)

static func spiral() -> Dictionary:
	return definition([mobile(SHOT,90,{"kind":"spiral","radius":0,"growth":120,"angular":180})],
		[packet([damage(6)])],[cast([launch(1,{"frame":"owner"})]),
		rule(1,"contact",SUBJECT,[apply()],2,{"each":2,"policy":"once"})])

static func carrier() -> Dictionary:
	return definition([mobile(ACTOR,96,{"kind":"seek","speed":240,"turn":360,"reach":240}),
		ZONE.merged({"life":54,"art":2,"shape":disk(48)},true)],
		[packet([{"kind":"hold","duration":36}]),packet([damage(2)],{"element":"venom"}),packet([damage(3)])],
		[cast([launch()]),rule(1,"contact",SUBJECT,[apply(),make(2,{"at":"impact"})],1,{"tests":[{"kind":"ordinary"}]}),
		rule(2,"stay",SUBJECT,[apply(2)],6,{"each":6,"policy":"interval","rehit":12}),
		rule(1,"release",SUBJECT,[apply(3)])],
		{"drawings":[D.wool(),D.mist()]})

static func trail() -> Dictionary:
	return definition([SHOT, mobile(ZONE,66,{"kind":"fixed"},{"art":2,"shape":{"kind":"strip","points":8,"width":5}})],
		[packet([damage(2),{"kind":"burn","amount":2,"ticks":2,"interval":12,"channel":1}],{"element":"ember"}),
		packet([{"kind":"burn","amount":1,"ticks":3,"interval":12,"channel":1}],{"element":"ember"})],
		[cast([launch()]),rule(1,"contact",SUBJECT,[apply(),RETIRE]),
		rule(-1,"hit",SELF,[make(2,{"at":"subject","frame":"subject","exclude":true})]),
		rule(2,"enter",SUBJECT,[apply(2)],3,{"policy":"once","each":3})],
		{"drawings":[art(),D.flare()],"channels":[channel("status",1,48,"victim")]})

static func fragments() -> Dictionary:
	return definition([SHOT,mobile(SHOT,32,{"kind":"line","speed":540})],
		[packet([damage(3)]),packet([damage(4),{"kind":"slow","duration":24,"amount":25}],{"element":"frost"})],
		[cast([launch()]),rule(1,"contact",SUBJECT,[apply(),RETIRE]),
		rule(-1,"hit",SELF,[make(2,{"at":"impact","heading":"tangent","count":2,"spread":30,"exclude":true})]),
		rule(2,"contact",SUBJECT,[apply(2),RETIRE],2)])

static func bats() -> Dictionary:
	return definition([mobile(SHOT,84,{"kind":"rebound","speed":360,"turn":480,"reach":300,"legs":2})],
		[packet([damage(3)])],[cast([launch()]),rule(1,"contact",SUBJECT,[apply()],2,{"each":2,"policy":"once"})],
		{"drawings":[D.wings()]})

static func blade() -> Dictionary:
	var sector := {"kind":"sector","reach":110,"windup":10,"active":12,"recovery":8,"angle":120}
	return definition([mobile(ACTOR,30,{"kind":"swing"},{"kind":"blade","shape":sector})],
		[packet([damage(4),{"kind":"push","amount":25}])],
		[cast([launch(1,{"frame":"owner"})]),rule(1,"contact",SUBJECT,[apply(1,"owner")],3,{"each":3,"policy":"once"})],
		{"drawings":[D.sword()]})

static func garden() -> Dictionary:
	return definition([ZONE.merged({"shape":disk(160)},true),ACTOR.merged({"life":84,"art":2},true),
		mobile(SHOT,30,{"kind":"line","speed":600})],
		[packet([damage(4)]),packet([damage(2)])],[
		cast([launch()]),
		rule(1,"arena_death",SELF,[make(2,{"at":"impact"})],2,{"each":2,"tests":[{"kind":"credit","value":"gun"}]}),
		rule(2,"timer",near(180),[make(3,{"heading":"toward"})],6,repeat_at(18)),
		rule(3,"contact",SUBJECT,[apply(),RETIRE],6),
		rule(-1,"hit",SELF,[make(2,{"at":"impact"})],4,{"delay":1,"tests":[{"kind":"generation","max":1}]}),
		rule(2,"contact",SUBJECT,[apply(2)],6,{"policy":"once"})],
		{"drawings":[art(),D.sprout()]})

static func lantern() -> Dictionary:
	return definition([ACTOR.merged({"life":108},true),ring(36,8,170,6).merged({"art":2},true)],
		[packet([{"kind":"pull","amount":10}]),packet([{"kind":"push","amount":15}])],[
		cast([launch()]),rule(1,"timer",near(150,2),[apply()],4,repeat_at(12,2,12)),
		rule(1,"timer",SELF,[{"kind":"phase","ref":"source","value":1}],1,repeat_at(30)),
		rule(1,"phase",SELF,[make(2)],2,{"repeat":2,"gap":36}),
		rule(2,"enter",SUBJECT,[apply(2)],6,{"each":3,"policy":"pulse"})],
		{"drawings":[D.lamp(),art("still","violet")]})

static func frost() -> Dictionary:
	return definition([mobile(SHOT,30,{"kind":"line","speed":480})],
		[packet([damage(8),{"kind":"slow","amount":20,"duration":30}],{"element":"frost"})],
		[cast([launch()]), rule(1,"contact",SUBJECT,[apply(),RETIRE])])

static func mirror() -> Dictionary:
	return definition([mobile(ACTOR,150,{"kind":"orbit","radius":64,"angular":180,"approach":0})],[],
		[cast([launch()]),rule(1,"spawn",SELF,[{"kind":"role","ref":"source","value":1}])],
		{"drawings":[D.glass()],"cooldown":240,
		"copy":{"source":1,"rule":2,"delay":120,"origin":"source",
		"transform":{"kind":"ember","payload":1,"amount":2,"ticks":2,"interval":12}}})

static func boomerang() -> Dictionary:
	return definition([mobile(SHOT,90,{"kind":"return","age":30,"speed":360})],
		[packet([{"kind":"mark","amount":1,"channel":1}]),packet([{"kind":"consume","amount":1,"channel":1},damage(6)])],
		[cast([launch()]),
		rule(1,"contact",SUBJECT,[apply()],3,{"each":3,"policy":"pass","tests":[{"kind":"leg","value":"out"}]}),
		rule(1,"contact",SUBJECT,[apply(2)],3,{"each":3,"policy":"pass","tests":[{"kind":"leg","value":"back"},
			{"kind":"mark","min":1,"channel":1}]})],{"channels":[channel("mark",1,120,"victim")],"drawings":[D.hook()]})

static func moons() -> Dictionary:
	return definition([mobile(ACTOR,60,{"kind":"orbit","radius":72,"angular":180,"approach":0}),
		mobile(ACTOR,90,{"kind":"orbit","radius":32,"angular":180,"approach":360},{"art":2})],
		[packet([damage(3)])],[cast([launch(1,{"frame":"owner"})]),
		rule(1,"timer",near(300,1,"unvisited"),[make(2,{"frame":"target"})],2,repeat_at(24,2,24)),
		rule(2,"contact",SUBJECT,[apply()],4,{"each":2,"policy":"once"})],
		{"drawings":[D.crescent(),D.crescent().merged({"scale":100,"palette":"ice"},true)]})

static func flock() -> Dictionary:
	return definition([mobile(ACTOR,180,{"kind":"sortie","speed":360,"turn":720,"reach":300,"out":30,"back":36})],
		[packet([damage(4)],{"leech":50,"bank":1})],[rule(0,"cast",near(200,2,"unvisited"),[make(1,{"heading":"toward"})],2),
		rule(1,"contact",SUBJECT,[apply(),{"kind":"turn"}],4,{"each":2,"policy":"pass","tests":[{"kind":"leg","value":"out"}]}),
		rule(1,"return",SELF,[{"kind":"settle","channel":1}],4,{"each":2}),
		rule(1,"return",SELF,[{"kind":"depart"}],2,{"delay":6})],
		{"drawings":[D.wings().merged({"palette":"jade"},true)],"cooldown":240,"channels":[channel("bank",20,60,"instance")]})

static func procession() -> Dictionary:
	return definition([ZONE.merged({"life":120,"shape":disk(180)},true),
		mobile(ACTOR,144,{"kind":"follow","speed":450,"distance":36},{"art":2})],
		[packet([damage(4)])],[cast([launch()]),rule(1,"arena_death",SELF,[{"kind":"convert","body":2}],2,{"each":2}),
		rule(2,"timer",near(240),[apply()],4,repeat_at(42,2,60))],
		{"drawings":[art(),D.ghost()]})

static func lightning() -> Dictionary:
	return definition([EDGE],[packet([damage(3)]),packet([damage(2)])],[
		rule(0,"cast",near(180,1,"unvisited"),[apply()]),
		rule(-1,"hit",near(160,1,"unvisited"),[edge(1,"subject","target"),apply(1,"impact")],2,
			{"each":2,"delay":6,"tests":[{"kind":"generation","max":1}]}),
		rule(1,"cross",SUBJECT,[apply(2)],4,{"each":2,"policy":"once"})],{"cooldown":180})

static func portal(split := true, history := false) -> Dictionary:
	var def := definition([mobile(ACTOR,19,{"kind":"line","speed":720}),
		ZONE.merged({"shape":disk(14),"art":2},true),EDGE.merged({"relation":"pair","degree":1,"art":2},true),
		mobile(SHOT,60,{"kind":"line","speed":600},{"art":2,"track":1 if history else 0})],
		[packet([damage(4)])],[cast([launch()]),rule(1,"spawn",SELF,[store(1,"source")]),
		rule(1,"timer",SELF,[launch(2),store(2,"out1")],1,repeat_at(4)),
		rule(1,"timer",SELF,[launch(2),edge(3,"slot2","out1"),launch(4,{"at":"slot1"})],1,repeat_at(19)),
		rule(4,"contact",SELF,[{"kind":"transfer","group":1}]),
		rule(4,"contact",SUBJECT,[apply()] if history else [apply(),RETIRE])],
		{"cooldown":180,"drawings":[D.beetle(),art()],"channels":[channel("point"),channel("handle")]})
	if split:
		def.bodies.append(SHOT.merged({"life":36,"art":2},true))
		def.rules.append(rule(4,"transfer",SELF,[make(5,{"heading":"tangent","count":2,"spread":25}),RETIRE]))
		def.rules.append(rule(5,"contact",SUBJECT,[apply(),RETIRE],2))
	if history:
		def.bodies[3].path.speed = 360
		def.bodies.append(mobile(SHOT,60,{"kind":"playback","track":1},{"art":2}))
		def.rules.append(rule(4,"expire",SELF,[make(5,{"at":"impact"})],1,{"delay":6}))
		def.rules.append(rule(5,"contact",SUBJECT,[apply()]))
	return def

static func tortoise() -> Dictionary:
	return definition([ACTOR.merged({"life":240,"shape":disk(60)},true),SHOT.merged({"life":36,"art":2},true)],
		[packet([damage(4)])],[cast([launch(1,{"offset":100})]),
		rule(1,"catch",SELF,[{"kind":"add","channel":1,"amount":1}],3,{"each":3,"tests":[
			{"kind":"shot","max_hp":16},{"kind":"phase","value":0},{"kind":"before","age":234}]}),
		rule(1,"threshold",SELF,[{"kind":"consume","channel":1,"amount":3},{"kind":"phase","ref":"source","value":1}],
			1,{"tests":[{"kind":"amount","channel":1,"min":3}]}),
		rule(1,"phase",SELF,[launch(2,{"count":3,"spread":40}),RETIRE],1,{"delay":6}),
		rule(2,"contact",SUBJECT,[apply(),RETIRE],3)],
		{"channels":[channel("count",3,240,"instance")],"drawings":[D.shell(),art()]})

static func heron() -> Dictionary:
	return definition([mobile(ACTOR,64,{"kind":"line","speed":240}),
		ZONE.merged({"shape":disk(9),"art":2},true),mobile(ACTOR,90,{"kind":"seek","reach":240,"speed":300,"turn":540},{"art":3})],
		[packet([damage(4)])],[cast([launch()]),rule(1,"timer",SELF,[make(2)],3,repeat_at(20,3,20)),
		rule(2,"enter",SUBJECT,[make(3,{"heading":"toward"}),RETIRE],3),rule(3,"contact",SUBJECT,[apply(),RETIRE],3)],
		{"drawings":[D.seabird(),art(),D.seabird().merged({"scale":100,"palette":"ice"},true)]})

static func twins() -> Dictionary:
	return definition([ACTOR.merged({"life":150},true)],[packet([{"kind":"pull","amount":10}]),
		packet([{"kind":"stun","duration":12}])],
		[cast([launch(1,{"angle":8,"offset":90}),store(1,"out1"),launch(1,{"offset":90}),store(2,"out3")]),
		rule(0,"timer",SELF,[{"kind":"role","ref":"slot2","value":1}],1,repeat_at(1)),
		rule(0,"timer",SELF,[{"kind":"swap","a":"slot1","b":"slot2"}],2,repeat_at(60,2,60)),
		rule(1,"timer",near(70),[apply()],3,repeat_at(12,3,60,{"tests":[{"kind":"role","value":0}]})),
		rule(1,"timer",near(70),[apply(2)],3,repeat_at(12,3,60,{"tests":[{"kind":"role","value":1}]}))],
		{"drawings":[D.spirit()],"channels":[channel("handle"),channel("handle")]})

static func network(triangle := false) -> Dictionary:
	var d := definition([ACTOR,EDGE],[packet([damage(20)],{"share":30,"neighbors":2,"group":1})],
		[cast([launch()]),rule(1,"spawn",near(180,1,"unvisited"),[store(1,"target")]),
		rule(1,"timer",near(180,2,"unvisited"),[edge(2,"slot1","target")],2,repeat_at(1)),
		rule(1,"timer",{"kind":"stored","channel":1},[apply()],1,repeat_at(24))],
		{"cooldown":180,"drawings":[D.tide()],"channels":[channel("handle")]})
	if triangle:
		d.channels.append(channel("handle"))
		d.rules[2].select.limit = 1
		d.rules[2].quota = 1
		d.rules[2].actions.append(store(2,"target"))
		d.rules.append(rule(1,"timer",near(180,1,"unvisited"),[edge(2,"slot1","target"),edge(2,"slot2","target")],1,repeat_at(2)))
	return d

static func hourglass() -> Dictionary:
	return definition([mobile(SHOT,60,{"kind":"orbit","radius":100,"angular":180,"approach":0},{"track":1}),
		mobile(SHOT,60,{"kind":"playback","track":1},{"art":2})],
		[packet([damage(5)])],[cast([launch()]),rule(1,"contact",SUBJECT,[apply()]),
		rule(1,"expire",SELF,[make(2,{"at":"impact"})],1,{"delay":6}),rule(2,"contact",SUBJECT,[apply()])],
		{"drawings":[D.dial(),art()]})

static func choir(variant := "") -> Dictionary:
	var d := definition([ACTOR,ring(36,8,152,8).merged({"art":2},true)],
		[packet([{"kind":"stun","duration":18}])],[cast([launch(1,{"count":3,"offset":60})]),
		rule(1,"timer",SELF,[make(2)],3,repeat_at(12)),
		rule(2,"coverage",SUBJECT,[apply()],2,{"each":2,"policy":"once","tests":[{"kind":"coverage","count":3,"rearm":12}]})],
		{"cooldown":180,"drawings":[D.singer(),art("still","jade")]})
	if variant == "single":
		d.rules[0].actions[0].count = 1
		d.rules[1].actions[0].count = 3
	if variant == "late":
		d.rules[0].actions = [launch(1,{"offset":60}),launch(1,{"angle":5,"offset":60}),
			launch(1,{"angle":11,"offset":60}),{"kind":"role","ref":"out3","value":1}]
		d.rules[1].tests = [{"kind":"role","value":0}]
		d.rules[1].quota = 2
		d.rules.append(rule(1,"timer",SELF,[make(2)],1,repeat_at(66,1,0,{"tests":[{"kind":"role","value":1}]})))
	return d
