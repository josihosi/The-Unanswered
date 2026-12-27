extends RefCounted
## Generate separating encounters for state-dependent timing checks. This
## only chooses initial enemy layouts. The real selection, queue, lifetime,
## stack consumption and positive payoff decide whether a firing survives.
const Contract := preload("res://scripts/spells/SpellContract.gd")
const NEAR := 0
const HP := 1
const LARGE := 2
const SMALL := 3
const PRIORITY := {"strongest":HP,"largest":LARGE,"smallest":SMALL}

# A hit listener may test its subject without ever making a query of its
# own. Walk back through the producing packets to the selector of that hit.
static func _profiles(d: Dictionary, start: int, active: Dictionary, origins: Dictionary) -> Array:
	var profiles := []
	var seen := {}
	var todo := [start]
	while todo:
		var id: int = todo.pop_back()
		if seen.has(id) or not active.has(id): continue
		seen[id] = true
		var r: Dictionary = d.rules[id]
		var q: Dictionary = r.select
		if q.kind=="near" and q.body==0:
			var low := 0
			var high: int = q.radius
			var filter: String = r.get("condition","")
			if filter=="close": high = mini(high,128)
			if filter=="distant": low = 128
			for test in r.tests:
				if test.kind=="distance": high = mini(high,test.reach)
				if test.kind=="ordinary": filter = "ordinary"
			if high>low:
				var profile := {"lo":low,"hi":high,"order":PRIORITY.get(q.order,NEAR),
					"limit":q.limit,"filter":filter}
				if profile not in profiles: profiles.append(profile)
		elif r.source<0:
			todo.append_array(origins.get(-r.source,[]))
	return profiles

# Keep selector identity separate from multiplicity. Two rules using the
# same search can add different quantities at different times. Nor is a
# test on a delayed subject equivalent to spending on its later delivery.
static func _gates(d: Dictionary, slot: int) -> Array:
	var origins := {}
	var active := {}
	var gates := {}
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		if slot and r.get("branch",{}).get("slot",slot)!=slot: continue
		active[i] = true
		var writes := {}
		var tests := {}
		var spends := {}
		if r.select.kind=="stored": tests[r.select.channel] = 1
		for test in r.tests:
			if test.kind in ["mark","amount"]:
				tests[test.channel] = maxi(tests.get(test.channel,0),test.min)
		for a in r.actions:
			if a.kind in ["add","store"]:
				writes[a.channel] = writes.get(a.channel,0)+a.get("amount",1)
			if a.kind=="consume": spends[a.channel] = spends.get(a.channel,0)+a.amount
			if a.kind!="apply": continue
			if not origins.has(a.payload): origins[a.payload] = []
			origins[a.payload].append(i)
			for e in d.payloads[a.payload-1].effects:
				if e.kind=="mark": writes[e.channel] = writes.get(e.channel,0)+e.amount
				if e.kind=="consume": spends[e.channel] = spends.get(e.channel,0)+e.amount
		# A whole-spell check (slot zero) can include several mutually
		# exclusive modes. They never contribute to one another's victim.
		for channel in writes.keys()+tests.keys()+spends.keys():
			var key := Vector2i(r.get("branch",{}).get("slot",0),channel)
			if not gates.has(key): gates[key] = {"writers":{},"readers":{}}
			if writes.has(channel): gates[key].writers[i] = writes[channel]
			if tests.has(channel) or spends.has(channel):
				gates[key].readers[i] = Vector2i(tests.get(channel,0),spends.get(channel,0))
	var result := []
	var selectors := {}
	for key in gates:
		var channel: int = key.y
		var gate: Dictionary = gates[key]
		if not gate.writers or not gate.readers: continue
		var group := {"writers":[],"readers":[],"supply":gate.writers,"need":gate.readers,
			"selectors":selectors,"origins":origins,"active":active,"channel":channel,
			"shared":channel<=d.get("channels",[]).size() and d.channels[channel-1].scope!="victim"}
		for side in ["writers","readers"]:
			for id in gate[side]:
				if not selectors.has(id): selectors[id] = _profiles(d,id,active,origins)
				for profile in selectors[id]:
					if profile not in group[side]: group[side].append(profile)
		if group.writers or group.readers: result.append(group)
	return result

# The focus is the first foe. Each component gives the number of rivals
# ahead of it by distance, health, larger size and smaller size. Reuse the
# same rivals along independent axes. Only the two sizes need disjoint
# sets. A wider competing order may also need a rival outside this band.
static func _pack(lo: float, hi: float, ahead: Vector4i, inside: float, side: int, boss: bool, hurt: bool, beyond: Array) -> Dictionary:
	var mid := (lo+hi)*0.5
	var n := maxi(maxi(ahead[NEAR],ahead[HP]),ahead[LARGE]+ahead[SMALL])
	var points := [Vector2(side*(inside if inside else mid),0)]
	# Use the arena's own size classes. A smaller ordinary focal
	# foe can be outranked without turning all its rivals into bosses.
	var small := (ahead[LARGE]>0 or beyond.any(func(v):return v.x==LARGE)) and not boss \
		and ahead[SMALL]==0 and not beyond.any(func(v):return v.x==SMALL)
	var traits := [{"hp":2000.0,"boss":boss,"small":small,"hurt":hurt}]
	var total := n+beyond.size()
	for i in total:
		var extra: Vector2 = beyond[i-n] if i>=n else Vector2.ZERO
		var distance := extra.y if i>=n else lerpf(lo,hi,0.25 if i<ahead[NEAR] else 0.75)
		var angle := (i+1)*TAU/(total+1)
		points.append(Vector2.from_angle(angle)*distance)
		var larger := i<ahead[LARGE] or extra.x==LARGE
		var smaller := i>=ahead[LARGE] and i<ahead[LARGE]+ahead[SMALL] or extra.x==SMALL
		traits.append({"hp":3000.0 if i<ahead[HP] or extra.x==HP else 1000.0,"boss":larger and not small,
			"small":smaller or small and not larger,"hurt":false})
	return {"foes":points,"traits":traits}

static func populate(w, layout: Dictionary) -> void:
	for i in layout.foes.size():
		var pos: Vector2 = w.caster+layout.foes[i]
		if layout.has("traits"):
			var foe: Dictionary = layout.traits[i]
			w.add(i+1,pos,foe.hp,foe.boss)
			if foe.small: w.direct(i+1,"shrink",Vector2.ZERO)
			if foe.hurt: w.foes[i+1].max_hp += 1.0
		else: w.add(i+1,pos,1000.0)

static func _add(worlds: Dictionary, lo: int, hi: int, ahead := Vector4i.ZERO, inside := 0.0,
		side := 1, boss := false, hurt := false, beyond := []) -> void:
	var key := [lo,hi,ahead,inside,side,boss,hurt,beyond]
	if not worlds.has(key): worlds[key] = _pack(lo,hi,ahead,inside,side,boss,hurt,beyond)

# Competing searches may fill different ranges at the same time. If a
# narrow search cannot admit the kth rival, put it in the outermost band
# that *every* wider search requiring k rivals of that rank can still see.
# One reservation per rank and ordinal, independent of writer count.
static func _beyond(writers: Array, writer: Dictionary, reader: Dictionary, radii: Array, ahead: Vector4i) -> Array:
	return _outside(writers,[writer,reader],mini(writer.hi,reader.hi),radii,ahead)

static func _outside(writers: Array, required: Array, hi: int, radii: Array, ahead: Vector4i) -> Array:
	var reserved := {}
	for p in writers:
		if p in required or p.order==NEAR or p.hi<=hi or p.lo>=hi: continue
		for i in range(ahead[p.order],p.limit):
			var key := Vector2i(p.order,i)
			reserved[key] = mini(reserved.get(key,p.hi),p.hi)
	var result := []
	for key in reserved:
		var reach: int = reserved[key]
		if required.any(func(q):return q.order==key.x and q.hi>=reach and q.limit<=key.y+1): continue
		result.append(Vector2(key.x,(reach+radii[radii.find(reach)-1])*0.5))
	return result

static func _radii(profiles: Array) -> Array:
	var radii := [0]
	for p in profiles:
		for reach in [p.lo,p.hi]:
			if reach not in radii: radii.append(reach)
	radii.sort()
	return radii

static func _bands(group: Dictionary, worlds: Dictionary) -> Array:
	var radii := _radii(group.writers+group.readers)
	# Sample each open annulus both alone and across its inner edge.
	# A wide high-priority search can also bypass a foe that a *narrow*
	# search would select. Put its preferred rivals beyond that edge.
	for j in range(2,radii.size()): _add(worlds,radii[j-1],radii[j])
	for p in group.writers+group.readers:
		if p.hi==radii[1]: continue
		# Exactly this many rivals can fill the wide search while
		# leaving a place in another search with a larger limit.
		var rivals := Vector4i.ZERO
		rivals[HP if p.order==NEAR else p.order] = p.limit
		_add(worlds,radii[radii.find(p.hi)-1],p.hi,rivals,radii[1]*0.5)
	return radii

# Absolute ticks are comparable only on a common clock. Follow a hit
# listener to the packet that emitted it, including chained hits. Multiple
# producers, separate births and contact events stay possible. We never
# guess their order or simulate the queue with a second set of rules.
static func _clock(d: Dictionary, id: int, origins: Dictionary) -> Dictionary:
	var current := id
	var path := []
	while current not in path:
		path.append(current)
		var r: Dictionary = d.rules[current]
		if r.event=="timer":
			var first: int = r.at+r.delay
			var last: int = first+(r.repeat-1)*r.gap
			var check := last
			var count: int = r.repeat
			for i in range(path.size()-2,-1,-1):
				var child: Dictionary = d.rules[path[i]]
				check = last
				last += child.delay+(child.repeat-1)*child.gap
				first += child.delay
				if child.select.kind!="subject": check = last
				# A hit can be emitted for each of several targets.
				count = child.quota
			return {"source":r.source,"first":first,"last":last,"check":check,
				"count":mini(count,d.rules[id].quota),"gap":r.gap if id==current else 0}
		if r.event!="hit" or r.source>=0: break
		var parents: Array = origins.get(-r.source,[])
		if parents.size()!=1: break
		current = parents[0]
	return {}

static func _same_birth(d: Dictionary, source: int) -> bool:
	if source==0: return true
	if source<0 or not d.get("copy",{}).is_empty(): return false
	var seen := false
	for r in d.rules:
		for a in r.actions:
			if a.kind not in ["create","convert","link"] or a.body!=source: continue
			if seen or r.event!="cast" or r.source!=0 or r.quota!=1 or a.get("count",1)!=1: return false
			seen = true
	return seen

# An upper bound used only to discard impossible prefixes. A delayed hit
# on its subject must pass tests when the hit occurs AND at delivery. A
# fresh area search or a spend needs its recipients at delivery. Leave
# ties, expiration, policy, caps and prior spends to the actual fight.
static func _available(clock: Dictionary, at: int) -> int:
	if at<clock.first: return 0
	if not clock.gap: return clock.count
	return mini(clock.count,1+floori((at-clock.first)/float(clock.gap)))

static func _supply(d: Dictionary, group: Dictionary, id: int) -> Dictionary:
	var read := _clock(d,id,group.origins)
	var dated := not read.is_empty() and _same_birth(d,read.source)
	var weights := {}
	var unknown := Vector2i.ZERO
	for writer in group.supply:
		var r: Dictionary = d.rules[writer]
		var n := Vector2i.ONE*int(r.quota)
		var time := _clock(d,writer,group.origins)
		if dated and not time.is_empty() and time.source==read.source:
			n = Vector2i(_available(time,read.check),_available(time,read.last))
		if not n.y: continue
		n *= int(group.supply[writer])
		# Non-spatial inputs may still help a qualifying recipient.
		if group.shared: unknown += Vector2i.ONE*int(r.quota)*int(group.supply[writer])
		elif not group.selectors[writer]: unknown += n
		for p in group.selectors[writer]:
			weights[p] = weights.get(p,Vector2i.ZERO)+n
	return {"weights":weights,"unknown":unknown}

# For one focal foe, each selected search gives an upper bound on
# outranking rivals, each evaded search a lower bound. Put the foe just
# inside the narrowest required reach. Every still narrower excluded
# search misses it. A closer rival necessarily precedes it in at least
# one of the two size orders. All other ranks can be assigned independently.
static func _reservation(required: Array, denied: Array, radii: Array) -> Dictionary:
	var hi: int = radii.back()
	var low := 0
	var needs := {}
	for p in required:
		hi = mini(hi,p.hi)
		low = maxi(low,p.lo)
		needs[p.filter] = true
	if hi<=low: return {}
	var demand := Vector4i.ZERO
	var competitors := []
	var peak := 0
	for p in denied:
		if p.hi<hi or p.lo>=hi: continue
		if p.filter in ["ahead","behind","ordinary","boss","wounded"] and not needs.has(p.filter): continue
		competitors.append(p)
		demand[p.order] = maxi(demand[p.order],p.limit)
		peak = maxi(peak,p.limit)
	var room := Vector4i.ONE*peak
	for p in required:
		room[p.order] = mini(room[p.order],p.limit-1)
		for q in competitors:
			# A larger disc inherits the smaller disc's rivals. Every
			# nearest search inherits *all* the closer rivals.
			if q.order==p.order and p.limit<=q.limit and (p.order==NEAR or p.hi>=q.hi): return {}
	if demand[NEAR]>room[LARGE]+room[SMALL]: return {}
	var ahead := demand
	for rank in [HP,LARGE,SMALL]: ahead[rank] = mini(room[rank],ahead[rank])
	for rank in [SMALL,LARGE]:
		var left := ahead[NEAR]-ahead[LARGE]-ahead[SMALL]
		if left>0: ahead[rank] += mini(room[rank]-ahead[rank],left)
	var outer := _outside(competitors,required,hi,radii,ahead)
	var side := -1 if needs.has("behind") or not needs.has("ahead") and denied.any(func(p):return p.filter=="ahead") else 1
	var boss := needs.has("boss") or not needs.has("ordinary") and denied.any(func(p):return p.filter=="ordinary")
	return {"lo":radii[radii.find(hi)-1],"hi":hi,"ahead":ahead,"side":side,"boss":boss,
		"hurt":needs.has("wounded"),"outer":outer}

static func _step(state: Dictionary) -> bool:
	state.steps += 1
	if state.steps>Contract.ROOT.pairs*Contract.LIMITS.rules or \
			(state.steps%32==1 and state.token!=null and state.token.requested()):
		state.complete = false
	return state.complete

# One rank decision per search, even if it contributes to several tests.
# Each row has its own surplus at the qualifying event and at delivery.
# Excluding a search must leave enough for EVERY row on that same foe.
static func _overlap(state: Dictionary, radii: Array, weights: Dictionary, profiles: Array,
		surplus: Array, yes: Array, no: Array, index: int) -> void:
	if not state.complete or not _step(state): return
	var plan := _reservation(yes,no,radii)
	if plan.is_empty(): return
	if index==profiles.size():
		var before: int = state.worlds.size()
		_add(state.worlds,plan.lo,plan.hi,plan.ahead,0.0,plan.side,plan.boss,plan.hurt,plan.outer)
		state.added += state.worlds.size()-before
		if state.added>Contract.ROOT.pairs: state.complete = false
		return
	var q: Dictionary = profiles[index]
	if q not in yes:
		var remaining := surplus.duplicate()
		for i in weights[q]:
			remaining[i] -= weights[q][i]
			if remaining[i].x<0 or remaining[i].y<0:
				remaining.clear()
				break
		if remaining: _overlap(state,radii,weights,profiles,remaining,yes,no+[q],index+1)
	_overlap(state,radii,weights,profiles,surplus,yes+[q],no,index+1)

static func _requirement(d: Dictionary, group: Dictionary, id: int) -> Dictionary:
	var row := _supply(d,group,id)
	row.need = group.need[id]
	row.channel = group.channel
	return row

static func _search(state: Dictionary, rows: Array, readers: Array, bands := []) -> void:
	var weights := {}
	var surplus := []
	for i in rows.size():
		var row: Dictionary = rows[i]
		var spare: Vector2i = row.unknown-row.need
		for p in row.weights:
			if not weights.has(p): weights[p] = {}
			weights[p][i] = row.weights[p]
			spare += row.weights[p]
		if spare.x<0 or spare.y<0: return
		surplus.append(spare)
	var profiles := weights.keys()
	for reader in readers:
		var radii: Array = bands if bands else _radii(profiles+[reader])
		_overlap(state,radii,weights,profiles,surplus,[reader],[],0)
		if not state.complete: return

static func _contributions(state: Dictionary, d: Dictionary, group: Dictionary, radii: Array) -> void:
	if group.writers.size()<2: return
	for id in group.need:
		var need: Vector2i = group.need[id]
		# Safe only for the separate, one-channel comparisons. The
		# conjunction below always keeps even a single one-dose source.
		if group.writers.size()==2 and need.x==1 and need.y==0: continue
		_search(state,[_requirement(d,group,id)],group.selectors[id],radii)
		if not state.complete: return

# Follow only listeners that keep the paid hit's subject. A new area
# search chooses its own victim. Separate producers are alternatives, so
# never require two sibling hits to have happened to the same enemy.
static func _subject(state: Dictionary, d: Dictionary, context: Dictionary, by_reader: Dictionary,
		id: int, path: Array, rows: Array) -> void:
	if not _step(state): return
	if id in path:
		state.complete = false
		return
	var combined: Array = rows+by_reader.get(id,[])
	var r: Dictionary = d.rules[id]
	if r.event=="hit" and r.select.kind=="subject" and context.origins.has(-r.source):
		for parent in context.origins[-r.source]:
			_subject(state,d,context,by_reader,parent,path+[id],combined)
			if not state.complete: return
		return
	if not combined.any(func(row): return row.channel!=combined[0].channel): return
	var readers := _profiles(d,id,context.active,context.origins)
	if not readers:
		# A simultaneous victim requirement with no attributable ranked
		# origin cannot be certified by the independent single searches.
		state.complete = false
		return
	_search(state,combined,readers)

static func _compound(state: Dictionary, d: Dictionary, groups: Array) -> void:
	var victim := groups.filter(func(group): return not group.shared)
	if victim.size()<2: return
	var by_reader := {}
	for group in victim:
		for id in group.need:
			if not by_reader.has(id): by_reader[id] = []
			by_reader[id].append(_requirement(d,group,id))
	for id in by_reader:
		_subject(state,d,victim[0],by_reader,id,[],[])
		if not state.complete: return

# Use the existing per-root pair allowance for extra distinct worlds,
# with at most one rule-depth of search per allowance unit. A highly
# entangled clock is not offered on the strength of a partial proof.
# This guard never applies to an ordinary ungated attack.
static func encounters(d: Dictionary, slot: int, token = null) -> Dictionary:
	var worlds := {}
	var state := {"complete":true,"worlds":worlds,"steps":0,"added":0,"token":token}
	var groups := _gates(d,slot)
	_compound(state,d,groups)
	if not state.complete: return {"complete":false,"layouts":[]}
	for group in groups:
		var radii := _bands(group,worlds)
		_contributions(state,d,group,radii)
		if not state.complete: return {"complete":false,"layouts":[]}
		var orders := {}
		var filters := {}
		for p in group.writers+group.readers:
			orders[p.order] = true
			if p.filter in ["ahead","behind","boss","ordinary","wounded"]: filters[p.filter] = true
		if orders.size()==1 and not filters: continue
		# One joint rank requirement per actual writer/reader edge.
		# Saturate competing orders while leaving the focus selectable
		# by both endpoints. No product of rank permutations, distances,
		# population sizes and timers. Replay decides ties and delays.
		var writers: Array = group.writers if group.writers else group.readers
		var readers: Array = group.readers if group.readers else group.writers
		for writer in writers:
			for reader in readers:
				var hi := mini(writer.hi,reader.hi)
				if hi<=maxi(writer.lo,reader.lo): continue
				var lo: int = radii[radii.find(hi)-1]
				var ahead := Vector4i.ZERO
				for p in writers:
					if p!=writer and p.hi>=hi and p.lo<hi: ahead[p.order] = maxi(ahead[p.order],p.limit)
				var room := Vector4i.ONE*ahead[NEAR]
				for p in [writer,reader]:
					ahead[p.order] = mini(ahead[p.order],p.limit-1)
					room[p.order] = mini(room[p.order],p.limit-1)
				# Equal sizes break ties by distance. Split the closer
				# rivals on either side of the focal size, respecting
				# both the largest and the smallest requested ranks.
				for rank in [SMALL,LARGE]:
					var left := ahead[NEAR]-ahead[LARGE]-ahead[SMALL]
					if left>0: ahead[rank] += clampi(room[rank]-ahead[rank],0,left)
				var needs := [writer.filter,reader.filter]
				var side := -1 if "behind" in needs or filters.has("ahead") and "ahead" not in needs else 1
				var boss := "boss" in needs or filters.has("ordinary") and "ordinary" not in needs
				var outside := _beyond(writers,writer,reader,radii,ahead)
				_add(worlds,lo,hi,ahead,0.0,side,boss,"wounded" in needs,outside)
	return {"complete":true,"layouts":worlds.values()}

static func layouts(d: Dictionary, slot: int) -> Array:
	return encounters(d,slot).layouts
