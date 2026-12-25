extends RefCounted
## Narrow edits are applied to a private copy of the compact design. The whole
## composition is rechecked by the same compiler and trials before publication.
const C := preload("res://scripts/spells/SpellContract.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")
const DIRECT := ["aim","copies","size","duration"]
const MOTION := ["speed","path"]
const CONTACT := ["effects","hits","element"]
const OPTIONAL := ["guidance","delay","cue"]
const VISUAL := ["palette","figure","cue"]
const SIGNAL := ["pulse_start","pulse_speed","pulse_after"]

static func schema(handle: int, composition: Dictionary, motif: Dictionary, count: int, wire: bool) -> Dictionary:
	var fields: Dictionary = composition.properties
	var part: Dictionary = fields.main.properties
	var variants := {}
	for key in DIRECT: variants[key] = {"value":part[key]}
	for key in MOTION: variants[key] = {"value":part.form.anyOf[0].properties[key]}
	for key in CONTACT: variants[key] = {"value":part.contact.anyOf[0].properties[key]}
	var options := {"guidance":Options.guidance(),"delay":{"ticks":C._enum(Options.AGES)},"cue":Options.cue()}
	for key in options: variants[key] = {"value":C._object(options[key])}
	for key in SIGNAL: variants[key] = {"value":fields.connections.items.properties.pulse.items.properties[key.trim_prefix("pulse_")]}
	variants.when = {"value":fields.reactions.items.properties.when}
	variants.palette = {"value":motif.properties.palette}
	variants.figure = {"value":motif}
	variants.undo = {"field":C._enum(variants.keys())}
	var item := C._object({"part":C._enum(range(1,clampi(count,1,4)+1)),"change":C._kind(variants)})
	var result := C._object({"proposal":C._enum([handle]),"changes":C._list(item,4)})
	if not wire: return result
	var defs := {}
	var compact := C._compact(result,defs)
	compact["$defs"] = defs
	return compact

static func _option(part: Dictionary, key: String) -> Variant:
	for option in part.options:
		if option.kind==key:
			var fields: Dictionary = option.duplicate(true)
			fields.erase("kind")
			return fields
	return null

static func _set_option(part: Dictionary, key: String, value: Variant) -> void:
	var old: int = part.options.find_custom(func(item):return item.kind==key)
	if value==null:
		if old!=-1: part.options.remove_at(old)
	else:
		var row := {"kind":key}.merged(value.duplicate(true))
		if old==-1: part.options.append(row)
		else: part.options[old] = row

static func _visual(state: Dictionary, react: Dictionary, part: Dictionary, key: String, value: Variant, undo: bool) -> Dictionary:
	if react.is_empty():
		if key=="palette":
			var old: String = state.figure.palette
			state.figure.palette = value
			return {"old":old}
		var old: Dictionary = state.figure
		state.figure = value.duplicate(true)
		return {"old":old}
	# Restoring a tint can mean going back to inherited ink. Preserve that
	# distinction without having to send another full drawing.
	var figure = _option(part,"figure")
	var tint = _option(part,"tint")
	if key=="palette":
		if figure!=null:
			var old: String = figure.palette
			figure.palette = value
			_set_option(part,"figure",figure)
			return {"old":old}
		_set_option(part,"tint",null if value==null else {"palette":value})
		return {"old":null if tint==null else tint.palette}
	var previous := {"appearance":react.appearance,"figure":figure,"tint":tint}
	react.appearance = value.appearance if undo else "reuse"
	_set_option(part,"tint",value.tint if undo else null)
	_set_option(part,"figure",value.figure if undo else value)
	return {"old":previous}

static func _apply(state: Dictionary, id: int, key: String, value: Variant, undo: bool) -> Dictionary:
	var graph: Dictionary = state.behavior
	if id<1 or id>graph.reactions.size()+1:
		return {"code":"PART","hint":"Use 1 for main, then 2 through the last reaction."}
	var react: Dictionary = {} if id==1 else graph.reactions[id-2]
	var part: Dictionary = graph.main if id==1 else react.part
	if key in OPTIONAL:
		var old = _option(part,key)
		_set_option(part,key,value)
		return {"old":old}
	if key in ["palette","figure"]: return _visual(state,react,part,key,value,undo)
	var record: Dictionary = part
	if key in MOTION: record = part.form
	if key in CONTACT: record = part.contact
	if key=="when": record = react
	if key in SIGNAL:
		if graph.connections.is_empty() or graph.connections[0].pulse.is_empty() or \
				id!=(1 if graph.connections[0].among=="main" else graph.reactions.size()+1):
			return {"code":"PULSE_PART","hint":"Choose the connected part with a pulse. Use compose to add a new pulse."}
		record = graph.connections[0].pulse[0]
		key = key.trim_prefix("pulse_")
	if not record.has(key):
		return {"code":"PART_FIELD","hint":"Part %d has no %s. Use compose for a change of form or contact type."%[id,key]}
	var old = record[key]
	record[key] = value.duplicate(true) if value is Array else value
	return {"old":old}

static func edit(state: Dictionary, changes: Array) -> Dictionary:
	var next := []
	var fields := {}
	var art_only := true
	for request in changes:
		var id: int = request.part
		var op: Dictionary = request.change
		var undo: bool = op.kind=="undo"
		var key: String = op.field if undo else op.kind
		var value = op.get("value")
		if undo:
			var history: Array = state.get("previous",[])
			var index := history.find_custom(func(item):return item.part==id and item.field==key)
			if index<0: return {"code":"NO_PRIOR_VALUE","hint":"Undo only a field listed in previous. Otherwise specify the desired value."}
			value = history[index].old
		var path := str(id)+"."+key
		var group := str(id)+".art" if key in ["palette","figure"] else path
		if fields.has(group): return {"code":"DUPLICATE_CHANGE","hint":"Change each field once. A new figure already includes its palette."}
		fields[group] = path
		var result := _apply(state,id,key,value,undo)
		if result.has("code"): return result
		art_only = art_only and key in VISUAL
		next.append({"part":id,"field":key,"old":result.old})
	state.previous = next
	return {"changed":fields.values(),"art_only":art_only}
