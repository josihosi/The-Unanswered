extends RefCounted
## Run-local authority. An editor, a model or a preview cannot install a cast.
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Automatic := preload("res://scripts/prayer/CampaignAutomatic.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")

const SLOT_LIMIT := 6
var loadout_mode := false
var authored_enabled := false
var selected_slot := 0
var _slots := []
var _generated := 0
var _selected_attack_proven:=false
var _authored_claimed: Array[String] = []
var _companion_claimed: String = ""
const COMPANION_PRICE:=24
var _solo_cache := {}

func enable_loadout(allow_authored:=false) -> void:
	# Captured once, with the run's initial mode. A later UI toggle cannot
	# convert a connected campaign into an authored practice run.
	if loadout_mode:return
	loadout_mode = true
	authored_enabled=allow_authored

func _save_slot() -> void:
	if not loadout_mode or equipped==null or selected_slot>=_slots.size(): return
	_slots[selected_slot] = {"spell":equipped,"design":design,"copy":copy_source,"excluded":exclusions,"recent":_recent,"favorite":_favorite,"last":last_pick,"attack_proven":_selected_attack_proven}

func all_spells() -> Array:
	if not loadout_mode: return [] if equipped==null else [equipped]
	_save_slot()
	return _slots.map(func(slot): return slot.spell)

func select_slot(index: int) -> bool:
	if not loadout_mode or not open or index<0 or index>=_slots.size(): return false
	# A settled binding may still retarget its *unspent* level reward.
	# Invalidate the old hand, not the credit, and keep the visit settled.
	if settled and (pending()<=0 or chosen!="" or index==selected_slot): return false
	_save_slot()
	selected_slot=index
	var slot: Dictionary=_slots[index]
	equipped=slot.spell
	design=slot.design
	copy_source=slot.copy
	exclusions=slot.excluded
	_recent=slot.recent
	_favorite=slot.favorite
	last_pick=slot.last
	_selected_attack_proven=slot.get("attack_proven",false)
	revision+=1
	_offers.clear()
	if settled: choices=[]
	return true

func binding_price() -> int:
	return 0 if _generated==0 else 24+18*(_generated-1)

func needs_replacement() -> bool:
	return loadout_mode and _slots.size()>=SLOT_LIMIT

static func attacking(spell) -> bool:
	return spell!=null and spell.data.bounds.damage>0 and spell.data.trigger!="weapon_hit"

func _proved_other_attack(exclude:=-1)->bool:
	_save_slot()
	for i in _slots.size():
		if i!=exclude and bool(_slots[i].get("attack_proven",false)) and attacking(_slots[i].spell):return true
	return false

func has_attack() -> bool:
	if not loadout_mode or authored_enabled:return all_spells().any(attacking)
	return _proved_other_attack()

func can_bind_attack(id:String,replacing:bool)->bool:
	if not _offers.has(id):return false
	var offer:Dictionary=_offers[id]
	if authored_enabled:
		var others:=all_spells()
		if replacing:others.remove_at(selected_slot)
		return not (replacing or others.size()>=SLOT_LIMIT-1) or attacking(offer.spell) or others.any(attacking)
	# A theoretical damage bound does not establish that a harmful event
	# actually happened. Other proven utility may be bound only alongside
	# at least one independently damaging, witnessed prayer.
	return (attacking(offer.spell) and float(offer.report.get("damage",0))>0.0) or _proved_other_attack(selected_slot if replacing else -1)

func bind_slot(id:String, edit:int, confirmed:bool, stats:Dictionary, reshape:=false) -> bool:
	if not loadout_mode or not _offers.has(id): return false
	var price:=binding_price()
	if stats.materials<price: return false
	var replace:=reshape and equipped!=null or needs_replacement()
	if replace and not confirmed: return false
	if not can_bind_attack(id,replace):return false
	if not bind(id,edit,true): return false
	if not replace:
		selected_slot=_slots.size()
		_slots.append({})
	_save_slot()
	stats.materials-=price
	_generated+=1
	return true

func restart_visit() -> bool:
	if combat_blessing or not loadout_mode or not open or not settled or pending()>0: return false
	settled=false
	chosen=""
	revision+=1
	_offers.clear()
	return true

const Starters:=preload("res://scripts/spells/StarterPrayer.gd")

func authored_remaining() -> Array:
	if not loadout_mode or not authored_enabled or (_authored_claimed.is_empty() and has_attack()): return []
	return Starters.IDS.filter(func(id):return id not in _authored_claimed)

func authored_price() -> int:
	return [0,24,42][mini(_authored_claimed.size(),2)]

func authored_quote(id:String) -> Dictionary:
	if not loadout_mode or not open or settled or needs_replacement() or id not in authored_remaining(): return {}
	return C.freeze({"id":id,"price":authored_price(),"stamp":_stamp()})

func companion_remaining() -> Array:
	if not loadout_mode or not authored_enabled or not _companion_claimed.is_empty() or not has_attack(): return []
	return Starters.COMPANIONS.duplicate()

func companion_quote(id:String) -> Dictionary:
	if not loadout_mode or not open or settled or needs_replacement() or id not in companion_remaining(): return {}
	return C.freeze({"id":id,"price":COMPANION_PRICE,"stamp":_stamp(),"companion":true})

func take_companion(id:String,stats:Dictionary,quoted:Dictionary) -> bool:
	var quote:=companion_quote(id)
	if quote.is_empty() or quote!=quoted or not stats.has("materials") or stats.materials<COMPANION_PRICE: return false
	var result:=Starters.admitted(id)
	if not result.has("spell"): return false
	var proof:Dictionary=result.get("report",{})
	var feature:="slow" if id=="rain_bead" else "displacement"
	if proof.get("samples",0)!=12 or not Evidence.payoff(proof) or proof.get("damage",0)!=0 or result.spell.data.bounds.damage!=0 or proof.get(feature,0)<=0: return false
	# Same proof-backed append authority as the authored attacks, but no
	# generated or authored attack counter changes and no replacement.
	var receipt:=issue(result.spell,-2,proof)
	if receipt.is_empty(): return false
	_save_slot()
	if not bind(receipt.id,-2,true): return false
	selected_slot=_slots.size()
	_slots.append({})
	_save_slot()
	_companion_claimed=id
	stats.materials-=COMPANION_PRICE
	return true

func take_starter(id:="sunshard",stats:Dictionary={},quoted:Dictionary={}) -> bool:
	var quote:=authored_quote(id)
	if quote.is_empty(): return false
	var price:int=quote.price
	# Free direct fixture callers are backwards-compatible; paid bindings
	# need the actual displayed, stamped quote and current run wallet.
	if (price>0 or not quoted.is_empty()) and quote!=quoted: return false
	if price>0 and (not stats.has("materials") or stats.materials<price): return false
	var result:=Starters.admitted(id)
	if not result.has("spell"): return false
	var proof:Dictionary=result.get("report",{})
	if proof.is_empty(): proof=preload("res://scripts/spells/SpellBalancer.gd").new().evaluate(result.spell)
	if proof.get("samples",0)!=12 or not Evidence.payoff(proof) or proof.get("damage",0)<=0: return false
	# Reuse ordinary native offer and recompile authority, but charge the
	# disclosed authored price and append only. The generated count is
	# deliberately independent; full slots never silently replace a prayer.
	var receipt:=issue(result.spell,-1,proof)
	if receipt.is_empty(): return false
	_save_slot()
	if not bind(receipt.id,-1,true): return false
	selected_slot=_slots.size()
	_slots.append({})
	_save_slot()
	_authored_claimed.append(id)
	if price>0: stats.materials-=price
	return true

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
var combat_blessing := false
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
	loadout_mode=false
	authored_enabled=false
	_slots.clear()
	selected_slot=0
	_generated=0
	_selected_attack_proven=false
	_authored_claimed.clear()
	_companion_claimed=""
	_solo_cache.clear()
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

# Separate free combat reward: never increments the market visit, issues a
# provider offer, accepts a purchase, or changes the live arena generation.
func begin_combat_blessing() -> bool:
	if not loadout_mode or open or pending()<=0 or equipped==null: return false
	combat_blessing=true
	open=true
	settled=true
	chosen=""
	revision+=1
	_offers.clear()
	choices=[]
	return true

func finish_combat_blessing() -> bool:
	if not combat_blessing or not open or pending()!=0: return false
	close()
	return true

func close() -> void:
	combat_blessing=false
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
	if launch.is_empty() or compiled == null or open or (not loadout_mode and compiled != equipped): return
	var id := C.fingerprint([run, visit, revision, launch.cast, launch.tick, launch.aim, compiled.data.id])
	history = C.freeze({"id": id, "aim": launch.aim, "spell": compiled})

func _stamp() -> Array:
	return [run, visit, revision, identity(), history.get("id", ""), C.VERSION, C.RULES, next_level()]

func issue(spell: Compiler.Compiled, edit: int, report: Dictionary) -> Dictionary:
	if loadout_mode and not authored_enabled and not Automatic.allowed_spell(spell): return {}
	if combat_blessing or not open or settled or report.get("id") != spell.data.mechanics: return {}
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
	if loadout_mode and not authored_enabled and not Automatic.allowed_spell(offer.spell): return false
	if offer.stamp != _stamp() or offer.edit != edit: return false
	var check := Compiler.compile(offer.spell.data.source, true, history)
	if not check.has("spell") or check.spell.data.id != offer.spell.data.id or check.bounds != offer.quote: return false
	if not _respects_exclusions(check.spell,offer.report): return false
	_clear_binding()
	exclusions = C.freeze(offer.report.get("excluded",[]).duplicate(true))
	copy_source = history if check.spell.data.copy_id != "" else {}
	design = {}
	equipped = check.spell
	_selected_attack_proven=attacking(equipped) and float(offer.report.get("damage",0))>0.0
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
func prepare_combat_context()->Dictionary:
	# Predict the very next earned level only; no receipt or credit exists
	# yet. The same worker caches proofs, and issue still stamps/validates
	# the actual level and exact binding after an earned XP signal.
	if not loadout_mode or open or equipped==null or pending()!=0:return {}
	var context:=_context(visit,[])
	context.level=earned+2
	context.binding=[run,revision+1]
	return context

func prepare_context() -> Dictionary:
	if open or equipped==null or pending()<=0: return {}
	return _context(visit+1,[])

func _context(at_visit: int, stamp: Array) -> Dictionary:
	var context:={"stamp":stamp,"binding":[run,revision],"level":next_level(),"seed_value":run_seed,"visit":at_visit,"spell":equipped,
		"prior":copy_source,"upgrades":upgrades.duplicate(true),"excluded":exclusions,
		"recent":_recent.duplicate(true),"favorite":_favorite.duplicate(),"loadout":loadout_mode}
	if loadout_mode and not authored_enabled:
		context.campaign_witness=true
		context.campaign_attack_required=not _proved_other_attack(selected_slot)
	return context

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
				"armor": stats.armor += 2
				_: return false
		else:
			if equipped==null: return false
			var check := Compiler.compile(equipped.data.source,true,copy_source,equipped.data.upgrades+[change])
			if not check.has("spell") or check.spell.data.id != card.next or check.spell.data.mechanics != card.mechanics:
				return false
			if check.bounds.power!=card.get("cost") or check.bounds.budget!=card.get("budget"): return false
			if Draft.value(equipped.data,change)!=card.get("before") or Draft.value(check.spell.data,change)!=card.get("after"): return false
			if not _respects_exclusions(check.spell,{"excluded":exclusions}):return false
			if loadout_mode and not authored_enabled:
				if not card.has("attack_proven"):return false
				if not bool(card.attack_proven) and not _proved_other_attack(selected_slot):return false
				_selected_attack_proven=bool(card.attack_proven) and attacking(check.spell)
			_favorite = change.duplicate()
			equipped = check.spell
			revision += 1
		last_pick = card
		_save_slot()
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
	if combat_blessing or not open or not settled or chosen!="" or level<=0 or level!=next_level(): return false
	skipped += 1
	_finish_pick("skip")
	return true
