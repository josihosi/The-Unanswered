extends RefCounted
## Selection needs an attributed marginal benefit. The two combat reports
## share opponents, trailing time and rolls, even for a random spell.
const Edits := preload("res://scripts/spells/UpgradeEdits.gd")
const Trace := preload("res://scripts/spells/UpgradeTrace.gd")
const Witness := preload("res://scripts/spells/UpgradeWitness.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")

static func _more(a: Dictionary, b: Dictionary, group: String, id: int, kinds := []) -> bool:
	var row: Dictionary = b[group].get(id,{})
	for kind in row:
		if kinds and kind not in kinds: continue
		if row[kind]>a[group].get(id,{}).get(kind,0.0)+0.01: return true
	return false

static func _sooner(a: Dictionary, b: Dictionary, group: String, id: int) -> bool:
	for key in b.first:
		var column := 0 if group=="rules" else 1
		if int(key.get_slice("/",column))!=id or not a.first.has(key): continue
		for paid in b.first[key]:
			if b.first[key][paid]<a.first[key].get(paid,-1): return true
	return false

static func _additional(a: Dictionary,b: Dictionary,group: String,id: int,step := 0) -> bool:
	var found: int = b[group].get(id,0)
	return found>=step and found>a[group].get(id,0)

static func _reader(r: Dictionary,channel: int,d: Dictionary) -> bool:
	if r.tests.any(func(v):return v.get("channel",0)==channel): return true
	for op in r.actions:
		if op.kind!="apply": continue
		for e in d.payloads[op.payload-1].effects:
			if e.kind=="consume" and e.channel==channel: return true
	return false

static func _pays(a: Dictionary,b: Dictionary,d: Dictionary,field: String,id: int,step: int) -> bool:
	var group := Edits.part(field)
	var more := _more(a,b,group,id)
	match field:
		"pulse": return _additional(a,b,"ordinal",id,step) and more
		"targets": return _additional(a,b,"distinct",id,step) and more
		"contacts","intercept": return _additional(a,b,"peak",id,step) and more
		"legs","sweep":
			for i in d.rules.size():
				var r: Dictionary = d.rules[i]
				if r.source==id and r.event=="contact" and _additional(a,b,"peak",i+1,r.each) and _more(a,b,"rules",i+1):
					return true
			return false
		"burn_ticks":
			if not _additional(a,b,"doses",id,step) or not _more(a,b,group,id,["burn"]): return false
			# An unconditional per-tick attack must benefit too. Don't
			# advertise an extra arc when its source is already gone.
			for i in d.rules.size():
				var r: Dictionary = d.rules[i]
				if r.event!="tick" or r.source!=-id: continue
				if r.actions.any(func(op):return op.kind in ["apply","create","convert"]) and not _more(a,b,"rules",i+1):
					return false
			return true
		"streak","marks":
			var packet: Dictionary = d.payloads[id-1]
			var channel: int = Graph.named(packet.effects,"mark" if field=="marks" else "streak").channel
			for i in d.rules.size():
				var r: Dictionary = d.rules[i]
				if r.source==-id and r.event=="threshold" or _reader(r,channel,d):
					if _more(a,b,"rules",i+1) or _sooner(a,b,"rules",i+1): return true
			return false
		"ward": return _more(a,b,group,id,["absorb","absorb_helper"])
		"recovery": return _more(a,b,group,id,["recovery","recovery_helper"])
		"capacity": return _more(a,b,group,id,["retrieve","lure","veil"])
		"travel": return _more(a,b,group,id,["dash","glide","grapple","steer","evade","recoil","backtrack"])
		"catch_limit": return _more(a,b,group,id,["catch"])
		"burn","heal","damage","pull","push","slow": return _more(a,b,group,id,[field])
		"slow_time": return _more(a,b,group,id,["slow"])
		"hop": return Trace.faster(a,b,id)
		"windup","gap","rehit","threshold","speed_up","seek_turn","angular","wall_gain":
			return more or _sooner(a,b,group,id)
		"relay": return _additional(a,b,"depth",id,step) and Trace.faster(a,b,id)
		"trips":
			var body: int = d.rules[id-1].source
			return _additional(a,b,"departures",body,step) and _more(a,b,"bodies",body)
		"radius": return more or _additional(a,b,"transfers",id)
		"span":
			if more or _additional(a,b,"transfers",id): return true
			# A longer tether may keep a path between two opponents.
			# The payment belongs to the connected-recipient listener.
			var group_id: int = d.bodies[id-1].group
			for i in d.rules.size():
				var r: Dictionary = d.rules[i]
				if r.select.kind=="connected" and r.select.group==group_id and _more(a,b,"rules",i+1): return true
			return false
	if field in Edits.DURATIONS: return _more(a,b,group,id,[field])
	return more

static func safe(base: Dictionary, result: Dictionary) -> bool:
	if not result.ok or result.casts==0 or not base.ok: return false
	if base.horizon!=result.horizon or base.rolls!=result.rolls: return false
	if base.has("sustained"):
		if not result.has("cadence_check") or result.cadence_check.first_deficit>=0: return false
		if result.healing<base.healing or result.recovery_time<base.recovery_time: return false
	return true

static func gain(before: Compiler.Compiled, after: Compiler.Compiled, change: Dictionary,
		pair: Dictionary, balance: Balance) -> bool:
	var base: Dictionary = pair.base
	var result: Dictionary = pair.result
	if not safe(base,result): return false
	var a: Dictionary = base.paid
	var b: Dictionary = result.paid
	var f: String = change.field
	if f=="cadence":
		if result.casts<=1: return false
		if base.has("sustained"):
			return result.cadence_check.first_advance>=0 or result.healing>base.healing or result.recovery_time>base.recovery_time
		# A manual cast may still be fired at every old instant. A
		# forced launch may not erase an existing payment. Lower yield
		# on immediate invocation ranks behind other options in Draft.
		return not b.operations.is_empty() and (before.data.trigger=="invoke" or Trace.preserved(a,b))
	var timing := f in Edits.CLOCK
	if not Trace.preserved(a,b,timing): return false
	if timing and not _keeps_schedule(before,after,change,balance): return false
	if f in ["damage","burn","burn_ticks"] and result.damage<base.damage: return false
	if f in ["pull","push"] and result.displacement<=base.displacement: return false
	if f in ["slow","slow_time"] and result.slow<=base.slow: return false
	var ids := Edits.homologs(after.data.source,f,change.id)
	var step := Edits.value(after.data,change)
	for id in ids:
		if _pays(a,b,after.data.effective,f,id,step): return true
	# The two normal enemy packs can leave an entire wall or the edge of
	# a search untested. Check that very boundary with the real runtime.
	if f not in ["wall_gain","wall_legs","burst","acquire","radius","reach","orbit","seek_range","width","outer","proximity","utility_range","span","legs","sweep","targets",
			"catch_limit","intercept","ward","life","capacity","vitality","outbound","threshold"]:
		return false
	return _boundary(before,after,change,ids,balance)

# Keep the original single foe and trio. Also fill each distinct group
# selected by the spell. A narrow mark can otherwise cover the whole
# witness, masking the disappearance of the final target of a wider attack.
# A near/connected selector is validated at 1..8. "other" may exclude its
# triggering subject, so leave space for that subject as well.
static func _packs(d: Dictionary) -> Array:
	var packs := [[Vector2(100,0)],[Vector2(100,0),Vector2(100,36),Vector2(100,-36)]]
	var widths := {}
	var reach := INF
	for r in d.rules:
		var q: Dictionary = r.select
		if q.kind=="near" and q.body==0:
			reach = minf(reach,q.radius)
			var size: int = q.limit+int(q.order in ["other","unvisited"])
			widths[size] = true
		elif q.kind=="connected": widths[q.limit+1] = true
		elif q.kind=="endpoints": widths[2] = true
	for packet in d.payloads:
		if packet.share>0: widths[packet.neighbors+1] = true
	for size in widths:
		var pack := []
		for i in size:
			var lane := ceili(i/2.0)*(1 if i%2==1 else -1)
			pack.append(Vector2(100,36*lane))
		# Pull a close-range witness inside the smaller selector. Do
		# not replace the original layouts or collapse enemies to one point.
		var distance: float = pack.back().length()
		if reach<distance:
			for i in size: pack[i] *= (reach-1)/distance
		elif size in [1,3]: continue
		packs.append(pack)
	return packs

# The moving trials can leave a legal firing unobserved. Isolate the
# clock on a durable target, with and without neighbors. Use the real
# queue, including ties, expiry and delayed descendants. This check can
# veto a loss. It cannot create proof of a gain.
static func _keeps_schedule(before: Compiler.Compiled, after: Compiler.Compiled, change: Dictionary, balance: Balance) -> bool:
	var s := before.data
	if not s.effective.rules.any(func(r):return r.event=="timer" or r.repeat>1): return true
	var slot: int = Edits.binding(s,change).slot
	var mode: String = s.choice.get("mode","")
	# A conditional tap may pay only on a later launch. Cover the joint
	# period of the counter and branch rather than pooling successive casts.
	var casts := Balance._cast_period(s)
	var draw: int = Balance.SEEDS[0]
	if mode=="seeded":
		# Probe the edited branch under a real run seed. The comparison
		# uses the pre-edit draw key on both sides, like the moving trials.
		for n in 64:
			if Runtime.Choices.slot(s.choice,n,s.draw_key,0,1)==slot:
				draw = n
				break
	var layout := {"center":Balance.ORIGIN,"focus":Vector2(100,0),"foes":[Vector2(100,0)],
		"slot":slot,"dodge":false,"kind":"","shots":[],"late":-1,"capacity":0,
		"seed":draw,"casts":maxi(casts,1)}
	var last := maxi(s.bounds.last,after.data.bounds.last)
	var aligned := Balance._with_draw(after,s.draw_key)
	for pack in _packs(s.effective):
		layout.foes = pack
		if not _retained(before,aligned,layout,last,balance): return false
	var cases := Witness.encounters(s.effective,slot,balance.token)
	if not cases.complete: return false
	for world in cases.layouts:
		if not _retained(before,aligned,layout.merged(world,true),last,balance): return false
	return true

static func _retained(before: Compiler.Compiled, after: Compiler.Compiled, layout: Dictionary, last: int, balance: Balance) -> bool:
	var a := _play(before,layout,last,balance)
	if not a: return false
	if a.firings.is_empty(): return true
	var b := _play(after,layout,last,balance)
	return not b.is_empty() and Trace.preserves_firings(a,b)

static func _layout(s: Dictionary,change: Dictionary,step: int) -> Dictionary:
	var center := Runtime.World.ARENA.get_center()
	var role := Edits.binding(s,change)
	var b: Dictionary = s.effective.bodies[role.body-1] if role.body>0 else {}
	var band := 0.5*(Edits.value(s,change)+step)
	var u: Dictionary = b.get("utility",{})
	var foes := []
	var dodge := false
	var shots := []
	var late := -1
	var catcher := {}
	if role.body>0:
		for r in s.effective.rules:
			if r.source==role.body and r.event=="catch":
				catcher = r
				break
	match change.field:
		"catch_limit","intercept","ward","life","capacity","vitality":
			foes = [Vector2(160,0)]
			if change.field=="life":
				if u.get("kind","") not in ["barrier","refill_barrier"]: return {}
				late = b.life+1
			elif change.field=="ward":
				if u.kind=="guard_helper": return {}
				late = 3
			elif change.field=="capacity":
				if u.kind not in ["retrieve","refill_barrier"]: return {}
			else:
				for i in (step if change.field=="intercept" else 1):
					shots.append({"at":4+6*i,"y":0.0,"loss":step if change.field=="catch_limit" else 8})
		"threshold":
			# Hold the number of incoming hits just below the previous
			# arming cost. Require a real payment after the last one.
			if catcher.is_empty() or step>catcher.each: return {}
			var loss: int = mini(8,Graph.named(catcher.tests,"shot").max_hp)
			foes = [Vector2(180,0)]
			for i in step: shots.append({"at":4+i*6,"y":0.0,"loss":loss})
		"outbound":
			var x: float = band*b.path.speed/60.0+b.shape.get("radius",0)+16
			if not Runtime.World.ARENA.grow(-16).has_point(center+Vector2(x,0)): return {}
			foes = [Vector2(x,0)]
		"seek_range":
			# A foe on the firing line would be hit even without a lock.
			# Put the target to one side of a fixed horizontal aim.
			var at := Vector2(0,band)
			if not Runtime.World.ARENA.grow(-16).has_point(center+at):
				center.y = Runtime.World.ARENA.position.y+64
			if not Runtime.World.ARENA.grow(-16).has_point(center+at): return {}
			foes = [at]
		"wall_gain","wall_legs":
			# Shoot towards the near wall, let the initial target dodge,
			# and put a second target just inside the new return range.
			var v: float = b.path.speed/60.0
			var edge := minf(72.0,0.24*b.life*v)
			if edge<42: return {}
			center.x = Runtime.World.ARENA.end.x-b.shape.radius-edge
			var gain: float = band if change.field=="wall_gain" else b.walls.gain
			var distance: float = (b.life-ceili(edge/v))*minf(15.0,v*(1+gain/100.0))
			var rear: float = edge-distance-b.shape.radius-16.0
			if rear>=-edge or not Runtime.World.ARENA.grow(-16).has_point(center+Vector2(rear,0)): return {}
			foes = [Vector2(edge-16,0),Vector2(rear,0)]
			dodge = true
		"burst": foes = [Vector2(84,0),Vector2(84,band)]
		"radius","width":
			if not catcher.is_empty() and b.get("axis_site","")=="between_hero_and_nearest":
				# One hostile shot passes at the midpoint between the old
				# and new contact edges, then continues toward the owner.
				foes = [Vector2(180,0)]
				shots.append({"at":4,"y":band+8,"loss":mini(12,Graph.named(catcher.tests,"shot").max_hp)})
			var reach := band+16.0
			if b.get("path",{}).get("kind")=="orbit": reach += b.path.radius
			if not shots.is_empty(): pass
			elif b.kind=="shot":
				foes = [Vector2(84,0),Vector2(120,reach)]
				dodge = true
			else: foes = [Vector2(reach,0)]
		"orbit": foes = [Vector2(band+b.shape.get("radius",0)+16,0)]
		"reach": foes = [Vector2(band+19,0)]
		"outer": foes = [Vector2(band+b.shape.width+16,0)]
		"legs","sweep","targets":
			var count := step
			if change.field=="sweep":
				# Step is an angle, not a victim count. Size the flank by
				# the funded contact budget of the actual blade.
				count = 0
				for r in s.effective.rules:
					if r.source==role.body and r.event=="contact":
						count = maxi(count,r.each+1)
				if not count or count>32: return {}
			var arc := deg_to_rad(band if change.field=="sweep" else 120.0)
			for i in count:
				foes.append(Vector2.from_angle(arc*(float(i)/maxi(1,count-1)-0.5))*84)
		_: foes = [Vector2(band,0)]
	return {"center":center,"foes":foes,"focus":Vector2(180,0) if change.field=="seek_range" else foes[0],"dodge":dodge,"slot":role.slot,"kind":u.get("kind",""),
		"shots":shots,"late":late,"capacity":step if change.field=="capacity" else 0}

static func _play(spell: Compiler.Compiled, layout: Dictionary, last: int, balance: Balance) -> Dictionary:
	var w := Runtime.World.new()
	w.run_seed = layout.get("seed",Balance.SEEDS[0])
	w.caster = layout.center
	w.hp = 20
	w.focus = w.caster+layout.focus
	Witness.populate(w,layout)
	if layout.capacity:
		for i in layout.capacity: w.materials[i+1] = w.caster+Vector2(24,-24+16*i)
	elif layout.kind in ["retrieve","refill_barrier"]: w.materials[1] = w.focus
	var rt := Runtime.new(spell,w)
	rt.receipts = Trace.new()
	rt.receipts.begin(layout.has("casts"))
	if layout.slot and spell.data.choice.get("mode")=="manual": rt.manual = layout.slot
	var shots := []
	var launches: int = layout.get("casts",1)
	var duration: int = last+2+(launches-1)*spell.data.cooldown
	for i in duration:
		if i%32==0 and balance.token.requested(): break
		w.before = w.caster
		if layout.dodge and i>0 and w.foes.has(1): w.foes[1].pos = w.focus+Vector2(0,minf(80,i*5.0))
		if rt.stats.casts>=launches: rt.ready_at = duration+1
		for spec in layout.shots:
			if spec.at!=i: continue
			var shot := Balance.Volley.new()
			shot.serial = 1000+i
			shot.damage = spec.loss
			shot.after = layout.center+Vector2(180,spec.y)
			shot.velocity = Vector2(-10,0)
			shots.append(shot)
		for projectile in shots:
			projectile.before = projectile.after
			projectile.after += projectile.velocity
		var fire: bool = i==0 or (launches>1 and i%spell.data.cooldown==0 and rt.stats.casts<launches)
		if fire and layout.has("casts") and spell.data.trigger=="weapon_hit":
			rt.weapon_hit({"credit":"gun","accepted":true,"applied":1,"serial":1,"source":1})
		rt.step(fire,fire and spell.data.trigger=="hurt",shots)
		if i==layout.late or layout.kind=="refill_barrier" and i%8==3: rt.absorb(16)
		if shots: shots = shots.filter(func(p):return not p.done and p.after.x>layout.center.x-72)
		if rt.stopped: break
	var ok := not rt.stopped and not balance.token.requested()
	var paid: Dictionary = rt.receipts.totals
	rt.stop()
	return paid if ok else {}

static func _boundary(before: Compiler.Compiled, after: Compiler.Compiled, change: Dictionary, ids: Array, balance: Balance) -> bool:
	var step := Edits.value(after.data,change)
	var layout := _layout(before.data,change,step)
	if layout.is_empty(): return false
	var last := maxi(before.data.bounds.last,after.data.bounds.last)
	var a := _play(before,layout,last,balance)
	if a.is_empty(): return false
	var b := _play(Balance._with_draw(after,before.data.draw_key),layout,last,balance)
	if b.is_empty() or not Trace.preserved(a,b,change.field in Edits.CLOCK): return false
	for id in ids:
		if _pays(a,b,after.data.effective,change.field,id,step): return true
	return false
