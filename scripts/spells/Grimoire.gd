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
# These belong to the current binding. Earned and spent credits are
# run-wide, so replacing a spell cannot refund earlier choices.
var exclusions := []
var last_pick := {}
var _recent := []
var _favorite := {}
var run := -1
var visit := -1
var run_seed := 0
var revision := 0
var open := false
var settled := false
var chosen := ""
# One run-owned credit per XP threshold. The player settles the binding
# first, then spends the queue on that binding or on their run stats.
# The next level number is a nonce even when two skips leave no history.
var earned := 0
var skipped := 0
var expired := 0
var _offers := {}
var _solo_id := ""
var _solo_hit := false

func reset(id: int, seed_value: int) -> void:
	close()
	_solo_id = ""
	_solo_hit = false
	run = id
	run_seed = seed_value
	visit = 0
	equipped = null
	design = {}
	history = {}
	last_wave = {}
	copy_source = {}
	upgrades = []
	_clear_binding()
	earned = 0
	skipped = 0
	expired = 0
	settled = false
	chosen = ""
	revision = 0

func _clear_binding() -> void:
	exclusions = []
	_recent = []
	_favorite = {}
	last_pick = {}

func earn_level(level: int) -> bool:
	if run<0 or open or level!=earned+2: return false
	earned += 1
	return true

func pending() -> int:
	return earned-upgrades.size()-skipped-expired

func next_level() -> int:
	return earned-pending()+2 if pending()>0 else 0

func enter(id: int) -> void:
	if id <= visit: return
	close()
	visit = id
	settled = false
	open = true
	last_pick = {}
	chosen = ""

func close() -> void:
	# Continue forfeits only this visit's outstanding picks. Opening the
	# shop after combat also calls close(), before the visit is open.
	if open: expired += pending()
	open = false
	_offers.clear()
	choices = []

func identity() -> String:
	return "" if equipped == null else equipped.data.id

# The ordinary twelve trials include artificial gunfire and lesser foes.
# They cannot certify a gunless boss fight. This cached check only chooses
# the initial state of a reversible loan. It never approves or rejects a spell.
func can_hurt_boss_alone() -> bool:
	if equipped==null or equipped.data.trigger=="weapon_hit" or equipped.data.bounds.damage<=0: return false
	if _solo_id!=identity():
		_solo_id = identity()
		_solo_hit = _test_boss_hit()
	return _solo_hit

func _test_boss_hit() -> bool:
	var world := preload("res://scripts/spells/Battlefield.gd").new()
	world.run_seed = run_seed
	world.focus = world.caster+Vector2(84,0)
	world.add(1,world.focus,1200.0,true)
	var runtime := preload("res://scripts/spells/SpellRuntime.gd").new(equipped,world)
	# Give both manual and sequential modes an opportunity. No simulated
	# shots, kills, pickups or ordinary enemies to supply a missing trigger.
	var proven := false
	for tick in equipped.data.cooldown+equipped.data.bounds.last+2:
		world.before = world.caster
		if tick%60<30: world.caster.y += 1 if tick%120<60 else -1
		world.aim = world.caster.direction_to(world.focus)
		if runtime.stats.casts==1 and runtime.manual==1: runtime.switch_mode()
		runtime.step(true)
		if runtime.stopped: break
		if not world.foes.has(1) or world.foes[1].hp<1200:
			proven = true
			break
	runtime.stop()
	return proven

func witness(launch: Dictionary, compiled: Compiler.Compiled) -> void:
	if launch.is_empty() or equipped == null or open or compiled != equipped: return
	var id := C.fingerprint([run, visit, revision, launch.cast, launch.tick, launch.aim, equipped.data.id])
	history = C.freeze({"id": id, "aim": launch.aim, "spell": equipped})

func _stamp() -> Array:
	return [run, visit, revision, identity(), history.get("id", ""), C.VERSION, C.RULES, next_level()]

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
	_clear_binding()
	exclusions = C.freeze(offer.report.get("excluded",[]).duplicate(true))
	copy_source = history if check.spell.data.copy_id != "" else {}
	design = {}
	equipped = check.spell
	revision += 1
	return keep()

func keep() -> bool:
	if not open or settled: return false
	settled = true
	if not pending(): chosen = "none"
	_offers.clear()
	return true

const Draft := preload("res://scripts/spells/UpgradeDraft.gd")

func upgrade_context() -> Dictionary:
	if not open or not settled or chosen != "" or pending()<=0: return {}
	return _context(visit,_stamp())

# One earned credit has a known ordinal even if the player gains
# another level before the wave ends. The visit, launch history and
# final binding are not authority yet. An empty stamp cannot be spent.
func prepare_context() -> Dictionary:
	if open or equipped==null or pending()<=0: return {}
	return _context(visit+1,[])

func _context(at_visit: int, stamp: Array) -> Dictionary:
	return {"stamp":stamp,"binding":[run,revision],"level":next_level(),"seed_value":run_seed,"visit":at_visit,"spell":equipped,
		"prior":copy_source,"upgrades":upgrades.duplicate(true),"excluded":exclusions,
		"recent":_recent.duplicate(true),"favorite":_favorite.duplicate()}

func accept_choices(result: Dictionary) -> bool:
	if not open or not settled or chosen!="" or pending()<=0 or not choices.is_empty() or result.get("stamp",[])!=_stamp(): return false
	if result.get("choices",[]).size()!=3: return false
	var seen := {}
	for card in result.choices:
		if not card is Dictionary or card.get("stamp")!=_stamp() or not card.has("change"): return false
		if card.id!=C.fingerprint([_stamp(),card.change,card.get("next","")]) or seen.has(card.id): return false
		seen[card.id] = true
	choices = C.freeze(result.choices.duplicate(true))
	return true

func choose(id: String, stats: Dictionary) -> bool:
	if not open or not settled or chosen!="" or pending()<=0 or choices.size()!=3: return false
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
			if check.bounds.power!=card.get("cost") or check.bounds.budget!=card.get("budget"): return false
			if Draft.value(equipped.data,change)!=card.get("before") or Draft.value(check.spell.data,change)!=card.get("after"): return false
			if not _respects_exclusions(check.spell,{"excluded":exclusions}): return false
			_favorite = change.duplicate()
			equipped = check.spell
			revision += 1
		last_pick = card
		upgrades.append(change.duplicate())
		_finish_pick(id)
		return true
	return false

func _finish_pick(id: String) -> void:
	if not choices.is_empty():
		var hand := []
		for card in choices:
			if card.change.id>=0: hand.append(card.change)
		_recent.push_front(hand)
		if _recent.size()>2: _recent.pop_back()
	choices = []
	chosen = id if pending()==0 else ""

func skip(level: int) -> bool:
	if not open or not settled or chosen!="" or level<=0 or level!=next_level(): return false
	skipped += 1
	_finish_pick("skip")
	return true
