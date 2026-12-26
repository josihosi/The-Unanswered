extends RefCounted
## Run-local authority. An editor, a model or a preview cannot install a cast.
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")

var equipped: Compiler.Compiled
var design := {} # Compact typed choices only. No conversation or tool transcript.
var history := {}
var last_wave := {}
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
	design = {}
	history = {}
	last_wave = {}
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
	if not open or settled or report.get("id") != spell.data.mechanics: return {}
	if report.get("samples",0)!=12 or not Evidence.payoff(report): return {}
	if not _respects_exclusions(spell,report): return {}
	if spell.data.copy_id != "" and spell.data.copy_id != history.get("id",""): return {}
	var key := C.fingerprint([_stamp(), spell.data.id, spell.data.bounds, edit, report])
	var receipt := {"id": key, "edit": edit, "spell": spell, "stamp": _stamp(),
		"quote": spell.data.bounds, "report": report.duplicate(true)}
	if _offers.size() >= 4: _offers.erase(_offers.keys()[0])
	_offers[key] = C.freeze(receipt)
	return _offers[key]

static func _respects_exclusions(spell: Compiler.Compiled, report: Dictionary) -> bool:
	if not report.has("excluded"): return true
	return Evidence.difference(spell.data.effective,{"avoid":report.excluded}).conflicts.is_empty()

func bind(id: String, edit: int, replace: bool) -> bool:
	if not open or settled or not _offers.has(id) or (equipped != null and not replace): return false
	var offer: Dictionary = _offers[id]
	if offer.stamp != _stamp() or offer.edit != edit: return false
	var check := Compiler.compile(offer.spell.data.source, true, history)
	if not check.has("spell") or check.spell.data.id != offer.spell.data.id or check.bounds != offer.quote: return false
	if not _respects_exclusions(check.spell,offer.report): return false
	copy_source = history if check.spell.data.copy_id != "" else {}
	design = {}
	equipped = check.spell
	revision += 1
	return keep()

func keep() -> bool:
	if not open or settled: return false
	settled = true
	_offers.clear()
	return true

const Draft := preload("res://scripts/spells/UpgradeDraft.gd")

func upgrade_context() -> Dictionary:
	if not open or not settled or chosen != "": return {}
	return {"stamp":_stamp(),"seed_value":run_seed,"visit":visit,"spell":equipped,
		"prior":copy_source,"upgrades":upgrades.duplicate(true)}

func accept_choices(result: Dictionary) -> bool:
	if not open or not settled or chosen!="" or not choices.is_empty() or result.get("stamp",[])!=_stamp(): return false
	if result.get("choices",[]).size()!=3: return false
	var seen := {}
	for card in result.choices:
		if not card is Dictionary or card.get("stamp")!=_stamp() or not card.has("change"): return false
		if card.id!=C.fingerprint([_stamp(),card.change,card.get("next","")]) or seen.has(card.id): return false
		seen[card.id] = true
	choices = C.freeze(result.choices.duplicate(true))
	return true

func choose(id: String, stats: Dictionary) -> bool:
	if not open or not settled or chosen!="" or choices.size()!=3: return false
	for card in choices:
		if id != card.id or card.stamp != _stamp(): continue
		var change: Dictionary = card.change
		if change.id < 0:
			match change.field:
				"max_hp":
					stats.max_hp += 2
					stats.hp = minf(stats.max_hp,stats.hp+2)
				"speed": stats.speed += 2.0
				"attack_speed_pct": stats.attack_speed_pct += 0.02
				_: return false
		else:
			if equipped==null: return false
			var check := Compiler.compile(equipped.data.source,true,copy_source,equipped.data.upgrades+[change])
			if not check.has("spell") or check.spell.data.id != card.next or check.spell.data.mechanics != card.mechanics:
				return false
			equipped = check.spell
			revision += 1
		upgrades.append(change.duplicate())
		chosen = id
		return true
	return false

func skip() -> bool:
	if not open or not settled or chosen!="": return false
	chosen = "skip"
	return true
