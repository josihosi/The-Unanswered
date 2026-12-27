extends RefCounted
## Economic reachability over the acyclic graph already unrolled by the
## horizon check. The runtime still reserves and enforces its original
## (larger) quotas. There is no probability or average-hit discount here.
const C := preload("res://scripts/spells/SpellContract.gd")
const Graph := preload("res://scripts/spells/SpellGraph.gd")
const ORDERS := ["strongest","weakest","largest","smallest"]
const SENSORS := ["contact","enter","stay","exit","cross","coverage"]
const STRIDE := 100 # > maximum rule count
var parents := {}
var _memo := {}
var _has_receipts := false
var _emitters := {}
# Unclipped demand per actor and reachable rule executions at the
# authored 'each' before global clipping. Used by linked upgrades too.
var receipt_limits := {}
# Only this subset of launches has a ranked *angle*. A rank-based
# position or unused selector does not turn every tangent into ranked aim.
var _directions := {}
var _d: Dictionary
var _moved_frames := {}
# A window is (maximum distinct recipients, maximum time between
# payments to one of them), local to a rule and unrolled generation.
# Unknown ancestry starts a new group, never a speculative discount.
var _windows := {}
var _individual := {}
var _cadence := {}
var _sources := {}
var _locked := {}
var _streams := {}
var _descendants := {}
var _paid := {}
var _paid_paths := {}
var _spends := {}
var _supply := {}
var _sensor_receipts := {}
var _slots := {}
const RANK := 1
const LONG := 2

func edge(token: int, trail: Array) -> void:
	if not parents.has(token): parents[token] = {}
	# Two routes may visit the same producer at different times. Charge its
	# actions once per generation, not once per route through the checker.
	if not trail.is_empty():
		var previous: int = trail.back()
		parents[token][previous] = true
		if not _descendants.has(previous): _descendants[previous] = {}
		_descendants[previous][token] = true

# A handle is a saved acquisition, not a free new selection. Flags are
# properties of a particular read, never a global property of a body or
# channel. Reads occur before commits within the same action tuple.
func _selection(id: int) -> int:
	var q: Dictionary = _d.rules[id-1].select
	if q.kind=="stored": return _slots.get(Vector2i(id,q.channel),0)
	var flags := LONG if q.get("radius",0)>300 else 0
	if q.kind=="near" and q.body==0 and q.order in ORDERS: flags |= RANK
	return flags

func _ref_flags(id: int, ref: String) -> int:
	if ref=="target": return _selection(id)
	if ref.begins_with("slot"): return _slots.get(Vector2i(id,int(ref.right(1))),0)
	return 0

static func _immediate(r: Dictionary) -> bool:
	return r.source==0 and r.event=="cast" and not r.delay and r.repeat==1

# A later unconditional read of the same area always replaces a live
# earlier handle. A guarded/narrower write may miss, so retain both origins.
static func _covers(now: Dictionary, old: Dictionary) -> bool:
	if now.has("condition") or not now.tests.is_empty() or now.actions.size()!=1: return false
	var q: Dictionary = now.select
	if q.kind=="owner": return true
	return q.kind=="near" and old.select.kind=="near" and q.body==0 and old.select.body==0 and \
		q.radius>=old.select.radius and q.order in ORDERS+["nearest"]

func _stored_acquisitions() -> void:
	var writers := {}
	var reads := {}
	for i in _d.rules.size():
		var r: Dictionary = _d.rules[i]
		if r.select.kind=="stored": reads[Vector2i(i+1,r.select.channel)] = []
		for a in r.actions:
			if a.kind=="store":
				if not writers.has(a.channel): writers[a.channel] = {}
				writers[a.channel][i+1] = a.ref
			for field in ["at","ref","a","b"]:
				var ref: String = a.get(field,"")
				if ref.begins_with("slot"): reads[Vector2i(i+1,int(ref.right(1)))] = []
	for key in reads:
		if key.y>_d.channels.size(): continue
		var r: Dictionary = _d.rules[key.x-1]
		var scope: String = _d.channels[key.y-1].scope
		for id in writers.get(key.y,{}):
			var w: Dictionary = _d.rules[id-1]
			if r.get("branch",{}).get("slot")!=w.get("branch",{}).get("slot"): continue
			if scope=="instance" and r.source!=w.source: continue
			if _immediate(r):
				# The first ordinal of a repeated write also commits now.
				if id>=key.x or w.source!=0 or w.event!="cast" or w.delay: continue
				if scope!="victim":
					for previous in reads[key].duplicate():
						if _covers(w,_d.rules[previous-1]): reads[key].erase(previous)
			reads[key].append(id)
	# A reference may itself have been forwarded through other slots.
	# Union is monotone. At most one pass per reading rule is needed.
	for pass_index in reads.size():
		var changed := false
		for key in reads:
			var flags: int = _slots.get(key,0)
			for id in reads[key]: flags |= _ref_flags(id,writers[key.y][id])
			if flags!=_slots.get(key,0):
				_slots[key] = flags
				changed = true
		if not changed: break

# Mirror RuleActions._heading. A spread or offset rotates the launch
# angle. A new aim, movement heading or independent target replaces it.
func _launch_rank(id: int, a: Dictionary) -> bool:
	return a.get("heading") in ORDERS or (a.get("heading")=="toward" and _selection(id)&RANK)

func _direction(previous: int, a: Dictionary, b: Dictionary, event: String, fired: int) -> int:
	if event in ["turn","return"]: return 0 # Now oriented toward home.
	if event!="spawn" and b.get("guidance",{}).get("order") in ORDERS: return fired
	if b.has("axis_site") or b.get("recipient")=="same_foe": return 0
	if a.kind!="create" or b.has("pair_center"): return _directions.get(previous,0)
	if _launch_rank(previous%STRIDE,a): return fired
	if a.heading=="tangent" and _d.rules[previous%STRIDE-1].source!=100:
		return _directions.get(previous,0)
	return 0

func _aimed(id: int, a: Dictionary, b: Dictionary) -> bool:
	if _launch_rank(id,a) or b.get("guidance",{}).get("order") in ORDERS: return true
	for key in ["at","frame","a","b"]:
		if _ref_flags(id,a.get(key,""))&RANK: return true
	return false

# outN names just the first body of a multi-create action. A retirement
# in the same atomic commit precedes all spawn events and all sensors.
static func surviving(r: Dictionary, index: int) -> int:
	var copies: int = r.actions[index].get("count",1)
	var name := "out%d"%(index+1)
	for a in r.actions:
		if a.kind=="retire" and a.ref==name: return copies-1
	return copies

# A count receipt keeps the producer's source and subject. The horizon
# lists threshold listeners under the source body, so join the actual
# add -> consume edges here, as in SpellGraph._validate_emissions. A
# negative source is a payload streak or mark, never a count channel.
func _charge_edges() -> void:
	var deposits := {}
	var receipts := {}
	var emitters := {}
	for token in parents:
		var r: Dictionary = _d.rules[token%STRIDE-1]
		for a in r.actions:
			if a.kind!="add": continue
			var key := Vector2i(r.get("branch",{}).get("slot",0),a.channel)
			if not deposits.has(key): deposits[key] = {}
			deposits[key][token] = deposits[key].get(token,0)+a.amount
			receipts[token] = receipts.get(token,0)+1
			emitters[r.source] = token if emitters.get(r.source,token)==token else 0
	for token in parents:
		var r: Dictionary = _d.rules[token%STRIDE-1]
		if r.source<0 or r.event!="threshold": continue
		var spend := Graph.named(r.actions,"consume")
		var slot: Dictionary = _d.channels[spend.channel-1]
		var key := Vector2i(r.get("branch",{}).get("slot",0),spend.channel)
		var inputs := {}
		var isolated := true
		var sensors := true
		var burst: int = r.repeat*r.select.get("limit",2 if r.select.kind=="endpoints" else 1)
		for parent in deposits.get(key,{}):
			var giver: Dictionary = _d.rules[parent%STRIDE-1]
			if giver.source!=r.source:
				# A different body may top up a root or victim account but
				# cannot emit this source's receipt or share its instance.
				if slot.scope!="instance" or giver.source<0: isolated = false
				continue
			# Incomplete editor graphs can contain unvalidated feedback.
			# Keep a conservative forward quota on chains and cross-generation accounts.
			if giver.event=="threshold" or not Graph.named(giver.tests,"generation").is_empty() or \
					parent-parent%STRIDE!=token-token%STRIDE: isolated = false
			if giver.event not in SENSORS: sensors = false
			var gain: int = mini(slot.cap,deposits[key][parent])
			# Spending the whole bank discards overflow. Otherwise unused
			# pips can contribute to the following payment.
			var rate := Vector2i(gain,spend.amount)
			if spend.amount==slot.cap: rate = Vector2i(1,C.ceil_div(spend.amount,gain))
			if not _spends.has(parent): _spends[parent] = {}
			if not _spends[parent].has(key): _spends[parent][key] = {}
			# A large deposit is not itself a second contact. A single
			# receipt may, however, schedule several genuine deliveries.
			var limited := Vector2i(mini(rate.x,rate.y*receipts[parent]*burst),rate.y)
			_spends[parent][key][token] = limited
			# Other deposits on this source may broadcast a threshold
			# while credit is still banked. Only cap the number of
			# receipts when all of them originate in this one rule.
			inputs[parent] = limited if emitters[r.source]==parent else rate
		if inputs.is_empty(): continue
		if sensors: _sensor_receipts[token] = true
		# A single source of funds gives a strict bound, even when the
		# spending rule's declared work quota is much larger. Do not
		# assume a distribution of credit among independent producers.
		if isolated and inputs.size()==1:
			var giver: int = inputs.keys()[0]
			_supply[token] = Vector3i(giver,inputs[giver].x,inputs[giver].y)

# Work backwards from reachable spending. Separate banks advanced by the
# same commit share its acquisition. Readers of one bank consume distinct
# credit. The final unspent remainder buys no extra payment.
func _charge_demand(token: int) -> int:
	var due := 0
	for bank in _spends.get(token,{}).values():
		var used := 0
		for child in bank:
			var rate: Vector2i = bank[child]
			var payments := _demand(child)
			used += C.ceil_div(payments*rate.y,rate.x)
		due = maxi(due,used)
	return due

# Walk the unrolled graph backwards. A parent delivery that feeds two
# effects buys its acquisition once. Children pay for their own selections
# and magnitudes. A tight child quota can reduce the parent's paid uses.
func _demand(token: int) -> int:
	if _paid_paths.has(token): return _paid_paths[token]
	var r: Dictionary = _d.rules[token%STRIDE-1]
	var fired: int = _memo[token].x
	# A generation-limited feedback loop may revisit this channel.
	# Charge the full reachable count if the demand is still pending.
	_paid_paths[token] = fired
	var due := 0
	for i in r.actions.size():
		var a: Dictionary = r.actions[i]
		if a.kind=="apply":
			due = fired
			break
		if not a.has("body") or not surviving(r,i): continue
		for child in _descendants.get(token,{}):
			if _d.rules[child%STRIDE-1].source==a.body: due += _demand(child)
		if due>=fired: break
	if due<fired and _spends.has(token): due = maxi(due,_charge_demand(token))
	_paid_paths[token] = mini(fired,due)
	return _paid_paths[token]

func deliveries(id: int, priced: int) -> int:
	return mini(priced,_paid.get(id,0))

func long_selection(id: int) -> bool:
	return (_selection(id)&LONG)!=0

# An impact is broadcast to every listener on its body. Direct damage,
# a split and an attached effect may all be caused by that one impact.
# Share the acquisition for equivalent listener schedules. Additional
# searches and different predicates may use different contacts.
static func acquisition(seen: Dictionary, r: Dictionary, count: int, ranked: int) -> Vector2i:
	if r.select.kind not in ["subject","self"]: return Vector2i(count,ranked)
	var schedule: String = r.policy
	if r.each==1 and r.repeat==1: schedule = "first"
	elif r.policy!="event": schedule += r.select.kind
	var key := [r.source,r.event,schedule,r.tests,r.get("condition",""),r.delay,r.repeat,r.gap,r.rehit,
		r.get("hit_number",0),r.get("one_in",0)]
	var prior: Vector2i = seen.get(key,Vector2i.ZERO)
	var current := Vector2i(maxi(count,prior.x),maxi(ranked,prior.y))
	seen[key] = current
	return current-prior

# A moving homing lock can change victims. The immutable frame and
# same-foe trigger, by contrast, are checked on every physical contact.
func _pinned(r: Dictionary) -> bool:
	if r.source<=0 or r.source>_d.bodies.size() or r.event not in ["contact","enter","stay","exit","cross"]: return false
	var b: Dictionary = _d.bodies[r.source-1]
	return b.get("recipient")=="same_foe" or (b.get("only_victim",false) and not _moved_frames.has(r.source))

# A disk fixed around its victim covers it on every active step, even
# when that victim moves. Do not infer this for gated applications,
# changing layouts, remote sites or a path that can leave and return.
func _continuous(r: Dictionary, b: Dictionary, a: Dictionary) -> bool:
	if r.event not in ["contact","stay"] or r.select.kind!="subject" or r.repeat!=1 or r.delay or \
			r.has("condition") or not r.tests.is_empty() or r.actions.size()!=1: return false
	if not b.get("only_victim",false) or b.kind!="zone" or b.path.kind!="fixed" or b.shape.kind!="disk" or \
			a.get("at")!=a.get("frame") or a.get("offset",0)>=b.shape.radius: return false
	for key in ["layout","at_site","axis_site","at_center","pair_center","region","flight","steps","ramp","band","visits"]:
		if b.has(key): return false
	if r.actions[0].kind!="apply": return false
	var effects: Array = _d.payloads[r.actions[0].payload-1].effects
	if effects.any(func(e):return e.kind in ["consume","streak","hold"]): return false
	return effects.any(func(e):return e.kind in ["damage","slow","burn"])

func _add_window(token: int, groups: int, span: int) -> void:
	var prior: Vector2i = _windows.get(token,Vector2i.ZERO)
	_windows[token] = Vector2i(prior.x+groups,maxi(prior.y,span))

func _birth(token: int, previous: int, r: Dictionary, a: Dictionary, starts: int, copies: int) -> void:
	var b: Dictionary = _d.bodies[r.source-1]
	var parent: Dictionary = _d.rules[previous%STRIDE-1]
	# Every copy in this creation shares a frame. Across separate
	# creations carry identity ONLY when the child uses the actual
	# triggering subject. Reacquiring a nearby target breaks the chain.
	var inherited := Vector2i(starts,0)
	if b.get("recipient")=="same_foe" or a.get("frame")=="subject" or (a.get("frame")=="target" and parent.select.kind=="subject"):
		inherited = _windows.get(previous,inherited)
	var span: int = b.life-1+(r.repeat-1)*r.gap
	var cadence := 0
	if _continuous(r,b,a):
		var gap: int = r.rehit if r.policy=="interval" else 1
		var intervals := mini(r.each-1,_windows_in(span,gap)-1)
		span = 0 if r.policy=="once" else intervals*gap
		# Simultaneous copies share a time grid. A later child wave can
		# overlap it out of phase, so keep only the enclosing span then.
		if inherited.y==0 and r.policy in ["interval","once","event"]: cadence = gap
	_cadence[token] = cadence if _cadence.get(token,cadence)==cadence else 0
	_sources[token] = _sources.get(token,0)+copies
	_individual[token] = maxi(_individual.get(token,0),span)
	_add_window(token,mini(starts,inherited.x),inherited.y+span)

func _receipt(token: int, previous: int, r: Dictionary, producer: Dictionary, events: int) -> void:
	# A paid hit or tick retains the primary victim even when the child
	# creation selects self. Constant delays shift the whole window.
	if r.event not in ["hit","tick"]: return
	var prior := Vector2i(events,0)
	if producer.select.kind=="subject": prior = _windows.get(previous,prior)
	if r.event=="tick":
		var burn := Graph.named(_d.payloads[-r.source-1].effects,"burn")
		prior.y += (burn.ticks-1)*burn.interval
	_add_window(token,mini(events,prior.x),prior.y+(r.repeat-1)*r.gap)

static func _windows_in(span: int, life: int) -> int:
	@warning_ignore("integer_division")
	return 1+span/life

# One timed status lives on (root, channel, target[, source]).
# Refresh never resets remaining doses. A revoked or expired channel
# can start a new clock, and each independently stacked source pays.
func _periods(token: int, packet: int, attempts: int) -> int:
	var r: Dictionary = _d.rules[token%STRIDE-1]
	if not _windows.has(token) or r.select.kind!="subject": return attempts
	var burn := Graph.named(_d.payloads[packet-1].effects,"burn")
	if burn.is_empty() or burn.channel>_d.channels.size(): return attempts
	var channel: Dictionary = _d.channels[burn.channel-1]
	if channel.type!="status" or channel.loss!="time": return attempts
	var w: Vector2i = _windows[token]
	if channel.stack=="source":
		if not _sources.has(token): return attempts
		w = Vector2i(_sources[token],_individual[token])
	var gap: int = _cadence.get(token,0)
	if gap>0 and gap<channel.life: return mini(attempts,w.x)
	return mini(attempts,w.x*_windows_in(w.y,channel.life))

func streams(id: int, packet: int, attempts: int) -> int:
	return mini(attempts,_streams.get(Vector2i(id,packet),attempts))

# Maximum coverage is the union of possible active intervals, not the
# sum of simultaneous copies. Do not discount distinct victims or an
# uncertain reference. An interrupted carry can release on its first tick.
func slow_ticks(id: int, duration: int, attempts: int) -> int:
	var full := duration*attempts
	if not _locked.has(id): return full
	var covered := 0
	for w in _locked[id]:
		# Disjoint applications cannot fill the inactive spaces between
		# pulses. A simultaneous copy adds neither coverage nor a new tick.
		var uptime: int = w.y+duration
		if w.z>duration: uptime = _windows_in(w.y,w.z)*duration
		covered += w.x*uptime
	return mini(full,covered)

func controls(id: int, effect: Dictionary, attempts: int) -> int:
	if not _locked.has(id): return attempts
	# advance() releases at t + duration + 1. _can_control tests t+1,
	# hence the next payable start is at least duration + immunity later.
	var period: int = C.IMMUNITY_TICKS+effect.duration
	if effect.kind=="hold": period = C.IMMUNITY_TICKS-1
	var windows := 0
	for w in _locked[id]:
		var spacing: int = C.ceil_div(period,w.z)*w.z if w.z else period
		windows += w.x*_windows_in(w.y,spacing)
	return mini(attempts,windows)

func contact_capacity(r: Dictionary, maximum: int) -> int:
	# _policy uses (rule, body, victim). A target lock gives the body
	# just one key. This also bounds how many contacts can be later
	# pierces of that same shot. Do not alter the work reservations.
	if r.select.kind=="subject" and _pinned(r):
		if r.policy=="once": return 1
		if r.policy=="interval":
			var window: int = _d.bodies[r.source-1].life-1+(r.repeat-1)*r.gap
			return mini(maximum,_windows_in(window,r.rehit))
	return maximum

# Vector components count total deliveries and the subset using ranked aim.
# A hit, kill or dose inherits the emitting instance even when the
# shot has already retired. Group the opportunities by physical source
# family and generation. Each group holds (instances, most executions
# on one instance, total executions). Distinct packets from the same
# family compete for the same per-instance allowance.
func _inherit(groups: Dictionary, previous: int, events: int) -> void:
	for key in _emitters[previous]:
		var parent: Vector3i = _emitters[previous][key]
		var row: Vector3i = groups.get(key,Vector3i.ZERO)
		row.x = maxi(row.x,parent.x)
		row.y += mini(events,parent.y)
		row.z += mini(events,parent.z)
		groups[key] = row

func _receipts(token: int, groups: Dictionary, events: int, maximum: int) -> int:
	var id := token%STRIDE
	var r: Dictionary = _d.rules[id-1]
	var doses: int = Graph.named(_d.payloads[-r.source-1].effects,"burn").ticks if r.event=="tick" else 1
	# Successful emissions spend one 'each' unit regardless of fanout.
	# Selected targets spend one global quota unit apiece.
	var fan: int = r.repeat*r.select.get("limit",2 if r.select.kind=="endpoints" else 1)
	var most := 0
	var offered := 0
	for key in groups:
		var row: Vector3i = groups[key]
		var incoming := mini(events,row.y)*doses
		most = maxi(most,incoming)
		var per := mini(incoming,r.each)
		var allowed := mini(mini(events,row.z)*doses,row.x*per)
		offered += allowed
		groups[key] = Vector3i(row.x,mini(maximum,per*fan),mini(maximum,allowed*fan))
	var available := mini(events*doses,offered)*fan
	var demand: Vector2i = receipt_limits.get(id,Vector2i.ZERO)
	receipt_limits[id] = Vector2i(maxi(demand.x,most),demand.y+available)
	_emitters[token] = groups
	return mini(maximum,available)

# Selections consume individual quota units. An ordinal, even with loose
# 'each', fires once. A receipt can trigger a repeated sequence of its own.
func _paths(token: int) -> Vector2i:
	if _memo.has(token): return _memo[token]
	var r: Dictionary = _d.rules[token%STRIDE-1]
	var selects: int = r.select.get("limit",2 if r.select.kind=="endpoints" else 1)
	var maximum: int = r.quota
	if _supply.has(token):
		var grant: Vector3i = _supply[token]
		var credits := _paths(grant.x).x*grant.y
		@warning_ignore("integer_division")
		maximum = mini(maximum,credits/grant.z)
	var result := Vector2i.ZERO
	var directions := 0
	var origins := {}
	var actors := 1
	var per_actor: int = selects*r.repeat
	if r.source in [0,100]:
		result.x = mini(maximum,selects*r.repeat)
	elif r.event=="arrival":
		# A travelling pulse can reach unrelated bodies through several links.
		result.x = maximum
		actors = maximum
		per_actor *= r.each
	else:
		var pinned := _pinned(r)
		var multiplicity: int = selects*r.repeat
		if r.source>0 and r.event not in ["spawn","timer","expire","destroyed"]:
			multiplicity *= r.each
		if pinned: multiplicity = contact_capacity(r,multiplicity)
		for previous in parents[token]:
			var producer: Dictionary = _d.rules[previous%STRIDE-1]
			var fired := _paths(previous)
			for i in producer.actions.size():
				var a: Dictionary = producer.actions[i]
				if r.source>0 and a.get("body",0)==r.source:
					var instances := surviving(producer,i)
					var copies: int = instances*fired.x
					if copies==0: continue
					result.x += copies
					if pinned: _birth(token,previous,r,a,fired.x,copies)
					var body: Dictionary = _d.bodies[r.source-1]
					var angle := instances*_direction(previous,a,body,r.event,fired.x)
					directions += angle
					result.y += copies if _aimed(previous%STRIDE,a,body) else angle
				elif r.source<0 and a.kind=="apply" and a.payload==-r.source:
					# At most one primary hit / death / threshold / slam per
					# paid packet. Shared secondary damage emits no death.
					var events := _periods(previous,a.payload,fired.x) if r.event=="tick" else fired.x
					result.x += events
					_inherit(origins,previous,events)
					_receipt(token,previous,r,producer,events)
					directions += mini(events,_directions.get(previous,0))
					# An effect receipt retains its victim. This is not a new ranked query.
		if r.source<0:
			result.x = _receipts(token,origins,result.x,maximum)
			if r.event=="tick": multiplicity *= Graph.named(_d.payloads[-r.source-1].effects,"burn").ticks
		else:
			actors = result.x
			per_actor = multiplicity
			result.x = mini(maximum,result.x*multiplicity)
		result.y = mini(result.x,result.y*multiplicity)
		_directions[token] = mini(result.x,directions*multiplicity)
	# A payment follows the contact. Only an explicit new target
	# acquisition on the spending rule can charge rank a second time.
	if _sensor_receipts.has(token): result.y = 0
	if _selection(token%STRIDE)&RANK: result.y = result.x
	if _has_receipts and r.source>=0:
		# Arrival may enter an unenumerated set of bodies. Retain a
		# conservative independent allowance for these unknown origins.
		@warning_ignore("integer_division")
		var family := Vector2i(0 if r.source==100 else r.source,token/STRIDE)
		if r.event=="arrival": family = Vector2i(-token,0)
		_emitters[token] = {family:Vector3i(actors,mini(result.x,per_actor),result.x)}
	_memo[token] = result
	return result

func count(d: Dictionary) -> Dictionary:
	_d = d
	_has_receipts = d.rules.any(func(r):return r.source<0)
	if not d.channels.is_empty():
		_stored_acquisitions()
		if d.channels.any(func(c):return c.type=="count"): _charge_edges()
	for r in d.rules:
		if not Graph.named(r.actions,"anchor").is_empty(): _moved_frames[r.source] = true
	var output := {}
	for token in parents:
		var id: int = token%STRIDE
		var fired := _paths(token)
		if _windows.has(token) and d.rules[id-1].select.kind=="subject":
			if not _locked.has(id): _locked[id] = []
			var w: Vector2i = _windows[token]
			_locked[id].append(Vector3i(w.x,w.y,_cadence.get(token,0)))
		for a in d.rules[id-1].actions:
			if a.kind!="apply": continue
			var key := Vector2i(id,a.payload)
			_streams[key] = _streams.get(key,0)+_periods(token,a.payload,fired.x)
		var path: Vector2i = output.get(id,Vector2i.ZERO)+fired
		path.x = mini(path.x,d.rules[id-1].quota)
		path.y = mini(path.y,path.x)
		output[id] = path
	for token in parents:
		var id: int = token%STRIDE
		var r: Dictionary = d.rules[id-1]
		if r.event in SENSORS or not Graph.named(r.actions,"apply").is_empty():
			_paid[id] = _paid.get(id,0)+_demand(token)
	return output
