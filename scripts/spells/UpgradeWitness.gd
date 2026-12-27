extends RefCounted
## Generate separating encounters for state-dependent timing checks. This
## only chooses initial enemy layouts. The real selection, queue, lifetime,
## stack consumption and positive payoff decide whether a firing survives.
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

# Only selectors on the same state dependency can create a false
# equivalence here. Unconditional clocks keep their usual packs.
static func _gates(d: Dictionary, slot: int) -> Array:
	var origins := {}
	var active := {}
	var gates := {}
	for i in d.rules.size():
		var r: Dictionary = d.rules[i]
		if slot and r.get("branch",{}).get("slot",slot)!=slot: continue
		active[i] = true
		var writes := []
		var reads := []
		if r.select.kind=="stored": reads.append(r.select.channel)
		for test in r.tests:
			if test.kind in ["mark","amount"]: reads.append(test.channel)
		for a in r.actions:
			if a.kind in ["add","store"]: writes.append(a.channel)
			if a.kind=="consume": reads.append(a.channel)
			if a.kind!="apply": continue
			if not origins.has(a.payload): origins[a.payload] = []
			origins[a.payload].append(i)
			for e in d.payloads[a.payload-1].effects:
				if e.kind=="mark": writes.append(e.channel)
				if e.kind=="consume": reads.append(e.channel)
		for channel in writes+reads:
			if not gates.has(channel): gates[channel] = {"writers":{},"readers":{}}
			if channel in writes: gates[channel].writers[i] = true
			if channel in reads: gates[channel].readers[i] = true
	var result := []
	for gate in gates.values():
		if not gate.writers or not gate.readers: continue
		var group := {"writers":[],"readers":[]}
		for side in group:
			for id in gate[side]:
				for profile in _profiles(d,id,active,origins):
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
	var reserved := {}
	var hi := mini(writer.hi,reader.hi)
	for p in writers:
		if p==writer or p.order==NEAR or p.hi<=hi or p.lo>=hi: continue
		for i in range(ahead[p.order],p.limit):
			var key := Vector2i(p.order,i)
			reserved[key] = mini(reserved.get(key,p.hi),p.hi)
	var result := []
	for key in reserved:
		var reach: int = reserved[key]
		if [writer,reader].any(func(q):return q.order==key.x and q.hi>=reach and q.limit<=key.y+1): continue
		result.append(Vector2(key.x,(reach+radii[radii.find(reach)-1])*0.5))
	return result

static func _bands(group: Dictionary, worlds: Dictionary) -> Array:
	var radii := [0]
	for p in group.writers+group.readers:
		for reach in [p.lo,p.hi]:
			if reach not in radii: radii.append(reach)
	radii.sort()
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

static func layouts(d: Dictionary, slot: int) -> Array:
	var worlds := {}
	for group in _gates(d,slot):
		var radii := _bands(group,worlds)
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
	return worlds.values()
