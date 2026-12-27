extends RefCounted
## Transactional, pure builder. No API call, mutable run or scene object here.
const C := preload("res://scripts/spells/SpellContract.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Choices := preload("res://scripts/spells/SpellChoices.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Allocation := preload("res://scripts/spells/SpellAllocation.gd")
const Budget := preload("res://scripts/spells/SpellBudget.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")

class Compiled extends RefCounted:
	var _data: Dictionary
	var data: Dictionary:
		get: return _data
	func _init(record: Dictionary) -> void:
		_data = record

static func blank() -> Dictionary:
	return {"version": C.VERSION, "cast": {}, "drawings": [], "bodies": [], "payloads": [],
		"channels": [], "rules": [], "copy": {}, "style": {}}

static func legal(d: Dictionary, prior := {}) -> Array:
	var names := ["set_cast", "ask", "decline"]
	if d.cast.is_empty(): return names
	names.append("quote")
	if d.drawings.size() < 4: names.append("draw_sprite")
	if d.drawings.is_empty(): return names
	names.append("revise_sprite")
	if d.bodies.size() < 12: names.append("define_bodies")
	if d.payloads.size() < 12: names.append("define_payloads")
	if d.bodies.size() + d.payloads.size() > 0: names.append("replace_node")
	if d.bodies.is_empty(): return names
	if d.rules.size() < 24: names.append("add_rules")
	if not d.rules.is_empty():
		if not prior.is_empty() and prior.spell.data.source.copy.is_empty() and d.copy.is_empty():
			names.append("copy_ability")
		names.append("present")
	return names

static func _reject(error: Dictionary) -> Dictionary:
	return {"ok": false, "feedback": error.merged({"ok": false})}

static func edit(d: Dictionary, name: String, args: Variant, prior := {}) -> Dictionary:
	if not name in legal(d, prior): return _reject({"code": "PHASE"})
	var err := C.validate(name, args)
	if not err.is_empty(): return _reject(err)
	var candidate := d.duplicate(true)
	var a: Dictionary = args.duplicate(true)
	var feedback := {"ok": true}
	match name:
		"ask", "decline": return {"ok": true, "terminal": name, "fact": a}
		"set_cast": candidate.cast = a
		"draw_sprite":
			candidate.drawings.append(a)
			feedback.drawing = candidate.drawings.size()
		"revise_sprite":
			if a.id > candidate.drawings.size(): return _reject({"code": "DRAWING"})
			candidate.drawings[a.id-1] = a.drawing
			feedback.drawing = a.id
		"define_bodies", "define_payloads", "add_rules":
			for key in a:
				var size: int = candidate[key].size()
				candidate[key].append_array(a[key])
				feedback[key] = range(size + 1, candidate[key].size() + 1)
		"copy_ability": candidate.copy = a
		"replace_node":
			var changed := {}
			for change in a.changes:
				var group: String = {"body": "bodies", "payload": "payloads", "rule": "rules"}[change.kind]
				var token: String = group + str(change.id)
				if changed.has(token) or change.id > d[group].size():
					return _reject({"code": "HANDLE"})
				changed[token] = true
				candidate[group][change.id - 1] = change.record
		"present": candidate.style = a
		"quote": pass
	var result := compile(candidate, name == "present", prior, [], feedback.has("drawing"))
	if result.has("code"):
		if result.code == "OVER_POWER" and name in ["add_rules", "replace_node", "define_payloads"]:
			result.weaker = fit(candidate, prior, true)
		return _reject(result)
	for key in ["power", "budget", "remaining", "last", "applications", "min_cooldown"]:
		feedback[key] = result.bounds[key]
	if feedback.has("drawing"): feedback.silhouette = result.metrics[feedback.drawing-1]
	if feedback.has("payloads"):
		feedback.prices = a.payloads.map(func(p): return Budget.payload(p).power)
	feedback.open = result.open
	feedback.next_tools = legal(candidate, prior)
	if name == "quote":
		feedback.bounds = result.bounds
		var copy := candidate.duplicate(true)
		copy.style = {"trail": "none", "sound": "quiet", "emphasis": "motion", "fit": "direct", "omissions": []}
		var review := compile(copy, true, prior)
		if review.has("spell"): result.review = review.spell
		else: feedback.incomplete = review.code
	result.ok = true
	result.draft = candidate
	result.feedback = feedback
	return result

static func fit(d: Dictionary, prior: Dictionary, include_support := false, default_travel := false) -> Dictionary:
	# Precision hints are edits to local handles only. A copied predecessor
	# contributes its full cost but is never rewritten in the new graph.
	if not _validate(d,false).is_empty(): return {}
	var copy := d.duplicate(true)
	if not copy.copy.is_empty() and not _copy(copy,prior).is_empty(): return {}
	var graph := Graph.check(copy,false,not copy.copy.is_empty())
	if graph.has("code"): return {}
	return Allocation.fit(copy,graph,d.payloads.size(),d.bodies.size() if include_support else 0,default_travel)

static func _validate(d: Dictionary, final: bool) -> Dictionary:
	var shape := blank()
	if d.size() != shape.size() or d.get("version") != C.VERSION: return {"code": "VERSION"}
	for key in shape:
		if typeof(d.get(key)) != typeof(shape[key]): return {"code": "SPEC"}
	for key in C.LIMITS:
		if d[key].size() > C.LIMITS[key]: return {"code": "LIMIT", "field": key, "allowed": C.LIMITS[key]}
	var error := C.validate("set_cast", d.cast)
	if not error.is_empty(): return error
	if d.cast.cooldown % 6: return {"code": "COOLDOWN_GRID", "multiple": 6}
	if not d.copy.is_empty():
		error = C.validate("copy_ability", d.copy)
		if not error.is_empty(): return error
	if final:
		error = C.validate("present", d.style)
		if not error.is_empty(): return error
		if (d.style.fit == "direct") != d.style.omissions.is_empty(): return {"code": "OMISSION"}
		if d.drawings.is_empty() or d.bodies.is_empty(): return {"code": "NEED_ART_AND_BODY"}
	for key in ["bodies", "payloads", "rules", "channels"]:
		var op: String = {"bodies": "define_bodies", "payloads": "define_payloads",
			"rules": "add_rules", "channels": "add_rules"}[key]
		for record in d[key]:
			error = Options.validate(record,C.schema(op).properties[key].items,key)
			if not error.is_empty(): return error
	return {}

static func _upgrade(d: Dictionary, change: Dictionary) -> bool:
	var id: int = change.id - 1
	if id < 0: return false
	var field: String = change.field
	if field in ["damage","burn","slow","push","pull"]:
		if id>=d.payloads.size(): return false
		var p: Dictionary = d.payloads[id]
		var effect := Graph.named(p.effects,field)
		if effect.is_empty(): return false
		if field=="damage":
			# One paid pick, one repriced graph. Cross integer plateaus
			# without charging for raw increments which pay no extra HP.
			var initial := Graph.direct_units(p)
			while effect.amount<40:
				effect.amount += 1
				if Graph.direct_units(p)>initial: return true
			return false
		effect.amount += 1 if field=="burn" else 2
		return effect.amount<={"burn":8,"slow":50,"push":30,"pull":30}[field]
	if field == "hop":
		if id >= d.rules.size(): return false
		var action := Graph.named(d.rules[id].actions, "travel")
		if action.is_empty() or action.delay <= 6: return false
		action.delay -= 1
		return true
	if id >= d.bodies.size(): return false
	var body: Dictionary = d.bodies[id]
	if field == "life" and body.kind in ["actor", "link", "point", "zone"]:
		body.life += 6
		return body.life <= 360
	if field in ["radius", "reach"] and body.get("shape", {}).has(field):
		body.shape[field] += 8
		if body.has("ramp") and not Options.Progress.within_cap(body): return false
		return body.shape[field] <= (180 if field == "radius" else 144)
	return false

static func _copy(d: Dictionary, prior: Dictionary) -> Dictionary:
	if prior.is_empty(): return {"code": "NO_HISTORY"}
	var saved: Dictionary = prior.spell.data
	if not saved.get("choice",{}).is_empty() or d.rules.any(func(r):return r.has("branch")):
		return {"code":"COPY_CHOICE","hint":"A prior multi-mode ability cannot be replayed as a single launch."}
	if not saved.source.copy.is_empty(): return {"code": "NESTED_COPY"}
	if d.copy.rule > d.rules.size(): return {"code": "COPY_SOURCE"}
	var old: Dictionary = saved.effective.duplicate(true)
	var transform: Dictionary = d.copy.transform
	if transform.kind == "ember":
		if transform.payload > old.payloads.size(): return {"code": "MISSING_RIDER"}
		var p: Dictionary = old.payloads[transform.payload-1]
		var slow := Graph.named(p.effects, "slow")
		if p.element != "frost" or slow.is_empty() or not Graph.named(p.effects, "burn").is_empty():
			return {"code": "MISSING_RIDER"}
		p.element = "ember"
		old.channels.append({"scope": "victim", "type": "status", "cap": 1, "stack": "target",
			"life": transform.interval * transform.ticks + 1, "loss": "time"})
		p.effects[p.effects.find(slow)] = {"kind": "burn", "amount": transform.amount,
			"ticks": transform.ticks, "interval": transform.interval, "channel": old.channels.size()}
	else:
		for p in old.payloads:
			for e in p.effects:
				if e.kind in ["damage", "burn", "push", "pull", "slow", "heal"]:
					e.amount = maxi(10 if e.kind == "slow" else 1, floori(e.amount * transform.percent / 100.0))
	for key in C.LIMITS:
		if d[key].size() + old[key].size() > C.LIMITS[key]: return {"code": "COPY_LIMIT", "field": key}
	# The expansion is independent even if local handles, tags and marks collide.
	var nb: int = d.bodies.size()
	var np: int = d.payloads.size()
	var nc: int = d.channels.size()
	var nt := 0
	var ng := 0
	for b in d.bodies:
		nt = maxi(nt, b.get("track", 0))
		ng = maxi(ng, b.get("group", 0))
	for b in old.bodies:
		b.art += d.drawings.size()
		if b.has("group"): b.group += ng
		if b.get("track", 0): b.track += nt
		if b.get("path", {}).has("track"): b.path.track += nt
		if b.get("track", 0) > 2 or b.get("group", 0) > 8: return {"code": "COPY_LIMIT"}
	for p in old.payloads:
		if p.bank: p.bank += nc
		if p.group: p.group += ng
		for e in p.effects:
			if e.has("channel"): e.channel += nc
	for r in old.rules:
		if r.has("peer"): r.peer += nb
		r.source = 100 if r.source == 0 else (r.source + nb if r.source > 0 else r.source - np)
		for item in [r.select] + r.actions + r.tests:
			if item.get("body", 0): item.body += nb
			if item.has("channel"): item.channel += nc
			if item.has("payload"): item.payload += np
			if item.has("group"): item.group += ng
			for field in ["a", "b", "ref", "origin", "at"]:
				if item.get(field) is String and item[field].begins_with("slot"):
					item[field] = "slot" + str(int(item[field].right(1)) + nc)
	for key in C.LIMITS: d[key].append_array(old[key])
	return {}

## A price preview for closed, original drafts. It cannot return a spell,
## accept a copy or grant an upgrade. Check every rule and dependency with
## final semantics, without rasterizing the same drawing for each price.
## Actual composition, simulation and offer still require full compilation.
static func price_preview(spec: Dictionary) -> Dictionary:
	var error := _validate(spec,true)
	if not error.is_empty(): return error
	if not spec.copy.is_empty(): return {"code":"COPY"}
	var graph := Graph.check(spec,true,false)
	if graph.has("code"): return graph
	var cost := Budget.new().price(spec,graph,spec.cast.cooldown,0,true)
	if cost.has("code"): return cost
	return {"bounds":cost}

# A different art index or palette cannot prove a transformation.
# Compare opaque silhouettes at a common canvas resolution, ignoring ink.
# Only the table of visible transitions survives compilation.
static func _mask(size: int, pixels: PackedByteArray) -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(32*32)
	for y in 32:
		for x in 32:
			var index := floori((y+0.5)*size/32.0)*size + floori((x+0.5)*size/32.0)
			mask[32*y+x] = int(pixels[index]!=0)
	return mask

static func _outline_changes(bodies: Array, masks: Array) -> Array:
	var table := []
	for i in masks.size():
		var row := []
		for j in masks.size():
			if i==j: row.append(false)
			elif j<i: row.append(table[j][i])
			else:
				var shared := 0
				var covered := 0
				for k in masks[i].size():
					shared += masks[i][k] & masks[j][k]
					covered += masks[i][k] | masks[j][k]
				row.append(covered>0 and 100*shared<85*covered)
		table.append(row)
	var changes := []
	for body in bodies:
		var row := []
		for next in bodies:
			row.append(table[body.get("art",1)-1][next.get("art",1)-1])
		changes.append(row)
	return changes

static func compile(spec: Dictionary, final := true, prior := {}, upgrades := [], check_art := true) -> Dictionary:
	var error := _validate(spec, final)
	if not error.is_empty(): return error
	var d := spec.duplicate(true)
	var cadence := 0
	if upgrades.size() > 19: return {"code": "UPGRADE_LIMIT"}
	var looks := Choices.look_slots(d) if not upgrades.is_empty() else []
	for change in upgrades:
		if change == {"id": 0, "field": "cadence"}:
			cadence += 2
			continue
		var ids := Choices.matching(looks,change.field,change.id)
		if ids.is_empty(): return {"code":"UPGRADE"}
		for id in ids:
			if not _upgrade(d,{"id":id,"field":change.field}): return {"code":"UPGRADE"}
	var cooldown := C.ceil_div(d.cast.cooldown * 100, 100 + cadence)
	if cooldown < 60: return {"code": "COOLDOWN_FLOOR"}
	var copied := ""
	var copy_aim := Vector2.RIGHT
	if not d.copy.is_empty():
		error = _copy(d, prior)
		if not error.is_empty(): return error
		copied = prior.id
		copy_aim = prior.aim
	var metrics := []
	var masks := []
	var bytes := 0
	if final or check_art:
		for item in d.drawings:
			if not item is Dictionary: return {"code": "DRAWING"}
			var raster := Art.raster(item)
			if raster.has("code"): return raster
			if final and d.drawings.size()>1: masks.append(_mask(item.size,raster.tracks.idle[0].pixels))
			metrics.append(raster.metrics)
			bytes += raster.bytes
		if bytes > 393216: return {"code": "ATLAS_SIZE"}
	var graph := Graph.check(d, final, not upgrades.is_empty() or not copied.is_empty())
	if graph.has("code"): return graph
	var cost := Budget.new().price(d, graph, cooldown, upgrades.size(), final)
	if cost.has("code"): return cost
	var result := {"bounds": cost, "metrics": metrics, "open": graph.open}
	if not final: return result
	var bodies: Array = d.bodies.duplicate(true)
	for body in bodies:
		body.erase("art")
		body.erase("cue")
		body.erase("art_extent")
	var mechanics := C.fingerprint([C.RULES, d.cast, cooldown, bodies, d.rules, d.payloads, d.channels, d.copy, copy_aim])
	var draw_key := C.fingerprint([C.DRAW_DOMAIN, d.cast, cooldown, bodies, d.rules, d.payloads, d.channels, d.copy, copy_aim])
	var topology := []
	for r in d.rules:
		topology.append([r.source, r.event, r.select.kind, r.actions.map(func(a): return [a.kind, a.get("body"), a.get("payload")])])
	var identity := C.fingerprint([C.RULES, Art.VERSION, spec, upgrades, cost, copied])
	var record := {"source": spec.duplicate(true), "effective": d, "trigger": d.cast.trigger,
		"cooldown": cooldown, "children": graph.children, "choice":graph.choice, "bounds": cost, "style": d.style, "art": d.drawings,
		"outline_changes":_outline_changes(d.bodies,masks) if masks.size()>1 else [],
		"atlas_bytes": bytes, "id": identity, "mechanics": mechanics, "draw_key":draw_key, "topology": C.fingerprint(topology),
		"upgrades": upgrades.duplicate(true), "copy_id": copied, "copy_aim": copy_aim}
	result.spell = Compiled.new(C.freeze(record))
	return result
