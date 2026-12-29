extends RefCounted
## Target-local paid state and atomic packet settlement. A secondary share
## can kill, but can never amplify, redistribute or produce an extra hit.
const Links := preload("res://scripts/spells/InstanceLinks.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Options := preload("res://scripts/spells/SpellOptions.gd")
const Motion := preload("res://scripts/spells/SpellMotion.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")

static func _key(engine, root: int, source: int, target: int, channel: int) -> Vector4i:
	var split: bool = engine.d.channels[channel-1].stack == "source"
	return Vector4i(root, channel, target, source if split else 0)

static func stacks(engine, root: int, source: int, target: int, channel: int) -> int:
	return engine.statuses.get(_key(engine, root, source, target, channel), {}).get("value", 0)

static func _can_control(engine, id: int, duration: int) -> bool:
	if engine.world.has_method("may_claim_control") and not engine.world.may_claim_control(id,duration): return false
	if engine.world.foes[id].boss or engine.holds.has(id) or engine.immunity.get(id, -1) > engine.tick+1:
		return false
	var denied: Array = engine.intervals.get(id, [])
	for i in range(1, duration+1):
		var count := i
		for t in denied:
			if t > engine.tick+i-180: count += 1
		if count > 60: return false
	return true

static func eligible(engine, root: Dictionary, e: Dictionary, target: int, payload: int, spend: Dictionary) -> bool:
	var p: Dictionary = engine.d.payloads[payload-1]
	if p.recipient == "owner":
		return target == engine.OWNER and engine.bodies.get(e.source, {}).get("bank_open", false)
	if target >= 0 or target == engine.OWNER or not engine.exists(target): return false
	# An immune boss cannot exhaust the contact allowance of an attack
	# that affects ordinary foes only. Mixed packets still pay in full.
	const ORDINARY := ["push","pull","stun","hold","fear","panic","charm","shrink","transfigure"]
	if engine.world.foes[-target].boss and p.effects.all(func(f):return f.kind in ORDINARY):
		return false
	if e.encounter:
		var key := Vector4i(e.source, payload, target, e.encounter)
		if engine._seen_packets.has(key) or spend.has(key): return false
		spend[key] = true
	for effect in p.effects:
		if effect.kind == "consume":
			var need: int = spend.get(effect.channel, 0) + effect.amount
			if stacks(engine, root.id, e.source, target, effect.channel) < need: return false
			spend[effect.channel] = need
		if effect.kind == "hold":
			if root.hard or not engine.exists(e.source) or engine.bodies[e.source].carried: return false
			if not _can_control(engine, -target, effect.duration): return false
		if effect.kind in ["stun","fear","panic","charm","shrink","transfigure"] and p.effects.size()==1 and not _can_control(engine,-target,effect.duration):
			return false
		if effect.kind == "streak":
			var key := _key(engine, root.id, e.source, target, effect.channel)
			if engine.statuses.has(key) and engine.statuses[key].pulse == e.pulse: return false
	return true

static func _spend(engine, root: Dictionary, e: Dictionary, target: int, p: Dictionary) -> int:
	var effect := Graph.named(p.effects, "consume")
	if effect.is_empty(): return 0
	var key := _key(engine, root.id, e.source, target, effect.channel)
	if engine.statuses.get(key, {}).get("value", 0) < effect.amount: return -1
	engine.statuses[key].value -= effect.amount
	if engine.statuses[key].value <= 0: engine.statuses.erase(key)
	engine.record("consume", {"id": e.source, "target": -target, "amount": effect.amount, "pos": e.pos})
	return effect.amount

static func _pay(engine, root: Dictionary, id: int, amount: int, packet: int, e: Dictionary,
		payload: int, secondary: bool, periodic: bool) -> Dictionary:
	if not engine.world.targetable(id) or not engine.reserve(root, "applications"): return {}
	var loss: Dictionary = engine.world.hit(id, amount, packet, e.source, e.credit)
	if not loss.accepted: return {}
	if engine.receipts:
		engine.receipts.paid(engine.tick,e.get("cause_chain",{}),payload,"burn" if periodic else "damage",id,loss.applied)
	engine.stats.damage += loss.applied
	engine.stats.attempt += amount
	engine.stats.overkill += amount-loss.applied
	engine.stats.kills += int(loss.killed)
	engine.stats.hits += 1
	engine.record("payment", {"id": e.source, "target": id, "amount": loss.applied, "attempt": amount,
		"packet": packet, "secondary": secondary, "payload": payload, "periodic": periodic,
		"pos": loss.position, "killed": loss.killed})
	if loss.applied>0 and not periodic and engine.d.payloads[payload-1].element=="storm":
		engine.record("shock",{"id":e.source,"target":id,"pos":loss.position,"amount":loss.applied,"packet":packet})
		if not secondary and engine.monitor: engine.monitor.note(e.source,"shock")
	if loss.killed and loss.get("boss",false): engine.world.settled(loss)
	if loss.killed and not engine.stopped:
		_clear_target(engine, id)
		if not secondary and not loss.get("boss", false):
			var death: Dictionary = engine.receipt(e,"death",-payload,-id)
			death.defeat = id
			death.pos = loss.position
			death.subject_at = loss.position
			death.encounter = 0
			death.silhouette = loss.get("silhouette", "fast")
			engine.publish(death)
	return loss

static func _allocate(engine, root: Dictionary, target: int, p: Dictionary, damage: int) -> Array:
	var allocations := [[-target, damage]]
	if not p.share or not damage: return allocations
	var neighbors := Links.connected(engine, root, target, p.group, 8, p.neighbors)
	if neighbors.is_empty(): return allocations
	neighbors.sort_custom(func(a, b): return -a < -b)
	var pool := floori(damage*p.share/100.0)
	allocations[0][1] -= pool
	for i in neighbors.size():
		var amount := floori(pool/float(neighbors.size())) + int(i < pool % neighbors.size())
		if amount > 0: allocations.append([-neighbors[i], amount])
	return allocations

static func apply(engine, root: Dictionary, e: Dictionary, target: int, payload: int, origin: Vector2, rid: int) -> void:
	var p: Dictionary = engine.d.payloads[payload-1]
	if p.recipient == "owner":
		if not engine.reserve(root, "applications"): return
		var previous: float = engine.stats.healing
		_recover(engine, root, e, p.effects[0].amount * 10,payload)
		if engine.stats.healing>previous: engine.observe(-payload,"heal")
		return
	if not engine.exists(target): return
	var spending := _spend(engine, root, e, target, p)
	if spending < 0: return
	if e.encounter: engine._seen_packets[Vector4i(e.source, payload, target, e.encounter)] = true
	var base: int = Graph.named(p.effects, "damage").get("amount", 0)
	var damage := C.damage_units(base,p.scale,p.extra,spending)
	var allocations := _allocate(engine, root, target, p, damage)
	engine.packet += 1
	var packet: int = engine.packet
	var total := 0.0
	var receipt: Dictionary = engine.receipt(e,"hit",-payload,target)
	receipt.packet = packet
	receipt.rule = rid
	if e.name not in ["contact", "cross", "enter", "stay", "exit", "coverage"]:
		receipt.pos = engine.pos(target)
	var impact_site: Vector2 = engine.pos(target)
	receipt.subject_at = impact_site
	var accepted := false
	for i in allocations.size():
		if engine.stopped or not engine.world.valid(): return
		var portion: Array = allocations[i]
		if portion[1] > 0:
			var loss := _pay(engine, root, portion[0], portion[1], packet, receipt, payload, i > 0, false)
			if not loss.is_empty():
				total += loss.applied
				if i == 0: accepted = true
				elif loss.applied>0: engine.observe(-payload,"share")
		elif not engine.reserve(root, "applications"): return
	if engine.stopped or not engine.world.valid(): return
	var applied := []
	if total>0:
		engine.observe(-payload,"damage")
		applied.append("damage")
	if p.leech and total > 0 and engine.exists(e.source):
		var gain := floori(total * p.leech / 10.0)
		var bank: Dictionary = engine.bodies[e.source].banks
		var value: int = bank.get(p.bank, {}).get("amount", 0)
		var channel: Dictionary = engine.d.channels[p.bank-1]
		bank[p.bank] = {"amount": mini(channel.cap, value+gain), "end": engine.tick+channel.life}
		engine.record("bank", {"id": e.source, "value": bank[p.bank].amount, "pos": receipt.pos})
	var threshold := spending > 0
	if engine.exists(target):
		for kind in ["mark", "streak", "burn", "slow", "push", "pull", "stun", "hold","fear","panic","charm","shrink","transfigure"]:
			var effect := Graph.named(p.effects, kind)
			if effect.is_empty(): continue
			var result := _apply_status(engine, root, receipt, target, effect, origin, payload)
			if result>0:
				applied.append(kind)
				if kind!="burn": engine.observe(-payload,kind,e.source)
			accepted = accepted or result > 0
			threshold = threshold or result == 2
	if accepted:
		# Record the recipient's side at the instant of selection, before any
		# knockback. Delayed burns cannot establish another leading contact.
		if engine.monitor:
			var plane: float = (impact_site-engine.world.caster).dot(engine.world.heading)
			engine.monitor.note(e.source,"rear_contact" if plane<0 else "front_contact")
		receipt.loss = total
		var body: Dictionary = engine.bodies.get(e.source,{})
		if not body.is_empty() and Evidence.piercing(body.def,engine.d.rules[rid-1]):
			# A volley hitting different foes is not one piercing projectile.
			var first: int = body.get("pierced",target)
			if first!=target: engine.observe(body.type,"pierce",body.id)
			body.pierced = first
		if not body.is_empty():
			body.paid_hits = body.get("paid_hits",0)+1
			if engine.monitor and body.paid_hits==1 and body.def.kind=="shot" and body.def.shape.kind=="disk":
				engine.monitor.disk_size(body,true)
			if engine.monitor and body.def.get("shape",{}).get("kind")=="disk" and body.def.kind=="zone":
				var radius: float = body.get("earned_radius",body.def.shape.radius)
				if impact_site.distance_to(body.pos)<=radius+engine.world.foes.get(-target,{}).get("radius",0.0):
					engine.monitor.note(e.source,"disk_contact")
			if body.get("landed",false) and engine.tick==body.born+body.airtime:
				engine.observe(-payload,"landing_hit",body.id)
			if body.has("rank") and (body.get("lock",0)==target or body.get("selected",0)==target):
				var measure := "ranked_hit"
				if body.rank.has("selected_radius"):
					measure = "largest_hit" if body.rank.selected_radius>body.rank.other_radius else "smallest_hit"
				engine.observe(body.type,measure,body.id)
			receipt.hit_number = body.paid_hits
			if body.has("trigger_foe"):
				var same: bool = target==body.trigger_foe
				if same==(body.def.recipient=="same_foe"):
					engine.observe(body.type,body.def.recipient,body.id)
					if body.get("lock",0)==target and body.travelled>=24 and engine.tick-body.born>=5:
						engine.observe(body.type,"pursuit_hit")
						engine.record("pursue",{"id":body.id,"target":-target,"parent":body.parent,
							"from":body.origin,"pos":receipt.pos,"duration":engine.tick-body.born,"travel":body.travelled})
					engine.record("follow_hit",{"id":body.id,"parent":body.parent,"source":-body.trigger_foe,"target":-target,"pos":receipt.pos})
			if body.has("previous_foe") and target!=body.previous_foe and not body.visited.has(target):
				engine.observe(body.type,"handoff")
				engine.record("handoff",{"id":body.id,"source":-body.previous_foe,"target":-target,"pos":receipt.pos})
		if not body.is_empty() and engine.d.rules[rid-1].policy=="interval":
			if not body.has("repeat_hits"): body.repeat_hits = {}
			var repeat_key := Vector2i(payload,target)
			if body.repeat_hits.has(repeat_key): engine.observe(body.type,"repeat",body.id)
			body.repeat_hits[repeat_key] = true
		if body.get("boost",0)>0 and body.def.walls.reset=="hit":
			body.boost = 0
			engine.record("reset_speed",{"id":e.source,"pos":receipt.pos,"speed":body.def.path.speed})
		var contact := {"id": e.source, "target": -target, "pos": receipt.pos, "amount": total,
			"payload": payload, "ordinal": e.ordinal, "leg": e.leg, "packet": packet, "element": p.element,
			"applied":applied,"recipient_at":impact_site,"actor_at":body.get("pos",receipt.pos),"crossed":e.name=="cross"}
		if body.get("def",{}).has("region") and e.name=="contact":
			contact.boundary = Options.boundary(body.def)
			contact.reach = body.def.shape.radius
		if engine.tracks_movers and engine.d.rules[rid-1].get("condition","") in ["foe_moving","foe_still"]:
			contact.motion_guard = engine.d.rules[rid-1].condition
		if engine.show_ranges:
			var selector: Dictionary = engine.d.rules[rid-1].select
			if selector.kind=="near": engine.view_range("burst",e.pos,selector.radius)
		engine.record("hit",contact)
		engine.publish(receipt)
		if threshold:
			var change := receipt.duplicate()
			change.name = "threshold"
			engine.record("threshold", {"id": e.source, "target": -target, "pos": receipt.pos})
			engine.publish(change)

static func _apply_status(engine, root: Dictionary, e: Dictionary, target: int, effect: Dictionary,
		origin: Vector2, payload: int) -> int:
	var id := -target
	var kind: String = effect.kind
	if kind in ["push", "pull"]:
		var source: Dictionary = engine.bodies.get(e.source,{})
		var basis: String = source.get("def",{}).get("push_direction","") if kind=="push" else ""
		if basis=="away_from_owner": origin = engine.world.caster
		var delta: Vector2 = engine.pos(target) - origin
		if basis=="along_aim": delta = Vector2.from_angle(source.base)
		if basis=="scatter":
			var token := C.fingerprint([engine.world.run_seed,engine.spell.draw_key,root.cast_ordinal,e.source,target,engine.packet])
			delta = Vector2.from_angle(TAU*(token.left(4).hex_to_int()%16)/16.0)
		# A center hit has no radial normal. Carry the incoming heading
		# through the contact, then use the cast direction for a still field.
		if kind=="push" and delta.is_zero_approx():
			delta = e.dir
			if delta.is_zero_approx(): delta = root.aim
			if delta.is_zero_approx(): delta = Vector2.RIGHT
		var distance := minf(effect.amount, 30.0-engine.forced.get(id, 0.0))
		if kind == "pull": distance = -minf(distance, delta.length())
		var before: Vector2 = engine.pos(target)
		var requested := delta.normalized()*distance
		var amount: float = engine.world.displace(id, requested)
		if amount <= 0: return 0
		engine.forced[id] = engine.forced.get(id, 0.0)+amount
		if engine.receipts: engine.receipts.paid(engine.tick,e.cause_chain,payload,kind,id,amount)
		engine.stats.displacement += amount
		if kind=="pull" and source.has("pair") and target in source.pair and engine.pos(target).distance_squared_to(origin)<before.distance_squared_to(origin):
			source.pulled[target] = true
			if source.pulled.size()==2 and not source.has("joined"):
				var other: int = source.pair[1] if target==source.pair[0] else source.pair[0]
				var gap: float = engine.pos(target).distance_to(engine.pos(other)) if engine.exists(other) else INF
				# Both foes moving inward is attraction. Only actual contact
				# between the two selected, living foes demonstrates a clash.
				if is_finite(gap):
					var radii: float = engine.world.foes[id].radius+engine.world.foes[-other].radius
					var joined: bool = gap<=radii
					if joined:
						source.joined = true
						engine.observe(source.type,"converged")
					engine.record("converge" if joined else "attract",{"id":e.source,"target":id,"other":-other,"pos":origin,"gap":gap,"radius":radii})
		var after: Vector2 = engine.pos(target)
		var relative := after.distance_to(origin)-before.distance_to(origin)
		if basis in ["along_aim","scatter"]:
			if (after-before).dot(delta)>0: engine.observe(-payload,basis,e.source)
			else: engine.observe(-payload,"force_reversed")
		elif (kind=="push" and relative>0) or (kind=="pull" and relative<0):
			engine.observe(-payload,"outward" if kind=="push" else "inward")
		if (kind=="push" and basis not in ["along_aim","scatter"] and relative<0) or (kind=="pull" and relative>0):
			engine.observe(-payload,"force_reversed")
		var report := {"id":e.source,"payload":payload,"target": id, "pos":after, "origin":before,
			"from":origin,"at":engine.world.caster,"amount":amount}
		if basis in ["along_aim","scatter"]:
			report.axis = delta
			report.basis = basis
		engine.record(kind,report)
		if engine.world.struck_boundary(id,before,requested):
			var impact: Dictionary = engine.receipt(e,"slam",-payload,target)
			impact.pos = engine.pos(target)
			impact.dir = requested.normalized()
			engine.observe(-payload,"slam")
			engine.record("slam",{"id":e.source,"payload":payload,"target":id,"pos":impact.pos,"from":before})
			engine.publish(impact)
		return 1
	if not engine.reserve(root, "statuses"): return 0
	if kind in ["stun", "hold","fear","panic","charm","shrink","transfigure"]:
		if not _can_control(engine, id, effect.duration): return 0
		if kind == "hold":
			if root.hard or not engine.exists(e.source) or not engine.world.hold(id, true, e.pos): return 0
			root.hard = id
			engine.bodies[e.source].carried = target
		if engine.world.has_method("claim_control"): engine.world.claim_control(id)
		engine.holds[id] = {"kind": kind, "id": e.source, "root": root.id, "target": id,
			"start": engine.tick, "end": engine.tick+effect.duration+1, "pos": e.pos}
		if kind=="fear":
			var origin_body: Dictionary = engine.bodies.get(e.source,{})
			if origin_body.get("def",{}).get("fear_center")=="object":
				engine.holds[id].scare_source = origin_body.pos
		if kind=="transfigure":
			var source: Dictionary = engine.bodies.get(e.source,{})
			engine.holds[id].art = source.get("def",{}).get("art",1)
		engine.record(kind, engine.holds[id].duplicate())
		if engine.receipts: engine.holds[id].proof = [e.cause_chain,payload]
		if kind in Options.INFLUENCE:
			engine.holds[id].dir = e.dir
			engine.holds[id].payload = payload
			engine.world.direct(id,kind,Vector2.ZERO)
		return 1
	if kind == "slow":
		var key := Vector4i(root.id, -e.packet, target, e.source)
		var amount: float = effect.amount * (0.5 if engine.world.foes[id].boss else 1.0)
		engine.statuses[key] = {"kind": kind, "target": id, "value": amount, "root": root.id,
			"end": engine.tick+effect.duration+1, "loss": "time"}
		if engine.receipts: engine.statuses[key].proof = [e.cause_chain,payload]
		if engine.d.payloads[payload-1].element=="water":
			engine.statuses[key].wet = true
			engine.record("wet",{"id":e.source,"target":id,"pos":engine.pos(target),"amount":amount,"duration":effect.duration})
			if engine.monitor: engine.monitor.note(e.source,"wet")
		engine.record(kind, {"id": e.source, "target": id, "pos": e.pos, "amount": amount, "duration": effect.duration})
		return 1
	var channel: Dictionary = engine.d.channels[effect.channel-1]
	var key := _key(engine, root.id, e.source, target, effect.channel)
	var state: Dictionary = engine.statuses.get(key, {"kind": kind, "target": id, "root": root.id,
		"value": 0, "loss": channel.loss, "contributors": {}})
	var last: int = mini(root.deadline+1, engine.tick+channel.life)
	state.contributors[e.source] = last
	state.end = last
	var threshold := false
	match kind:
		"streak":
			if e.pulse == state.get("pulse", -1): return 0
			if e.series == state.get("series", -1) and e.ordinal == state.get("ordinal", -2) + 1:
				state.value += 1
			else: state.value = 1
			state.ordinal = e.ordinal
			state.series = e.series
			state.pulse = e.pulse
			if state.value >= effect.threshold:
				state.value -= effect.threshold
				threshold = true
		"mark": state.value = mini(channel.cap, state.value + effect.amount)
		"burn":
			if not state.has("next"):
				state.next = engine.tick + effect.interval
				state.amount = effect.amount
				state.remaining = effect.ticks
				state.venom = engine.d.payloads[payload-1].element=="venom"
				state.gap = effect.interval
				state.payload = payload
				state.event = e
				state.value = effect.ticks
	engine.statuses[key] = state
	engine.record(kind, {"target": id, "pos": e.pos, "value": state.value, "ordinal": e.ordinal})
	return 2 if threshold else 1

static func _recover(engine, root: Dictionary, e: Dictionary, amount: int, payload := 0) -> void:
	if not engine.exists(e.source) or not engine.bodies[e.source].bank_open: return
	engine.bodies[e.source].bank_open = false
	if not engine.reserve(root, "heal10", amount): return
	var actual: float = engine.world.rolling_heal(amount)
	if engine.receipts: engine.receipts.paid(engine.tick,e.cause_chain,payload,"heal",0,actual)
	engine.stats.healing += actual
	engine.record("recovery", {"id": e.source, "pos": engine.world.caster, "amount": actual, "bank": amount})

static func settle(engine, root: Dictionary, e: Dictionary, channel: int) -> void:
	var banks: Dictionary = engine.bodies[e.source].banks
	var entry: Dictionary = banks.get(channel, {})
	banks.erase(channel)
	var previous: float = engine.stats.healing
	_recover(engine, root, e, entry.get("amount", 0) if entry.get("end", 0) > engine.tick else 0)
	if engine.stats.healing>previous:
		engine.observe(engine.bodies[e.source].type,"settle")
		engine.observe(engine.bodies[e.source].type,"settle_"+str(channel))

static func periodic(engine) -> void:
	for key in engine.statuses.keys():
		if engine.stopped or not engine.statuses.has(key): continue
		var state: Dictionary = engine.statuses[key]
		if state.kind != "burn" or state.next != engine.tick or state.remaining <= 0: continue
		state.remaining -= 1
		state.value = state.remaining
		state.next += state.gap
		if not engine.world.targetable(state.target): continue
		var e: Dictionary = state.event.duplicate()
		e.pos = engine.pos(-state.target)
		e.subject_at = e.pos
		e.name = "tick"
		engine.packet += 1
		e.packet = engine.packet
		var loss := _pay(engine, engine.roots[state.root], state.target, state.amount,
			engine.packet, e, state.payload, false, true)
		if engine.stopped or loss.is_empty(): continue
		if loss.applied>0:
			engine.observe(-state.payload,"burn",e.source)
			engine.observe(-state.payload,"venom_tick" if state.get("venom",false) else "fire_tick",e.source)
		e.loss = loss.applied
		engine.publish(e)

# Enemies pursue the last visible position. A veil never cancels damage,
# projectiles or body contact. Charge the full order and share its immunity
# with all other control even when the player leaves cover early.
static func conceal(engine, root: Dictionary, b: Dictionary) -> void:
	var w = engine.world
	var u: Dictionary = b.def.utility
	var decoy: bool = u.kind=="lure"
	if not decoy and w.caster.distance_to(b.pos)>b.def.shape.radius: return
	var site: Vector2 = b.pos if decoy else w.caster
	var picks: Array = w.pick(site,360,u.limit,"nearest",{},true,func(h):return _can_control(engine,-h,u.ticks))
	for h in picks:
		if not engine.reserve(root,"statuses"): return
		var id: int = -h
		var state := {"kind":u.kind,"id":b.id,"root":root.id,"target":id,"last":site,
			"start":engine.tick,"end":engine.tick+u.ticks+1,"pos":b.pos}
		if w.has_method("claim_control"): w.claim_control(id)
		engine.holds[id] = state
		w.direct(id,u.kind,(site-w.foes[id].pos).normalized())
		if not decoy: w.hide_owner(true)
		engine.record("bait" if decoy else "hide",{"target":id,"pos":b.pos,"id":b.id,"duration":u.ticks})

static func update_cover(engine) -> void:
	var w = engine.world
	for id in engine.holds.keys():
		var state: Dictionary = engine.holds[id]
		if state.kind not in ["veil","lure"]: continue
		if not engine.exists(state.id) or not w.targetable(id):
			release(engine,id,false)
			continue
		var body: Dictionary = engine.bodies[state.id]
		var center: Vector2 = w.caster+body.local if body.frame==engine.OWNER else body.pos
		# Enemies steer before the next body update. Aim at the visible
		# decoy, not the pivot used for its orbit or following path.
		# A fixed owner-relative field already moves with its anchor.
		if state.kind=="lure":
			state.last = center if body.def.path.kind=="fixed" else body.pos
		elif w.caster.distance_to(center)>body.def.shape.radius:
			release(engine,id,true)
			continue
		var from: Vector2 = w.foes[id].pos
		var travel: Vector2 = state.last-from
		var bearing: Vector2 = travel.normalized() if travel.length()>2 else Vector2.ZERO
		w.direct(id,state.kind,bearing)
		if state.kind=="lure":
			# Changing an order alone proves nothing. Require actual enemy
			# movement in a different direction from ordinary pursuit.
			if state.has("previous"):
				var delta: Vector2 = from-state.previous
				if delta.dot(state.aim)>0.05 and state.aim.dot(state.ordinary)<0.95:
					engine.stats.control += 1
					if engine.receipts: engine.receipts.redirected(engine.tick,body.id,state.kind,id)
					state.steps = state.get("steps",0)+1
					if state.steps==3:
						engine.observe(body.type,"lure",body.id)
						engine.record("pursuit",{"id":body.id,"target":id,"from":state.previous,"pos":from,"to":state.aim_site,"owner":state.aim_owner})
			state.previous = from
			state.aim = bearing
			state.aim_site = state.last
			state.aim_owner = w.caster
			state.ordinary = from.direction_to(w.caster)
			continue
		if not bearing.is_equal_approx(from.direction_to(w.caster)) and from.distance_to(w.caster)>2:
			engine.stats.control += 1
			if engine.receipts: engine.receipts.redirected(engine.tick,body.id,state.kind,id)
			if not state.has("witness"):
				state.witness = true
				engine.observe(body.type,"veil")
				engine.record("divert",{"target":id,"pos":from,"id":body.id,"to":state.last,"from":w.caster,"dir":bearing})

static func release(engine, id: int, normal: bool) -> void:
	if not engine.holds.has(id): return
	var state: Dictionary = engine.holds[id]
	engine.holds.erase(id)
	engine.immunity[id] = engine.tick + C.IMMUNITY_TICKS
	if state.kind=="veil" and not engine.holds.values().any(func(order):return order.kind=="veil"):
		engine.world.hide_owner(false)
	if state.kind in Options.INFLUENCE or state.kind in ["veil","lure"]:
		engine.world.direct(id,"",Vector2.ZERO)
		if engine.world.foes.has(id): state.pos = engine.world.foes[id].pos
	if state.kind == "hold":
		if engine.roots.has(state.root): engine.roots[state.root].hard = 0
		var live: bool = engine.exists(state.id)
		var at: Vector2 = engine.pos(state.id) if live else state.pos
		if engine.bodies.has(state.id): engine.bodies[state.id].carried = 0
		var ok: bool = engine.world.hold(id, false, at)
		if ok and engine.world.foes.has(id):
			state.pos = engine.world.foes[id].pos
			if engine.monitor: engine.monitor.note(state.id,"release")
		if normal and live and ok:
			engine.publish(engine.event(engine.bodies[state.id], "release", -id, state.pos))
	if engine.world.has_method("release_control"): engine.world.release_control(id,engine.tick+C.IMMUNITY_TICKS)
	engine.record("release", {"id": state.id, "target": id, "normal": normal, "pos": state.pos})

# Temporary allegiance retains the same health, serial and reward path.
# One prepaid secondary strike can never raise or convert its own victims.
static func _steer(engine, state: Dictionary) -> void:
	var id: int = state.target
	var w = engine.world
	var from: Vector2 = w.foes[id].pos
	var age: int = engine.tick-state.start-1
	var dir := Motion.direction(from-w.caster,state.dir)
	match state.kind:
		"fear":
			# Steering and measurement share the chosen reference but never
			# credit a direction request without real victim displacement.
			var center: Vector2 = w.caster
			var attached := state.has("scare_source")
			if attached:
				if engine.exists(state.id): state.scare_source = engine.bodies[state.id].pos
				center = state.scare_source
			dir = Motion.direction(from-center,state.dir)
			if state.has("last_foe"):
				var before: Vector2 = state.last_foe
				var anchor: Vector2 = state.last_center
				var delta := from.distance_to(anchor)-before.distance_to(anchor)
				if delta>0.05 and not state.has("seen_escape"):
					state.seen_escape = true
					engine.record("fled",{"id":state.id,"target":id,"origin":before,"pos":from,"at":anchor,"object":attached})
				elif delta< -0.05 and engine.monitor:
					engine.monitor.flaw(state.id,"fear_reversed")
			state.last_foe = from
			state.last_center = center
		"shrink": dir = (w.caster-from).normalized()*0.5
		"transfigure": dir = Vector2.ZERO
		"panic":
			# A finite zigzag, independent of the run's other random draws.
			var leg := floori(age/9.0)
			var angle: float = (id%7)*TAU/7 + leg*2.4
			dir = Vector2.from_angle(angle)
		"charm":
			dir = Motion.direction(w.caster-from,Vector2.ZERO) if w.caster.distance_to(from)>64 else Vector2.ZERO
			if not state.get("spent",false):
				if age%12==0:
					var choices: Array = w.pick(from,320,1,"nearest",{-id:true},true)
					state.destination = 0 if choices.is_empty() else -choices.front()
				var other: int = state.get("destination",0)
				if other and w.targetable(other) and not w.foes[other].boss:
					var dist: Vector2 = w.foes[other].pos-from
					if dist.length()<=32:
						state.spent = true
						engine.packet += 1
						var loss := _pay(engine,engine.roots[state.root],other,Options.ALLY_DAMAGE,engine.packet,
							{"source":state.id,"credit":"ally"},state.payload,true,false)
						if not loss.is_empty():
							engine.record("ally_hit",{"id":state.id,"ally":id,"target":other,"amount":loss.applied,"pos":loss.position})
					elif dist.length()<=320: dir = dist.normalized()
	w.direct(id,state.kind,dir)

static func advance(engine) -> void:
	for id in engine.intervals.keys():
		var times: Array = engine.intervals[id]
		while not times.is_empty() and times.front() <= engine.tick-180: times.pop_front()
		if times.is_empty(): engine.intervals.erase(id)
	for id in engine.immunity.keys():
		if engine.immunity[id] <= engine.tick: engine.immunity.erase(id)
	for id in engine.holds.keys():
		if not engine.holds.has(id): continue
		if engine.tick >= engine.holds[id].end: release(engine, id, true)
		elif engine.world.foes.has(id):
			if engine.monitor and engine.tick-engine.holds[id].start>=60: engine.monitor.note(engine.holds[id].id,"effect_second")
			if engine.holds[id].kind in Options.INFLUENCE: _steer(engine,engine.holds[id])
			if engine.stopped: return
			if engine.holds[id].kind not in ["veil","lure"]:
				engine.stats.control += 1
				if engine.receipts:
					var held: Dictionary = engine.holds[id]
					engine.receipts.paid(engine.tick,held.proof[0],held.proof[1],held.kind,id,1)
			if not engine.intervals.has(id): engine.intervals[id] = []
			engine.intervals[id].append(engine.tick)
		else: release(engine, id, false)
	var slows := {}
	var strongest := {}
	for key in engine.statuses.keys():
		var state: Dictionary = engine.statuses[key]
		if state.end <= engine.tick or not engine.world.foes.has(state.target):
			engine.statuses.erase(key)
		elif state.kind == "slow":
			if engine.receipts and state.value>slows.get(state.target,0): strongest[state.target] = state.proof
			slows[state.target] = maxf(slows.get(state.target, 0.0), state.value)
	# Keep last tick's targets for one final reset even when a source retired.
	# This also covers release and cleansing between two movement steps.
	var affected: Dictionary = engine.controlled
	for id in slows: affected[id] = true
	for id in engine.holds: affected[id] = true
	engine.controlled = {}
	for id in affected:
		if not engine.world.foes.has(id): continue
		var f: Dictionary = engine.world.foes[id]
		var amount: float = slows.get(id, 0.0)
		var stunned: bool = engine.holds.has(id) and engine.holds[id].kind == "stun"
		if amount != f.slow or f.stagger != stunned: engine.world.control(id, amount, stunned)
		if amount > 0 or stunned: engine.controlled[id] = true
		if not stunned and not f.held:
			engine.stats.slow += amount
			if engine.receipts and amount>0:
				engine.receipts.paid(engine.tick,strongest[id][0],strongest[id][1],"slow",id,amount)

static func _clear_target(engine, id: int) -> void:
	for key in engine.statuses.keys():
		if key.z == -id: engine.statuses.erase(key)
	if engine.holds.has(id): release(engine, id, false)
	engine.intervals.erase(id)
	engine.immunity.erase(id)

static func _remove(engine, b: Dictionary, target: int, lost: bool) -> void:
	for key in engine.statuses.keys():
		var state: Dictionary = engine.statuses[key]
		if key.x != b.root or target and target != key.z or state.loss == "time": continue
		if state.loss == "source" and not lost: continue
		if not state.contributors.erase(b.id): continue
		if state.contributors.is_empty(): engine.statuses.erase(key)
		else: state.end = state.contributors.values().max()

static func leave(engine, b: Dictionary, target: int) -> void:
	_remove(engine, b, target, false)

static func lost(engine, b: Dictionary) -> void:
	_remove(engine, b, 0, true)
	if b.def.get("utility",{}).get("kind") in ["veil","lure"]:
		for id in engine.holds.keys():
			if engine.holds[id].kind in ["veil","lure"] and engine.holds[id].id==b.id: release(engine,id,false)

static func clear_root(engine, id: int) -> void:
	for key in engine.statuses.keys():
		if key.x == id: engine.statuses.erase(key)
	for h in engine.holds.keys():
		if engine.holds[h].root == id: release(engine, h, false)
