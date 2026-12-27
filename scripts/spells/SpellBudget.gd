extends RefCounted
const Options := preload("res://scripts/spells/SpellOptions.gd")
const Utility := preload("res://scripts/spells/SpellUtility.gd")
## Upper bounds over typed production edges. The runtime spends the same
## per-rule reservations even when a selected action later loses its target.
const C := preload("res://scripts/spells/SpellContract.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const Delivery := preload("res://scripts/spells/SpellDelivery.gd")
var delivery := Delivery.new()
var reachable := {}
var definition: Dictionary
var graph: Dictionary
var last := 0
var reached := {}
var error := {}
var _latest := {}
var _grades := {}
var _hops := 0

static func _over(key: String, actual: int, allowed: int, rule := 0) -> Dictionary:
	return {"code": "OVER_" + key.to_upper(), "used": actual, "allowed": allowed, "rule": rule}

static func payload(p: Dictionary, cap := 80) -> Dictionary:
	var result := {"damage": 0, "power": 0, "slow": 0, "forced": 0, "control": 0, "heal10": 0,
		"applications": 1 + p.neighbors, "statuses": 0, "tail": 0, "payments": 0, "periodic": 0, "rounding": 0}
	var stacks: int = Graph.named(p.effects, "consume").get("amount", 0)
	for e in p.effects:
		match e.kind:
			"damage":
				var hp := C.damage_units(e.amount,p.scale,p.extra,stacks)
				result.rounding = C.ceil_div(e.amount*(p.scale+p.extra*stacks),100)-hp
				result.damage += hp
				result.heal10 += mini(cap, floori(hp * p.leech / 10.0))
			"slow":
				result.slow += e.amount * e.duration
				result.power += C.ceil_div(e.amount * e.duration, C.WEIGHTS.slow)
			"push", "pull":
				result.forced += e.amount
				result.power += C.ceil_div(e.amount, C.WEIGHTS.push)
			"stun", "hold","fear","panic","charm","shrink","transfigure":
				result.control += e.duration
				result.power += C.ceil_div(e.duration, C.WEIGHTS.stun)
				if e.kind=="charm":
					result.damage += Options.ALLY_DAMAGE
					result.applications += 1
			"heal": result.heal10 += e.amount * 10
			"burn":
				result.periodic = e.ticks * e.amount
				result.damage += result.periodic
				result.applications += e.ticks
				result.payments += e.ticks
				result.tail = maxi(result.tail, e.ticks * e.interval)
		if e.kind in ["mark", "streak", "burn", "slow", "stun", "hold","fear","panic","charm","shrink","transfigure"]: result.statuses += 1
		if e.has("duration"): result.tail = maxi(result.tail, e.duration + 1)
	result.power += result.damage + p.neighbors + C.ceil_div(result.heal10 * C.WEIGHTS.heal, 10)
	return result

func _visit(source: int, when: String, time: int, generation: int, trail: Array, instant: int, anchors: int) -> void:
	if not error.is_empty(): return
	if time > C.MAX_HORIZON:
		error = _over("horizon", time, C.MAX_HORIZON)
		return
	last = maxi(last, time)
	for id in graph.children.get(source, {}).get(when, []):
		var r: Dictionary = definition.rules[id-1]
		var level := Graph.named(r.tests, "generation")
		if not level.is_empty() and generation > level.max: continue
		var gen: int = generation + int(not level.is_empty())
		var token: int = id + generation * Delivery.STRIDE
		if token in trail:
			error = {"code": "CYCLE", "rule": id}
			return
		var latest := time
		if when in ["catch", "arena_death", "arena_birth"]:
			var cap := Graph.named(r.tests, "before")
			if not cap.is_empty(): latest = mini(latest, cap.age)
		var due: int = latest + r.delay + (r.repeat - 1) * r.gap
		if when == "timer": due += r.at
		var height := 1 if due != time else instant + 1
		if height > 8 or trail.size() >= 32 or anchors > 4:
			error = {"code": "DEPTH", "rule": id}
			return
		reached[id] = true
		delivery.edge(token,trail)
		last = maxi(last, due)
		var key := Vector4i(token, height, anchors, trail.size())
		if _latest.get(key, -1) >= due: continue
		_latest[key] = due
		_hops += 1
		if _hops > 4096:
			error = {"code": "EXPANSION"}
			return
		var next := trail + [token]
		for a in r.actions:
			if not error.is_empty(): return
			match a.kind:
				"create", "link", "convert":
					var b: Dictionary = definition.bodies[a.body - 1]
					var end: int = due + b.life
					last = maxi(last, end)
					var links := anchors + 1 if a.get("frame") == "source" else 0
					if links > 4:
						error = {"code": "ANCHOR_DEPTH", "rule": id}
						return
					for event in graph.children.get(a.body, {}):
						if event == "arrival": continue
						var time_bound := due if event in ["timer", "spawn"] else end
						if event=="blocked": time_bound = due+Utility.duration(b.utility)
						if event == "cross" and b.get("sense_until", 0):
							time_bound = mini(time_bound, b.sense_until - 1)
						_visit(a.body, event, time_bound, gen, next, height if time_bound == due else 0, links)
				"apply":
					var p: Dictionary = definition.payloads[a.payload-1]
					var pricing := payload(p)
					last = maxi(last, due + pricing.tail)
					for e in p.effects:
						if e.kind == "mark" and e.channel <= definition.channels.size():
							last = maxi(last, due + definition.channels[e.channel - 1].life)
					for event in graph.children.get(-a.payload, {}):
						var tail: int = pricing.tail if event in ["tick", "death"] and pricing.payments else 0
						_visit(-a.payload, event, due + tail, gen, next, height if tail == 0 else 0, anchors)
				"travel":
					for target in Graph.arrival_types(definition, r, a):
						_visit(target, "arrival", due + a.hops * a.delay, gen, next, 0, anchors)
		if not definition.copy.is_empty() and id == definition.copy.rule:
			for event in ["cast", "timer"]:
				_visit(100, event, due + definition.copy.delay, gen, next, 0, 0)

static func _fit(total: Dictionary, cd: int) -> String:
	@warning_ignore("integer_division")
	var k: int = 1 + total.last / cd
	if k > 3: return "overlap"
	for key in C.AGGREGATE:
		if k * total[key] > C.AGGREGATE[key]: return key
	return ""

# Shared by the composer before assigning generated doses and by the
# definitive price after all explicit amounts and upgrades are in place.
func analyze(d: Dictionary, links: Dictionary, final: bool) -> Dictionary:
	definition = d
	graph = links
	for event in ["cast", "timer", "threshold"]:
		_visit(0, event, 0, 0, [], 0, 0)
	if not error.is_empty(): return error
	if last > C.MAX_HORIZON: return _over("horizon", last, C.MAX_HORIZON)
	if final and reached.size() < d.rules.size(): return {"code": "UNREACHABLE_RULE"}
	reachable = delivery.count(d)
	return {}

func price(d: Dictionary, links: Dictionary, cooldown: int, upgrades: int, final: bool) -> Dictionary:
	var problem := analyze(d,links,final)
	if not problem.is_empty(): return problem
	if graph.choice.is_empty(): return _price(d,cooldown,upgrades,0)
	# Charge the strongest complete alternative, including its descendants.
	# For overlap, take componentwise maxima across choices so different
	# branches on consecutive casts still fit the shared resource ceiling.
	var worst := {}
	var costs := []
	var recoveries := {}
	for index in graph.choice.count:
		var quote := _price(d,cooldown,upgrades,index+1)
		if quote.has("code"):
			quote.branch = index+1
			return quote
		costs.append(quote.power)
		if quote.has("recovery"): recoveries[index+1] = quote.recovery
		quote.erase("recovery")
		if worst.is_empty():
			worst = quote
			continue
		if quote.power>worst.power: worst.costs = quote.costs
		for k in quote:
			if quote[k] is int and k!="remaining": worst[k] = maxi(worst[k],quote[k])
		for i in quote.rules.size():
			if not quote.rules[i].is_empty(): worst.rules[i] = quote.rules[i]
	worst.branch_power = costs
	if not recoveries.is_empty(): worst.branch_recovery = recoveries
	worst.remaining = worst.budget-worst.power
	return worst

func _price(d: Dictionary, cooldown: int, upgrades: int, slot: int) -> Dictionary:
	var total := {"power": 0, "damage": 0, "slow": 0, "control": 0, "forced": 0, "blocked": 0, "reserved_damage": 0,
		"last": last, "rate": C.RATE + mini(10, upgrades), "rules": [], "uses": {}, "costs": []}
	for key in C.ROOT: total[key] = 0
	for key in C.AGGREGATE: total[key] = 0
	for key in Utility.LIMITS: total[key] = 0
	var counts := {}
	var routes := {}
	var readers := {}
	var writers := {}
	var action_flags := {}
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		if slot and r.branch.slot!=slot: continue
		for a in r.actions:
			if a.has("body"):
				counts[a.body] = mini(65, counts.get(a.body, 0) + r.quota * a.get("count", 1))
			if a.kind == "transfer":
				routes[r.source] = routes.get(r.source, 0) + r.quota
			if a.kind == "turn": action_flags[r.source] = true
	var first_contacts := {}
	var acquired := {}
	for i in d.rules.size():
		var id: int = i + 1
		var r: Dictionary = d.rules[i]
		if slot and r.branch.slot!=slot:
			total.rules.append({})
			continue
		var quota: int = r.quota
		var selects: int = r.select.get("limit", 2 if r.select.kind == "endpoints" else 1)
		var source: Dictionary = d.bodies[r.source-1] if r.source > 0 and r.source != 100 else {}
		var per_source: int = r.each * r.repeat * selects
		if r.source == 0 or r.source == 100:
			quota = mini(quota, r.repeat * selects)
		if r.source > 0 and counts.has(r.source):
			quota = mini(quota, counts[r.source] * per_source)
		var path_count: Vector2i = reachable.get(id,Vector2i(quota,0))
		var priced := mini(quota,path_count.x)
		var ranked := mini(priced,path_count.y)
		var initial: int = total.power
		var usage := {"quota": quota, "priced": priced, "ranked": ranked, "pierces": 0, "each": r.each, "selects": selects,
			"created": 0, "applications": 0, "power": 0}
		total.executions += quota
		var peak := C.ceil_div(quota, r.repeat) if r.event == "timer" else quota
		total.per_tick += peak
		if r.delay or r.repeat > 1: total.queued += quota
		if r.select.kind == "near":
			total.requests += peak
		if r.select.kind=="connected":
			# A breadth-first selection visits each endpoint once.
			total.adjacency += quota*2*C.ROOT.links
		if r.get("condition","") in ["crowded","isolated","foe_near","approaching","retreating"]: total.requests += 1
		if r.event=="meet":
			total.power += 2*priced
			total.requests += quota
		if r.event in ["contact", "enter", "exit", "cross", "stay", "coverage","meet"]:
			total.encounters += quota
			total.pairs += quota
		if r.event == "catch":
			var ceiling: int = Graph.named(r.tests, "shot").max_hp
			total.catches += quota
			total.blocked += quota * ceiling
			total.power += priced * ceiling
		var source_kind: String = source.get("kind", "")
		if source_kind == "actor" and r.event in ["timer", "contact", "return"]: total.actions += quota
		for a in r.actions:
			match a.kind:
				"create", "convert", "link":
					var b: Dictionary = d.bodies[a.body-1]
					var count: int = quota * a.get("count", 1)
					usage.created += count
					var paid: int = priced*a.get("count",1)
					if b.has("utility"): Utility.price(total,b.utility,count,paid)
					# Charge each overlapping copy for the maximum improvement,
					# even if the required event never happens in this wave.
					if b.has("ramp"): total.power += paid*b.ramp.levels*2
					if b.has("orbit_shift") or b.has("curve") or b.has("band"): total.power += 2*paid
					if b.has("flight") or b.has("at_site"):
						total.power += 3*paid
						if b.has("at_site") and a.heading!="aim": total.requests += peak
					if b.has("layout"): total.power += paid
					if b.has("pair_center"): total.power += 3*paid
					if b.get("region")=="outside": total.power += 2*paid
					if b.has("at_center"): total.power += 3*paid
					if b.has("axis_site"):
						total.power += 3*paid
						total.requests += peak
					if b.has("recoverable"): total.power += paid
					var listeners: Dictionary = graph.children.get(a.body,{})
					if listeners.has("alarm") or listeners.has("surrounded"):
						# One shared bounded neighborhood query per live source per tick.
						total.requests += count
						total.power += 2*paid
					if b.has("vitality"):
						total.vitality += count*b.vitality
						# A projectile that finishes a companion can be worth
						# up to 16 damage even if the companion has 1 HP left.
						total.power += paid*(b.vitality+15)
					if b.kind in ["point", "link", "actor", "zone"]: total.power += paid
					if b.kind == "link":
						total.links += count
						total.link_creations += count
					else:
						total.created += count
						total.live += count
					if a.kind == "convert": total.conversions += count
					if b.kind == "actor": total.actors += count
					if b.kind == "zone" or (b.kind == "actor" and graph.children.get(a.body, {}).has("catch")):
						total.sensors += count
					if b.kind == "shot": total.shots += count
					var path: Dictionary = b.get("path", {})
					var shape: Dictionary = b.get("shape", {})
					var pieces := 4 if path.get("kind") in ["spiral", "orbit"] else 1
					if b.has("walls"):
						pieces = 2
						total.power += paid*(1+b.walls.bounces+int(b.walls.gain>0))
					if shape.get("kind") == "strip": pieces = shape.points
					total.pieces += count * pieces
					if path.get("kind") in ["seek", "sortie", "rebound"] or Options.guided(b): total.requests += count
					if b.get("track", 0):
						if writers.has(b.track) or count > 1: return {"code": "ONE_WRITER", "rule": id}
						writers[b.track] = true
						var samples: int = b.life + 1 + mini(2, routes.get(a.body, 0))
						if samples > 121: return _over("track", samples, 121, id)
						total.samples += count * samples
						total.tracks += count
					if path.get("kind") == "playback":
						if readers.has(path.track) or count > 1: return {"code": "ONE_READER", "rule": id}
						readers[path.track] = true
				"apply":
					var p: Dictionary = d.payloads[a.payload-1]
					if not Graph.named(p.effects,"charm").is_empty(): total.requests += quota
					var price_info := payload(p, d.channels[p.bank-1].cap if p.bank and p.bank<=d.channels.size() else 80)
					usage.applications += quota * price_info.applications
					total.reserved_damage += quota*(price_info.damage+price_info.rounding)
					var refresh := 0
					if price_info.payments:
						var streams := delivery.streams(id,a.payload,priced)
						refresh = (priced-streams)*price_info.periodic
						if not usage.has("schedules"): usage.schedules = []
						usage.schedules.append([a.payload,streams,price_info.payments])
					# Keep per-attempt work and safety below. Only the economic
					# ledger can use proof that payments overlap or fall in immunity.
					var overlap := 0
					for e in p.effects:
						if e.kind=="slow":
							var ticks := delivery.slow_ticks(id,e.duration,priced)
							if ticks==e.duration*priced: continue
							var charge := C.ceil_div(ticks*e.amount,C.WEIGHTS.slow)
							overlap += priced*C.ceil_div(e.amount*e.duration,C.WEIGHTS.slow)-charge
							if not usage.has("slow_ticks"): usage.slow_ticks = []
							usage.slow_ticks.append([a.payload,ticks,charge])
						elif e.has("duration"):
							var allowed := delivery.controls(id,e,priced)
							if allowed==priced: continue
							overlap += (priced-allowed)*C.ceil_div(e.duration,C.WEIGHTS.stun)
							if e.kind=="charm": refresh += (priced-allowed)*Options.ALLY_DAMAGE
							if not usage.has("control_starts"): usage.control_starts = []
							usage.control_starts.append([a.payload,allowed,e.duration])
					total.damage += priced*price_info.damage-refresh
					total.power += priced*price_info.power-refresh-overlap
					for key in ["slow", "forced", "control", "statuses", "applications", "heal10"]:
						total[key] += quota * price_info[key]
					total.queued += quota * price_info.payments
					if p.share: total.adjacency += quota * 32
				"travel":
					var members: int = r.select.get("body", r.source)
					if members <= 0: return {"code": "SEED", "rule": id}
					var body: Dictionary = d.bodies[members-1]
					var geometric := 1
					for hop in a.hops: geometric = mini(a.visits, 1 + geometric*a.fan)
					# A wavefront may traverse other body types and enemy
					# endpoints. Only the fan, depth and visit limits constrain
					# every path. Mixed link types may allow degree four.
					var visits := mini(geometric, a.visits)
					total.traversals += quota
					total.arrivals += quota * visits
					total.queued += quota * visits
					total.adjacency += quota * visits * (6 if body.kind == "link" else 4)
				"depart":
					if r.quota > 3 * counts.get(r.source, 1): return {"code": "TRIPS", "rule": id}
		# Charge the delivering rule, even if its payload is installed by
		# another body. Multiple actions at one contact share its acquisition.
		var uses := delivery.deliveries(id,priced)
		if uses:
			if delivery.long_selection(id): total.power += uses
			if r.event not in Delivery.SENSORS:
				total.power += mini(uses,ranked)
			else:
				var unique := Delivery.acquisition(acquired,r,uses,mini(uses,ranked))
				total.power += unique.y
				uses = unique.x
				var path: Dictionary = source.get("path",{})
				if path.get("kind","") in ["seek","sortie","rebound","return"] or Options.guided(source) or Options.returns(source) \
						or path.get("approach",0)>0 or action_flags.has(r.source):
					usage.guided = uses
					total.power += uses*C.WEIGHTS.guided
				if source_kind=="shot":
					# A credit requires a distinct participating shot. Use
					# the fewest shots that can deliver this many contacts,
					# not the number of possible or unrelated launches.
					var capacity := delivery.contact_capacity(r,per_source)
					for a in r.actions:
						if a.kind=="retire" and a.ref=="source": capacity = 1
					var required := C.ceil_div(uses,capacity)
					var prior: int = first_contacts.get(r.source,0)
					var extra := uses-maxi(0,required-prior)
					first_contacts[r.source] = maxi(prior,required)
					usage.pierces = extra
					total.power += extra*C.WEIGHTS.pierce
		usage.power = total.power - initial
		total.rules.append(usage)
		if usage.power: total.costs.append([id, usage.power])
		for key in C.ROOT:
			if total[key] > C.ROOT[key]: return _over(key, total[key], C.ROOT[key], id)
		for key in Utility.LIMITS:
			if total[key]>Utility.LIMITS[key]: return _over(key,total[key],Utility.LIMITS[key],id)
	total.costs.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[0] < b[0]))
	@warning_ignore("integer_division")
	var allowance: int = total.rate * cooldown / 60
	var shortest := maxi(60, 6 * C.ceil_div(total.power * 10, total.rate))
	while shortest <= 360 and _fit(total, shortest) != "": shortest += 6
	total.min_cooldown = shortest if shortest <= 360 else 0
	if total.power > allowance:
		var err := _over("power", total.power, allowance, d.rules.size())
		err.min_cooldown = total.min_cooldown
		err.contributors = total.costs
		return err
	var bottleneck := _fit(total, cooldown)
	@warning_ignore("integer_division")
	total.overlap = 1 + last / cooldown
	if bottleneck != "":
		var used: int = total[bottleneck] * (1 if bottleneck == "overlap" else total.overlap)
		var err := _over(bottleneck, used, C.AGGREGATE.get(bottleneck, 3))
		err.min_cooldown = total.min_cooldown
		return err
	if total.heal10:
		var recovery := Utility.recovery_plan(d,cooldown,slot)
		if not recovery.is_empty(): total.recovery = recovery
	total.budget = allowance
	total.remaining = allowance - total.power
	return total
