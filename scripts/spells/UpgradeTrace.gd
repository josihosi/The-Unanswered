extends RefCounted
## Private, simulator-only receipts. Never part of a launch, quote or replay.
## A signal is a cause, not a benefit. Follow its receiver through delayed
## jobs, child bodies, status schedules and the final, positive payments.
var totals := {"firings":{}, "operations":{}, "bodies":{}, "rules":{}, "payloads":{}, "signals":{},
	"peak":{},"distinct":{},"ordinal":{},"doses":{},"first":{},"transfers":{},"depth":{},"departures":{}}
var _executions := {}
var _groups := {}
var _ticks := {}
var _instances := {}
var _siblings := {}
var _sample := 0
var _durable := false

# The fixed geometry of two moving layouts can make the second seed an
# exact duplicate. Repeat additive payments in their original order
# (including fractional distances) and copy first-payment keys into the
# next sample. Sets and maxima already contain the identical observation.
# This log is local to one evaluation and never crosses the worker boundary.
var remember_next := false
var _additions := []
var _moments := []

func _increase(row: Dictionary, key, delta) -> void:
	row[key] = row.get(key,0)+delta
	if remember_next: _additions.append([row,key,delta])

func _moment(row: Dictionary, key, tick: int) -> void:
	if row.has(key): return
	row[key] = tick
	if remember_next: _moments.append([row,key,tick])

func repeat_sample() -> void:
	assert(remember_next and not _durable)
	remember_next = false
	begin(false)
	for entry in _additions:
		entry[0][entry[1]] += entry[2]
	for entry in _moments:
		var key = entry[1]
		if key is Vector4i: key.x = _sample
		else: key = str(_sample)+key.substr(key.find("/"))
		entry[0][key] = entry[2]
	_additions.clear()
	_moments.clear()

# A fixed pack can demonstrate how many recipients one firing can reach.
# An unconstrained fight can lose, replace or move enemies between trials.
func begin(durable := true) -> void:
	_durable = durable
	if durable and not totals.has("recipients"): totals.recipients = {}
	_sample += 1
	_instances.clear()
	_siblings.clear()
	_executions.clear()
	_groups.clear()
	_ticks.clear()

func delivery(root: Dictionary, e: Dictionary, rid: int, tick: int, chosen: int, scheduled: bool) -> Dictionary:
	var previous: Dictionary = e.get("cause_chain",_instances.get(e.source,{}))
	var chain := {"cast":root.cast_ordinal,"slot":root.slot,"rule":rid,"source":e.source,
		"type":previous.get("type",0),"rules":previous.get("rules",[]).duplicate(),
		"bodies":previous.get("bodies",[]),"signals":previous.get("signals",[])}
	# Reusing a packet, hitting a different victim or paying a second
	# effect cannot stand in for a lost firing. Identify the actual path
	# from its branch and logical producer, not an arena instance ID.
	# Keep the serial of a repeated delivery even when only its child pays.
	var path: String = previous.get("path",str(root.slot))
	if e.has("signal_path"): path = e.signal_path+">"+path
	if path.length()>192: path = path.sha256_text()
	chain.path = path+"/%d:%d"%[rid,e.ordinal if scheduled else 0]
	chain.clock = scheduled or previous.get("clock",false) or e.has("signal_path")
	if e.type>0 and e.type!=100 and e.type!=chain.type:
		chain.type = e.type
		if e.type not in chain.bodies: chain.bodies = chain.bodies+[e.type]
	# A marker is shared with every resulting child. A firing that
	# produces several later payments is still only one paid firing.
	chain.markers = previous.get("markers",[])+[{"key":Vector3i(rid,root.id,e.source),
		"group":Vector4i(rid,root.id,e.source,tick),"chosen":chosen,"ordinal":e.ordinal}]
	if rid not in chain.rules: chain.rules.append(rid)
	if e.has("signal_rule"):
		chain.signals = chain.signals.duplicate()
		chain.signals.append([e.signal_rule,e.type,rid,e.source,e.signal_depth])
	return chain

func created(b: Dictionary, e: Dictionary) -> void:
	var chain: Dictionary = e.cause_chain.duplicate()
	# Number copies within a root and producer. Earlier/later casts and
	# births from unrelated branches must not shift this identity.
	var origin: String = chain.path+"."+str(b.type)
	var key := str(b.root)+":"+origin
	var n: int = _siblings.get(key,0)+1
	_siblings[key] = n
	chain.path = origin+"."+str(n)
	chain.source = b.id
	chain.type = b.type
	chain.bodies = chain.bodies.duplicate()
	if b.type not in chain.bodies: chain.bodies.append(b.type)
	_instances[b.id] = chain

func event(tick: int, kind: String, item: Dictionary) -> void:
	var amount: float
	var target: int = item.get("target",0)
	match kind:
		"absorb","recovery":
			if item.get("bank",0)>0: return # paid by the packet or settlement
			target = -item.get("helper",0)
			if target: kind += "_helper"
			amount = item.amount
		"wound":
			if item.cause!="strike": return
			kind = "shield"
			amount = item.amount
		"depart":
			if _instances.has(item.id):
				var route: Dictionary = _instances[item.id]
				route.trips = route.get("trips",0)+1
				totals.departures[route.type] = maxi(totals.departures.get(route.type,0),route.trips)
			return
		"retrieve","exchange": amount = 1
		"dash","recoil","glide","steer","grapple","evade","backtrack":
			amount = item.from.distance_to(item.pos)
		_: return
	paid(tick,_instances.get(item.id,{}),0,kind,target,amount)

func transfer(exit: int, edge: int) -> void:
	for h in [exit,edge]:
		if _instances.has(h):
			var k: int = _instances[h].type
			_increase(totals.transfers,k,1)

func redirected(tick: int, source: int, kind: String, id: int) -> void:
	paid(tick,_instances.get(source,{}),0,kind,id,1)

func _add(table: Dictionary, id: int, kind: String, amount: float) -> void:
	if not table.has(id): table[id] = {}
	var row: Dictionary = table[id]
	_increase(row,kind,amount)

func paid(tick: int, chain: Dictionary, payload: int, kind: String, target: int, amount: float) -> void:
	if chain.is_empty() or amount<=0: return
	var key := "%d/%d/%d/%s"%[chain.rule,chain.type,payload,kind]
	if chain.clock:
		var route: String = chain.path+"="+key
		totals.firings[route] = true
		if _durable:
			# Keep the recipient set on the original clock path through
			# delayed or periodic payments. Extra installments on a single
			# target don't prove that two targets could be paid.
			var cast := Vector2i(_sample,chain.cast)
			if not totals.recipients.has(cast): totals.recipients[cast] = {}
			var routes: Dictionary = totals.recipients[cast]
			if not routes.has(route): routes[route] = {}
			routes[route][target] = true
	for stage in chain.markers:
		var r: int = stage.key.x
		if not stage.has("paid"):
			stage.paid = true
			# A timer or threshold may fire a child. Compare when the
			# same firing actually helped, including later pulses.
			if r!=chain.rule or stage.ordinal>1:
				var route := "%d/0/%d/%s"%[r,stage.ordinal,key]
				if not totals.first.has(route): totals.first[route] = {}
				var action := Vector4i(_sample,chain.cast,chain.type,target)
				_moment(totals.first[route],action,tick)
			var count: int = _executions.get(stage.key,0)+1
			_executions[stage.key] = count
			totals.peak[r] = maxi(count,totals.peak.get(r,0))
			totals.ordinal[r] = maxi(stage.ordinal,totals.ordinal.get(r,0))
		if not stage.has("matched") and target>0 and stage.chosen==-target:
			stage.matched = true
			if not _groups.has(stage.group): _groups[stage.group] = {}
			var group: Dictionary = _groups[stage.group]
			group[target] = true
			totals.distinct[r] = maxi(totals.distinct.get(r,0),group.size())
	if kind=="burn":
		var dose := Vector4i(payload,chain.cast,chain.source,target)
		_ticks[dose] = _ticks.get(dose,0)+1
		totals.doses[payload] = maxi(_ticks[dose],totals.doses.get(payload,0))
	for body in chain.bodies: _add(totals.bodies,body,kind,amount)
	for rule in chain.rules: _add(totals.rules,rule,kind,amount)
	if payload: _add(totals.payloads,payload,kind,amount)
	# Rule and body IDs encode the branch. Preserve every functioning
	# operation, without requiring a moving victim to be the same serial.
	_increase(totals.operations,key,amount)
	if not chain.has("timed"):
		chain.timed = true
		# Match first useful consequence on the same branch, cast and
		# recipient. Keep timings apart from the number of effects.
		var mark := Vector4i(_sample,chain.cast,chain.type,target)
		if not totals.first.has(key): totals.first[key] = {}
		_moment(totals.first[key],mark,tick)
	for hop in chain.signals:
		totals.depth[hop[0]] = maxi(hop[4],totals.depth.get(hop[0],0))
		if not totals.signals.has(hop[0]): totals.signals[hop[0]] = {}
		var routes: Dictionary = totals.signals[hop[0]]
		var route := "%d/%d/%s"%[hop[1],hop[2],key]
		if not routes.has(route): routes[route] = {"amount":0.0,"first":{}}
		var row: Dictionary = routes[route]
		_increase(row,"amount",amount)
		var matched := "%d/%d/%d/%d/%d/%d"%[_sample,chain.slot,chain.cast,hop[3],chain.source,target]
		_moment(row.first,matched,tick)

static func preserves_firings(before: Dictionary, after: Dictionary) -> bool:
	for key in before.firings:
		if not after.firings.has(key): return false
	# Serial numbers identify duplicates within a trial. Across the pair
	# compare capacities only, never require the same enemy to be nearest.
	for cast in before.get("recipients",{}):
		var offered: Dictionary = after.get("recipients",{}).get(cast,{})
		for route in before.recipients[cast]:
			if offered.get(route,{}).size()<before.recipients[cast][route].size(): return false
	return true

static func preserved(before: Dictionary, after: Dictionary, clocks := true) -> bool:
	if clocks and not preserves_firings(before,after): return false
	for key in before.operations:
		if not after.operations.has(key): return false
	return true

static func faster(before: Dictionary, after: Dictionary, id: int) -> bool:
	var prior: Dictionary = before.signals.get(id,{})
	var gain := false
	for key in after.signals.get(id,{}):
		var row: Dictionary = after.signals[id][key]
		if not prior.has(key) or row.amount>prior[key].amount:
			gain = true
			continue
		if row.amount<prior[key].amount: return false
		for matched in row.first:
			if row.first[matched]<prior[key].first.get(matched,-1): gain = true
	for key in prior:
		if not after.signals.get(id,{}).has(key): return false
	return gain
