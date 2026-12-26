extends RefCounted
## Suggest legal integer magnitudes for a fixed graph. No actor, target,
## event, clock, count, dependency or trigger can be changed by this search.
const C := preload("res://scripts/spells/SpellContract.gd")
const Budget := preload("res://scripts/spells/SpellBudget.gd")

static func _slots(d: Dictionary, local_payloads: int, local_bodies: int) -> Array:
	var slots := []
	for i in local_payloads:
		for e in d.payloads[i].effects:
			if e.kind not in ["damage","burn","slow","push","pull","heal"]: continue
			var floor_value := 10 if e.kind=="slow" else 1
			if e.amount<=floor_value: continue
			slots.append({"id":i+1,"node":e,"field":"amount","old":e.amount,
				"minimum":floor_value,"step":5 if e.kind=="slow" else 1})
	for i in local_bodies:
		var u: Dictionary = d.bodies[i].get("utility",{})
		if not u.has("hp"): continue
		var step := 4 if u.kind in ["barrier","guard_helper","refill_barrier"] else 2
		if u.hp>step: slots.append({"id":i+1,"node":u,"field":"hp","old":u.hp,"minimum":step,"step":step})
	return slots

static func _fraction(slots: Array, fraction: Vector2i) -> void:
	for s in slots:
		# Round UP to the next legal step. A 99% request cannot turn
		# a two-point dose into a one-point dose.
		var raw: int = C.ceil_div(s.old*fraction.x,fraction.y*s.step)*s.step
		s.node[s.field] = maxi(s.minimum,raw)

static func _price(d: Dictionary, graph: Dictionary) -> Dictionary:
	return Budget.new().price(d,graph,d.cast.cooldown,0,false)

static func _weaker(a: Dictionary, b: Dictionary) -> bool:
	var left: int = a.node[a.field]*b.old
	var right: int = b.node[b.field]*a.old
	if left!=right: return left<right
	# Spread indivisible remainders across a volley, without making
	# cast order, frame rate or random state part of a quoted amount.
	return a.order<b.order

static func fit(d: Dictionary, graph: Dictionary, local_payloads: int, local_bodies: int) -> Dictionary:
	# d is a validated private copy. Use exact rational breakpoints. Each
	# quote walks the real price ledger, including shared payloads, branches
	# and downstream multiplicity. Decreasing an amount never adds work.
	var slots := _slots(d,local_payloads,local_bodies)
	if slots.is_empty(): return {}
	var steps := [Vector2i(0,1)]
	for i in slots.size():
		var s: Dictionary = slots[i]
		s.order = (i*2)%slots.size()*2+int(2*i>=slots.size())
		for value in range(s.minimum,s.old+1,s.step): steps.append(Vector2i(value,s.old))
	steps.sort_custom(func(a,b):return a.x*b.y<b.x*a.y)
	var low := -1
	var high := steps.size()
	while high-low>1:
		var mid := (low+high)>>1
		_fraction(slots,steps[mid])
		if _price(d,graph).has("code"): high = mid
		else: low = mid
	if low<0: return {}
	_fraction(slots,steps[low])
	# Spend the remainder on the weakest affordable step first. A blocked
	# increment can only get more expensive as the other amounts increase.
	var pending := slots.duplicate()
	while not pending.is_empty():
		pending.sort_custom(_weaker)
		var s: Dictionary = pending.pop_front()
		var old: int = s.node[s.field]
		if old==s.old: continue
		s.node[s.field] += s.step
		if _price(d,graph).has("code"):
			s.node[s.field] = old
		elif s.node[s.field]<s.old:
			pending.append(s)
	var changes := []
	var support := []
	for s in slots:
		var actual: int = s.node[s.field]
		if actual==s.old: continue
		var deltas := support if s.field=="hp" else changes
		deltas.append([s.id,s.node.kind,s.old,actual])
	if changes.is_empty() and support.is_empty(): return {}
	var quote := _price(d,graph)
	if quote.has("code"): return {}
	return {"changes":changes,"support":support,"power":quote.power,"budget":quote.budget}

static func apply(d: Dictionary, proposal: Dictionary) -> void:
	for change in proposal.changes:
		for effect in d.payloads[change[0]-1].effects:
			if effect.kind==change[1]: effect.amount = change[3]
	for change in proposal.support: d.bodies[change[0]-1].utility.hp = change[3]
