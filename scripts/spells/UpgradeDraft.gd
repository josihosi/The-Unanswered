extends RefCounted
## Deterministic sampling for one earned level. A different palette, timing of the network
## exchange, or purchase in the store must never change this shuffle.
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Edits := preload("res://scripts/spells/UpgradeEdits.gd")
const Proof := preload("res://scripts/spells/UpgradeProof.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Trace := preload("res://scripts/spells/UpgradeTrace.gd")
const GENERAL := ["attack_speed_pct","speed","max_hp"]
const CLOCK := {"id":0,"field":"cadence"}
# Existing funded structural edits only. Each is still compiled, matched
# against its old spell, independently proven, and revalidated on choice.
const CAMPAIGN_TRANSFORMS:=["outer","sweep","legs","targets","pulse","contacts","relay","trips","burn_ticks","intercept","wall_legs","burst","acquire"]
static func campaign_milestone(context:Dictionary)->bool:
	var level:int=context.get("level",0)
	return context.get("campaign_witness",false) and (level==2 or level>=4 and (level-4)%3==0)

static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var item = items[i]
		items[i] = items[j]
		items[j] = item

static func _options(s: Dictionary, rng: RandomNumberGenerator) -> Array:
	var lanes := [[CLOCK],[],[],[]]
	for change in Edits.catalog(s):
		var at: int = {"payloads":1,"bodies":2,"rules":3}[Edits.part(change.field)]
		lanes[at].append(change)
	for lane in lanes: _shuffle(lane,rng)
	return lanes

static func value(s: Dictionary, change: Dictionary) -> int:
	return Compiler.Edits.value(s,change)

static func _useful(change: Dictionary, base: Dictionary, result: Dictionary) -> bool:
	if not result.ok or result.casts==0: return false
	if base.horizon!=result.horizon or base.rolls!=result.rolls: return false
	match change.field:
		"cadence":
			if result.casts<=1: return false
			if base.has("sustained"):
				# A quicker cast must never leave the injured hero behind on
				# paid HP. Also retain total and time-weighted recovery in the
				# ordinary encounters, where injury can be intermittent.
				if not result.has("cadence_check") or result.cadence_check.first_deficit>=0: return false
				if result.healing<base.healing or result.recovery_time<base.recovery_time: return false
				return result.cadence_check.first_advance>=0 or result.healing>base.healing or \
					result.recovery_time>base.recovery_time
			return result.get("useful",0)+result.slow+result.control+result.displacement+ \
				result.get("travel",0)+result.get("swaps",0)+result.get("retrieved",0)+result.get("blocked",0)>0
		"damage","burn":
			var key := "periodic" if change.field=="burn" else "direct"
			var prior := 0.0
			var paid := 0.0
			for id in base.get("counterparts",{}).get(change.id,[change.id]):
				prior += base[key].get(id,0.0)
				paid += result[key].get(id,0.0)
			return paid>prior and result.damage>=base.damage
		"slow": return result.slow > base.slow
		"pull","push": return result.displacement > base.displacement
		"hop": return Trace.preserved(base.paid,result.paid) and Trace.faster(base.paid,result.paid,change.id)
		"life","reach","radius":
			if change.field=="life" and not Trace.preserved(base.paid,result.paid): return false
			return result.seen.has(change.id) and (result.useful>base.useful or result.control>base.control \
				or result.slow>base.slow or result.displacement>base.displacement or result.damage>base.damage \
				or result.get("retrieved",0)>base.get("retrieved",0) or result.get("blocked",0)>base.get("blocked",0))
	return false

# Pre-filter structural timing losses. "before" is strict and reads
# the age of the event even for an action that is delivered later.
static func _blocked_clock(s: Dictionary, change: Dictionary) -> bool:
	var d: Dictionary = s.effective
	if change.field=="hop":
		var route: Dictionary = d.rules[change.id-1]
		var arc := Graph.named(route.actions,"travel")
		if arc.is_empty() or arc.visits<2 or arc.delay<=6: return true
		var types := Graph.arrival_types(d,route,arc)
		var possible := false
		for listener in d.rules:
			if listener.event!="arrival" or listener.source not in types: continue
			if listener.get("branch")!=route.get("branch"): continue
			possible = true
			# Even the deepest admissible delivery must not precede
			# every possible arming tick. Later paths, overlapping gates
			# and actions on another object are resolved by simulation.
			var phase := Graph.named(listener.tests,"phase")
			if not phase.get("value",0) or route.source!=0 or route.event not in ["cast","timer"]: continue
			var depth := mini(arc.hops,arc.visits-1)
			var sent: int = route.at+route.delay+(route.repeat-1)*route.gap
			var age: int = sent+depth*arc.delay+listener.delay+(listener.repeat-1)*listener.gap
			var first := 1000000
			for r in d.rules:
				for a in r.actions:
					if a.kind!="phase" or a.value!=phase.value: continue
					if a.ref!="source" or r.event!="timer": first = 0
					elif r.source==listener.source: first = mini(first,r.at+r.delay)
			if age>=first and age-depth<first: return true
		return not possible
	if change.field!="life": return false
	var life: int = d.bodies[change.id-1].life
	for r in d.rules:
		if r.source!=change.id or r.event not in ["expire","miss"]: continue
		for gate in r.tests:
			if gate.kind=="before" and life<gate.age and gate.age<=life+6: return true
	return false

static func _unused_radius(s: Dictionary, change: Dictionary) -> bool:
	# A passive emitter can drop a large field but have no collision of
	# its own. Its orbit, timer and emission offset use separate values.
	# Keep the shuffled order and prove all potentially useful cards.
	if change.field!="radius": return false
	var body: Dictionary = s.effective.bodies[change.id-1]
	if body.kind not in ["actor","zone"] or body.shape.kind!="disk": return false
	if body.has("walls") or body.has("vitality") or body.has("ramp"): return false
	for event in s.children.get(change.id,{}):
		if event not in ["spawn","timer","expire","distance","phase"]: return false
	# A zone uses its shape for occupancy, an actor uses a fixed halo.
	if body.kind=="zone" and body.get("utility",{}).get("kind") in ["sanctuary","mend"]: return false
	# A paired gate reads the radius of its endpoints.
	for b in s.effective.bodies:
		if b.get("relation")=="pair": return false
	return true

# A duration increase can buy a whole additional application. Prefer it
# over the same stat on an idle carrier. Real payment is still required.
static func _opens_interval(s: Dictionary,id: int) -> bool:
	var lifetime: int = s.effective.bodies[id-1].life
	for rule in s.effective.rules:
		if rule.source!=id or rule.policy!="interval" or rule.each<=1 or rule.rehit<1: continue
		var next: int = 1+rule.delay+rule.rehit*maxi(1,C.ceil_div(lifetime-rule.delay,rule.rehit))
		if next<=lifetime+6 and next<=1+rule.delay+rule.rehit*(mini(rule.each,rule.quota)-1): return true
	return false

# A fresh role outranks an unchanged previous hand. Keep a proven
# favorite affordable to repeat while rotating the remaining openings.
# Rank without running combat. Evaluation stops after three valid cards.
static func _pool(context: Dictionary, rng: RandomNumberGenerator) -> Array:
	var s: Dictionary = context.spell.data
	if s.upgrades.size()>=19: return []
	var recent: Array = context.get("recent",[])
	var pool := []
	var relay := false
	var campaign:bool=context.get("campaign_witness",false)
	var milestone:=campaign_milestone(context)
	for lane in _options(s,rng):
		for c in lane:
			if _unused_radius(s,c) or _blocked_clock(s,c): continue
			if c.field=="cadence" and s.cooldown<=60: continue
			if c.field=="hop": relay = true
			var score := rng.randi_range(0,80)
			# Intentionally mix effects, physical changes and interactions.
			# Expensive low-signal geometric trials are less likely to
			# displace a new part, attack or target.
			match c.field:
				"pulse","targets","sweep","legs","contacts","burn_ticks","hop","intercept","recovery","ward","travel":
					score += 28
				"damage","burn","acquire","burst","stun","fear","wall_gain": score += 20
				"life": score += 100 if _opens_interval(s,c.id) else -20
				"speed_up","angular","wall_legs": score -= 20
				"cadence":
					if Balance._only_automatic_healing(s) or s.effective.bodies.all(
							func(b):return b.get("utility",{}).get("kind") in ["restore","sanctuary"]): score += 100
					elif s.cooldown<100: score -= 25
			if recent.size()>1 and c in recent[1]: score -= 120
			if recent.size()>0 and c in recent[0]: score -= 500
			if c==context.get("favorite",{}): score += 1200
			if campaign:
				# A repeated +1 tick improvement should not crowd out a
				# genuinely new funded delivery at a visible milestone.
				if c.field in CAMPAIGN_TRANSFORMS:
					score+=2400 if milestone else 90
					if milestone and c.field in ["outer","sweep","legs"]:score+=200
				elif c.field=="cadence" and not Balance._only_automatic_healing(s):score-=1800 if milestone else 140
			pool.append({"change":c,"role":Edits.binding(s,c),"score":score})
	# For an active signal network give its three independent clocks
	# (launch, propagation and payment) particular visibility early on.
	if relay:
		for item in pool:
			if item.change.field in ["hop","cadence","damage"]: item.score += 140
	return pool

static func _take(pool: Array, choices: Array) -> Dictionary:
	var best := -1
	var high := -10000
	for i in pool.size():
		var row: Dictionary = pool[i]
		var score: int = row.score
		for other in choices:
			if other.role.slot and other.role.slot==row.role.slot: score -= 120
			if other.change.field==row.change.field: score -= 26
			if other.role.body and other.role.body==row.role.body: score -= 20
			if other.role.part==row.role.part: score -= 14
		if score>high:
			high = score
			best = i
	return pool.pop_at(best)

static func _preview(context: Dictionary, balance: Balance, row: Dictionary) -> Dictionary:
	var spell: Compiler.Compiled = context.spell
	var change: Dictionary = row.change
	var upgraded := Compiler.evolve(spell,context.prior,change)
	if not upgraded.has("spell"): return {}
	var next: Compiler.Compiled = upgraded.spell
	var before := value(spell.data,change)
	var after := value(next.data,change)
	if before==after or next.data.topology!=spell.data.topology or next.data.copy_id!=spell.data.copy_id: return {}
	var locks: Array = context.get("excluded",[])
	if locks and not Evidence.difference(next.data.effective,{"avoid":locks}).conflicts.is_empty(): return {}
	var proof := balance.aligned(spell,next)
	if not proof.ok or not Proof.gain(spell,next,change,proof,balance): return {}
	# A matched trial can reject but cannot authorize the changed spell.
	if balance.token.requested():return {}
	var independent:=balance.evaluate(next)
	if not independent.ok:return {}
	var witnessed_attack:bool=next.data.bounds.damage>0 and next.data.trigger!="weapon_hit" and float(independent.get("damage",0))>0.0
	if context.get("campaign_attack_required",false) and not witnessed_attack:return {}
	var reduced: bool = change.field=="cadence" and proof.result.useful<proof.base.useful and not proof.base.has("sustained")
	var card:={"change":change,"before":before,"after":after,"role":row.role,
		"next":next.data.id,"cost":upgraded.bounds.power,"budget":upgraded.bounds.budget,
		"mechanics":next.data.mechanics,"weaker":reduced}
	if context.get("campaign_witness",false):card.attack_proven=witnessed_attack
	return card

static func _test(context: Dictionary, balance: Balance, row: Dictionary) -> Dictionary:
	var key_parts:=[C.DRAFT_DOMAIN,context.spell.data.id,context.spell.data.mechanics,
		context.get("excluded",[]),context.prior.get("id",""),row.change]
	if context.get("campaign_witness",false):key_parts.append(["campaign_witness",context.get("campaign_attack_required",false)])
	var key:=C.fingerprint(key_parts)
	if not balance.card_cache.has(key):
		var card := _preview(context,balance,row)
		if balance.token.requested(): return {}
		if balance.card_cache.size()>=128:
			balance.card_cache.erase(balance.card_cache.keys()[0])
		balance.card_cache[key] = C.freeze(card)
	# Only the proof is shared. Stamps are attached anew for this credit.
	return balance.card_cache[key].duplicate()

static func _order(card: Dictionary) -> int:
	return int({"cadence":0,"damage":1}.get(card.change.field,2))

static func generate(context: Dictionary, balance: Balance, issue := true) -> Dictionary:
	if context.is_empty(): return {}
	var spell: Compiler.Compiled = context.spell
	var rng := RandomNumberGenerator.new()
	var salt := C.fingerprint([context.seed_value,context.visit,context.get("level",0),context.upgrades,
		C.DRAW_DOMAIN,C.DRAFT_DOMAIN,spell.data.draw_key if spell else ""])
	rng.seed = salt.left(15).hex_to_int()
	var choices := []
	var campaign:bool=context.get("campaign_witness",false)
	var milestone:=campaign_milestone(context)
	var spell_cards:int=1 if milestone else (2 if campaign else 3)
	if spell!=null:
		if balance.token.requested(): return {"code":"CANCELLED"}
		var base := balance.evaluate(spell)
		if not base.ok: return {"code":"CANCELLED"} if balance.token.requested() or not issue else ordinary(context)
		var pool := _pool(context,rng)
		var alternate := {}
		while pool and choices.size()<spell_cards:
			var card := _test(context,balance,_take(pool,choices))
			if balance.token.requested(): return {"code":"CANCELLED"}
			if card.is_empty(): continue
			# Faster is not necessarily better. If the useful total falls
			# in matching encounters, first try another proven benefit.
			if card.weaker and card.change!=context.get("favorite",{}):
				alternate = card
			else: choices.append(card)
		if choices.size()<spell_cards and alternate: choices.append(alternate)
		choices.sort_custom(func(a,b):return _order(a)<_order(b))
	# Background checks populate the same proof cache without issuing
	# a hand, creating IDs or consuming a shared random stream.
	if not issue: return {}
	var available := ["armor","speed","max_hp"] if context.get("loadout",false) else GENERAL.duplicate()
	if milestone:
		# Mobility plus one meaningful defensive axis; rotate defense
		# deterministically rather than overloading the hand with spells.
		var defense:=["armor","max_hp"]
		_shuffle(defense,rng)
		available=["speed",defense[0],defense[1]]
	else:_shuffle(available,rng)
	return _complete(context,choices,available)

static func ordinary(context: Dictionary) -> Dictionary:
	return {} if context.is_empty() else _complete(context,[],["armor","speed","max_hp"] if context.get("loadout",false) else GENERAL)

static func _complete(context: Dictionary, choices: Array, available: Array) -> Dictionary:
	for field in available:
		if choices.size()==3: break
		choices.append({"change":{"id":-1,"field":field},"delta":2})
	for entry in choices:
		entry.stamp = context.stamp
		entry.id = C.fingerprint([context.stamp,entry.change,entry.get("next","")])
	return {"stamp":context.stamp,"choices":C.freeze(choices)}
