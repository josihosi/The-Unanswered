extends RefCounted
## Run-local authority. An editor, a model or a preview cannot install a cast.
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")

var equipped: Compiler.Compiled
var history := {}
var copy_source := {}
var choices := []
var upgrades := []
var run := -1
var visit := -1
var run_seed := 0
var revision := 0
var open := false
var settled := false
var chosen := ""
var _offers := {}

func reset(id: int, seed_value: int) -> void:
	close()
	run = id
	run_seed = seed_value
	visit = 0
	equipped = null
	history = {}
	copy_source = {}
	upgrades = []
	revision = 0

func enter(id: int) -> void:
	if id <= visit: return
	close()
	visit = id
	settled = false
	open = true
	chosen = ""

func close() -> void:
	open = false
	_offers.clear()
	choices = []

func identity() -> String:
	return "" if equipped == null else equipped.data.id

func witness(launch: Dictionary, compiled: Compiler.Compiled) -> void:
	if launch.is_empty() or equipped == null or open or compiled != equipped: return
	var id := C.fingerprint([run, visit, revision, launch.cast, launch.tick, launch.aim, equipped.data.id])
	history = C.freeze({"id": id, "aim": launch.aim, "spell": equipped})

func _stamp() -> Array:
	return [run, visit, revision, identity(), history.get("id", ""), C.VERSION, C.RULES]

func issue(spell: Compiler.Compiled, edit: int, report: Dictionary) -> Dictionary:
	if not open or settled or not report.get("ok", false) or report.get("id") != spell.data.mechanics: return {}
	if spell.data.copy_id != "" and spell.data.copy_id != history.get("id",""): return {}
	var key := C.fingerprint([_stamp(), spell.data.id, spell.data.bounds, edit, report])
	var receipt := {"id": key, "edit": edit, "spell": spell, "stamp": _stamp(),
		"quote": spell.data.bounds, "report": report.duplicate(true)}
	if _offers.size() >= 4: _offers.erase(_offers.keys()[0])
	_offers[key] = C.freeze(receipt)
	return _offers[key]

func bind(id: String, edit: int, replace: bool) -> bool:
	if not open or settled or not _offers.has(id) or (equipped != null and not replace): return false
	var offer: Dictionary = _offers[id]
	if offer.stamp != _stamp() or offer.edit != edit: return false
	var check := Compiler.compile(offer.spell.data.source, true, history)
	if not check.has("spell") or check.spell.data.id != offer.spell.data.id or check.bounds != offer.quote: return false
	copy_source = history if check.spell.data.copy_id != "" else {}
	equipped = check.spell
	revision += 1
	return keep()

func keep() -> bool:
	if not open or settled: return false
	settled = true
	_offers.clear()
	return true
