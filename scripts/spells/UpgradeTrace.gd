extends RefCounted
## Private, simulator-only receipts. Never part of a launch, quote or replay.
## A signal is a cause, not a benefit. Follow its receiver through delayed
## jobs, child bodies, status schedules and the final, positive payments.
var totals := {"operations":{}, "bodies":{}, "rules":{}, "payloads":{}, "signals":{}}
var _instances := {}
var _sample := 0

func begin() -> void:
	_sample += 1
	_instances.clear()

func delivery(root: Dictionary, e: Dictionary, rid: int) -> Dictionary:
	var previous: Dictionary = e.get("cause_chain",_instances.get(e.source,{}))
	var chain := {"cast":root.cast_ordinal,"slot":root.slot,"rule":rid,"source":e.source,
		"type":previous.get("type",0),"rules":previous.get("rules",[]).duplicate(),
		"bodies":previous.get("bodies",[]),"signals":previous.get("signals",[])}
	if rid not in chain.rules: chain.rules.append(rid)
	if e.has("signal_rule"):
		chain.signals = chain.signals.duplicate()
		chain.signals.append([e.signal_rule,e.type,rid,e.source])
	return chain

func created(b: Dictionary, e: Dictionary) -> void:
	var chain: Dictionary = e.cause_chain.duplicate()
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
		"catch": amount = item.damage
		"retrieve","exchange": amount = 1
		"dash","recoil","glide","steer","grapple","evade","backtrack":
			amount = item.from.distance_to(item.pos)
		_: return
	paid(tick,_instances.get(item.id,{}),0,kind,target,amount)

func _add(table: Dictionary, id: int, kind: String, amount: float) -> void:
	if not table.has(id): table[id] = {}
	var row: Dictionary = table[id]
	row[kind] = row.get(kind,0.0)+amount

func paid(tick: int, chain: Dictionary, payload: int, kind: String, target: int, amount: float) -> void:
	if chain.is_empty() or amount<=0: return
	for body in chain.bodies: _add(totals.bodies,body,kind,amount)
	for rule in chain.rules: _add(totals.rules,rule,kind,amount)
	if payload: _add(totals.payloads,payload,kind,amount)
	# Rule and body IDs encode the branch. Preserve every functioning
	# operation, without requiring a moving victim to be the same serial.
	var key := "%d/%d/%d/%s"%[chain.rule,chain.type,payload,kind]
	totals.operations[key] = totals.operations.get(key,0.0)+amount
	for hop in chain.signals:
		if not totals.signals.has(hop[0]): totals.signals[hop[0]] = {}
		var routes: Dictionary = totals.signals[hop[0]]
		var route := "%d/%d/%s"%[hop[1],hop[2],key]
		if not routes.has(route): routes[route] = {"amount":0.0,"first":{}}
		var row: Dictionary = routes[route]
		row.amount += amount
		var matched := "%d/%d/%d/%d/%d/%d"%[_sample,chain.slot,chain.cast,hop[3],chain.source,target]
		if not row.first.has(matched): row.first[matched] = tick

static func preserved(before: Dictionary, after: Dictionary) -> bool:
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
