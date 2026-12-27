extends RefCounted
## Deterministic paired trials. Only immutable compiled data crosses the worker
## boundary. No scene objects, global RNG, wall clock score or provider access.
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Arena := preload("res://scripts/spells/Battlefield.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")
const VERSION := "walk-12.0"
const SEEDS := [19, 73]
const LAYOUTS := ["lone", "pack", "line", "boss", "returns", "wounded"]
const LENGTH := 720
const ORIGIN := Vector2(640,390)

class Volley:
	extends RefCounted
	var done := false
	var serial: int
	var damage := 12.0
	var before: Vector2
	var after: Vector2
	var velocity: Vector2
	var remaining := 60
	func claim() -> bool:
		if done: return false
		done = true
		return true

class Cancellation:
	extends RefCounted
	var mutex := Mutex.new()
	var cancelled := false
	var _trials := 0
	func finished_trial() -> void:
		mutex.lock()
		_trials += 1
		mutex.unlock()
	func completed() -> int:
		mutex.lock()
		var result := _trials
		mutex.unlock()
		return result
	func cancel() -> void:
		mutex.lock()
		cancelled = true
		mutex.unlock()
	func requested() -> bool:
		mutex.lock()
		var result := cancelled
		mutex.unlock()
		return result

var cache := {}
# Auxiliary simulator data stays out of the signed offer and wire proof.
var _receipts := {}
# Immutable decisions only, keyed before hand ordering and stamping.
# Includes failed edits so Skip never needs to rerun the same trial.
var card_cache := {}
var references := {}
var token := Cancellation.new()

static func key(spell: Compiler.Compiled) -> String:
	# The visual scale is excluded from combat RNG, but is itself an
	# observed property. A cosmetic revision may not reuse its old proof.
	var sizes: Array = spell.data.effective.bodies.map(func(b):return b.get("art_extent",100))
	return C.fingerprint([VERSION, C.RULES, SEEDS, spell.data.mechanics, spell.data.upgrades, sizes, spell.data.outline_changes])

func _position(layout: String, index: int, rng: RandomNumberGenerator) -> Vector2:
	var offset := Vector2.RIGHT
	match layout:
		"lone": offset = Vector2(196, rng.randf_range(-50,50))
		"pack": offset = Vector2.from_angle(index*2.4)*rng.randf_range(46,185)
		"line": offset = Vector2(60+index*58,rng.randf_range(-8,8))
		"boss": offset = Vector2(145,0) if index==0 else Vector2.from_angle(index*1.55)*120
		"returns": offset = Vector2(85+index*18,rng.randf_range(-26,26))
		"wounded": offset = Vector2.from_angle(index*1.2)*110
	return ORIGIN+offset

func _trial(layout: String, seed_value: int, spell: Compiler.Compiled, extra: bool, horizon: int, setting := "", receipts: Runtime.Payments = null) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var w := Arena.new()
	w.run_seed = seed_value
	var runtime := Runtime.new(spell,w) if spell != null else null
	if receipts:
		# Moving encounters measure real benefit. Fixed packs in UpgradeProof
		# check simultaneous capacity without penalizing earlier kills.
		receipts.begin(false)
		runtime.receipts = receipts
	if runtime and spell.data.effective.bodies.size()<=4: runtime.monitor = Witness.new()
	var n: int = {"lone":1,"pack":12,"line":7,"boss":5,"returns":4,"wounded":5}[layout]
	var births := []
	for i in n: births.append([0,i])
	var next_id := 0
	var contact := {}
	var shots := []
	var losses := 0.0
	var gun := 0.0
	var worst := 0
	var streaks := {}
	var loss_vector := PackedFloat32Array()
	var gun_vector := PackedFloat32Array()
	var boss_damage := 0.0
	var boss_hits := 0
	var last_effective := 0.0
	var per_tick := PackedFloat32Array()
	var potential := 0
	var activations := 0
	var appearance := {}
	var cues := {}
	var direct := {}
	var periodic := {}
	var recovery_time := 0.0
	var arrival_time := 0
	# Keep the whole comparison horizon alive. Record uncapped loss before
	# recovery separately. Incoming pressure still creates real missing HP.
	w.max_hp = 100.0
	w.hp = 20.0 if layout=="wounded" else 85.0
	if setting=="healthy": w.hp = w.max_hp
	var path := ORIGIN
	# Fixed loose materials are present in both halves of the comparison.
	# A collector can never create currency, even in the simulated field.
	for i in 3: w.materials[i+1] = ORIGIN+Vector2(72+i*52,12*i)
	for clock in horizon:
		if clock % 24 == 0 and token.requested(): return {"code":"CANCELLED"}
		var before_loss := losses
		if runtime:
			runtime.before_movement()
		else: w.stamp += 1
		while not births.is_empty() and births.front()[0] == clock:
			var ordinal: int = births.pop_front()[1]
			next_id += 1
			var boss := layout=="boss" and ordinal==0
			var at := _position(layout,ordinal,rng)
			if setting in ["near_wall","slam"]:
				at.x = Arena.ARENA.end.x-64-absf(at.x-ORIGIN.x)
				if setting=="slam" and ordinal==0:
					at = Vector2(Arena.ARENA.end.x-22,ORIGIN.y)
			w.add(next_id,at,1200.0 if boss else (15.0 if layout in ["line","pack"] else 45.0),boss)
			w.foes[next_id].index = ordinal
			w.facts.append({"kind":"birth","enemy":next_id,"pos":at,"boss":boss})
		var age := clock/60.0
		if setting=="stop_start": age = (floori(clock/90.0)*45+mini(clock%90,44))/60.0
		w.before = w.caster
		var last_path := path
		var reach := 128.0 if layout=="returns" else 26.0
		w.caster = ORIGIN + Vector2(reach*sin(age*2.25),24*sin(age*1.3))
		if setting=="still": w.caster = ORIGIN
		if setting=="withdraw":
			# A sustained approach followed by disengagement and re-entry.
			# Gives melee a chance to build a streak, miss and swing again.
			# Same bounded movement for both references and the spell.
			var phase := clock%420
			var retreat := clampi(mini(phase-205,420-phase),0,84)
			w.caster = ORIGIN+Vector2(60-3*retreat,0)
		if setting in ["near_wall","slam"]: w.caster = Vector2(Arena.ARENA.end.x-64,w.caster.y)
		path = w.caster
		if runtime and (spell.data.trigger in C.WALK_EDGES or runtime.counts_steps or spell.data.bounds.travel or spell.data.bounds.swaps or spell.data.bounds.veils):
			w.move_owner(w.before+(path-last_path))
			runtime.move_player()
		w.heading = w.before.direction_to(w.caster)
		if w.heading.is_zero_approx(): w.heading = Vector2.RIGHT
		var aim := Vector2.RIGHT
		var distance := INF
		w.focus = Vector2.INF
		for id in w.foes:
			var f: Dictionary = w.foes[id]
			if f.held: continue
			var denied: bool = f.stagger
			if not denied:
				var to: Vector2 = w.caster-f.pos
				var direction := to.normalized() if to.length() > 12 else Vector2.ZERO
				if layout=="lone": direction = (direction + Vector2(0,0.6*cos(age*1.4))).normalized()
				if layout=="returns": direction = Vector2.UP if cos(age*2.2)>0 else Vector2.DOWN
				if f.order!="": direction = f.direction
				f.pos = (f.pos+direction*(0.5 if f.boss else 0.85)*(1-f.slow/100.0)).snapped(Vector2.ONE/256)
				if f.order!="": f.pos = f.pos.clamp(Arena.ARENA.position+Vector2(16,16),Arena.ARENA.end-Vector2(16,16))
			var d: float = f.pos.distance_to(w.caster)
			if f.order!="charm" and d < distance:
				distance = d
				w.focus = f.pos
				aim = w.caster.direction_to(f.pos)
			# Normalized pressure per second for pricing, not the preview's hit clock.
			if not denied and Arena.contact_order(f.order) and d < f.radius+12 and contact.get(id,-1)<=clock:
				contact[id] = clock+60
				var paid: float = runtime.absorb(4.0) if runtime else 4.0
				if runtime and paid>0 and clock+1<LENGTH: runtime.hurt()
				losses += paid
		w.aim = aim if not aim.is_zero_approx() else Vector2.RIGHT
		if layout in ["boss","wounded"] and clock%180==12:
			for ray in 3:
				var s := Volley.new()
				s.serial = 10000+clock+ray
				s.velocity = Vector2.LEFT.rotated((ray-1)*0.12)*8.0
				s.after = w.caster - s.velocity*30
				shots.append(s)
		var contacts := []
		if runtime:
			if clock < LENGTH:
				if clock%spell.data.cooldown == 0: potential += 1
				if clock>=runtime.ready_at and spell.data.choice.get("mode")=="manual":
					runtime.manual = 1+(SEEDS.find(seed_value)+runtime.stats.casts)%2
				if spell.data.trigger == "invoke" and clock >= runtime.ready_at: runtime.invoke()
			# Do not start another automatic root while draining a trial.
			else: runtime.ready_at = horizon+1
			runtime.stage(w.before,contacts)
			if runtime.stopped: return {"code":runtime.fault}
		else:
			w.prepare()
		for s in shots:
			s.before = s.after
			s.after += s.velocity
			s.remaining -= 1
			if runtime: runtime.stage_hostile(s,s.before,s.after,contacts)
			var t := Arena.Grid.impact(s.before-w.before,s.after-w.caster,24)
			if t < INF: contacts.append({"kind":"hostile","time":Arena.Grid.time_key(t),"priority":0,
				"source":s.serial,"target":0,"shot":s})
		contacts.sort_custom(Arena.Grid.order)
		for item in contacts:
			if item.kind == "hostile":
				if item.shot.claim():
					var paid: float = runtime.absorb(item.shot.damage) if runtime else item.shot.damage
					if runtime and paid>0 and clock+1<LENGTH: runtime.hurt()
					losses += paid
			elif runtime: runtime.resolve(item)
		shots = shots.filter(func(s):return not s.done and s.remaining>0)
		w.hp = maxf(1,w.hp-(losses-before_loss))
		if clock%50==10 or extra and clock%50==35:
			var targets := w.pick(w.caster,240,1)
			if not targets.is_empty():
				var rc := w.hit(-targets[0],14,0,0,"gun")
				if rc.accepted: gun += rc.applied
				if runtime: runtime.weapon_hit(rc)
		if runtime:
			runtime.finish()
			if runtime.stopped or runtime.fault!="": return {"code":runtime.fault if runtime.fault!="" else "RESOLVER"}
			if runtime.world.dense: return {"code":"TARGET_LIMIT"}
			for e in runtime.events:
				# Accumulate effective HP by payload, never attempts or overkill.
				if e.kind=="payment":
					var ledger := periodic if e.periodic else direct
					ledger[e.payload] = ledger.get(e.payload,0.0)+e.amount
				elif e.kind=="recovery": recovery_time += (horizon-clock)*e.amount
				elif e.kind=="arrival" and e.depth>0: arrival_time += horizon-clock
				if e.kind == "payment" and e.target==1 and layout=="boss":
					boss_damage += e.amount
					boss_hits += 1
				if e.kind in ["arrival","spawn","hit","threshold","recovery","catch","slow","stun","push","pull","stage","turn","return","release","rebound","wall","slam","reset_speed","grow","accelerate","decelerate","absorb","dash","backtrack","blocked","exchange","retrieve","ally_hit","fear","panic","charm","wound","destroyed",
						"handoff","follow_hit","miss_reset","orbit_shift","refill","shrink","transfigure",
						"land","divert","reclaim","close","converge","formation","recoil","glide","steer","grapple","evade","pursue","pursuit","alarm","surrounded","meet","miss"]:
					cues[e.kind] = cues.get(e.kind,0)+1
				if e.kind == "spawn":
					appearance[e.type] = appearance.get(e.type,0)+1
			var total: float = runtime.stats.damage+runtime.stats.healing
			per_tick.append(total-last_effective)
			last_effective = total
			activations = runtime.stats.casts
			for id in w.foes:
				var victim: Dictionary = w.foes[id]
				streaks[id] = streaks.get(id,0)+1 if victim.stagger or victim.held or victim.order!="" else 0
				worst = maxi(worst,streaks[id])
		else:
			w.complete()
			per_tick.append(losses-before_loss)
		loss_vector.append(losses-before_loss)
		gun_vector.append(gun)
		for fact in w.facts:
			if fact.kind == "death" and not fact.boss: births.append([clock+24,(fact.enemy-1)%n])
		w.facts.clear()
	var report := {"loss":losses,"gun":gun,"peak_denial":worst,"boss_damage":boss_damage,
		"boss_hits":boss_hits,"timeline":per_tick,"potential":potential,"casts":activations,"seen":appearance,"cues":cues}
	if runtime:
		if not runtime.roots.is_empty() or not runtime.queue.is_empty() or not runtime.bodies.is_empty():
			return {"code":"DRAIN"}
		report.merge(runtime.stats)
		report.direct = direct
		report.periodic = periodic
		report.recovery_time = recovery_time
		report.arrival_time = arrival_time
		report.evidence = runtime.evidence.merged(runtime.paid_guards)
		report.hero_absorbed = runtime.hero_absorbed
		report.helper_absorbed = runtime.helper_absorbed
		if runtime.monitor: report.witness = runtime.monitor.result()
		report.loss_timeline = loss_vector
	else: report.gun_vector = gun_vector
	return report

# _position uses no random draw on these maps, including replacement
# spawns. Manual branch rotation reads the seed index even without RNG.
# All other seed use in combat is covered by _has_draws. Keep both
# score weights, timeline checks, sample IDs and cancellation points.
func _same_trial(layout: String, spell: Compiler.Compiled) -> bool:
	if SEEDS.size()!=2 or layout not in ["boss","wounded"]: return false
	return not spell or (spell.data.choice.get("mode")!="manual" and not _has_draws(spell.data))

func _reference(layout: String, seed_value: int, extra: bool, setting := "") -> Dictionary:
	if _same_trial(layout,null): seed_value = SEEDS[0]
	var id := "%s-%d-%d-%s" % [layout,seed_value,int(extra),setting]
	if not references.has(id):
		var report := _trial(layout,seed_value,null,extra,LENGTH+C.MAX_HORIZON+1,setting)
		if report.has("code"): return report
		references[id] = report
	return references[id]

func evaluate(spell: Compiler.Compiled) -> Dictionary:
	return _evaluate(spell,spell.data.bounds.last,spell.data.draw_key)

static func _has_draws(d: Dictionary) -> bool:
	return d.choice.get("mode")=="seeded" or d.effective.rules.any(func(r):return r.has("one_in")) or \
		d.effective.bodies.any(func(b):return b.get("push_direction")=="scatter")

# The ordinary evaluation remains the admission check. For comparison only,
# give both edits the same trailing observation window and the original
# stream of random decisions. These extra reports cannot issue offers.
func comparison(before: Compiler.Compiled, after: Compiler.Compiled) -> Dictionary:
	if not evaluate(after).ok: return {"ok":false}
	return aligned(before,after)

# A random edit often fails on the shared rolls. Test those first in
# the draft, then run native admission for every surviving card. This
# avoids simulating a second random stream for a failed comparison.
func aligned(before: Compiler.Compiled, after: Compiler.Compiled) -> Dictionary:
	var last := maxi(before.data.bounds.last,after.data.bounds.last)
	var base := _evaluate(before,last,before.data.draw_key,true)
	if not base.ok or token.requested(): return {"ok":false}
	var trial := _evaluate(after,last,before.data.draw_key,true)
	if not trial.ok: return {"ok":false}
	if base.has("sustained") and (before.data.cooldown!=after.data.cooldown or before.data.mechanics!=after.data.mechanics):
		if not trial.has("sustained"): return {"ok":false}
		var aligned := _with_draw(after,before.data.draw_key) if trial.rolls!="" else after
		var check := _cadence_check(before,aligned,last)
		if check.has("code"): return {"ok":false}
		# Keep comparison evidence separate from cached, bindable reports.
		trial = C.freeze(trial.merged({"cadence_check":check,"id":""},true))
	return {"ok":true,"base":base,"result":trial}

static func _with_draw(spell: Compiler.Compiled, draw: String) -> Compiler.Compiled:
	if draw==spell.data.draw_key: return spell
	var data := spell.data.duplicate()
	data.draw_key = draw
	data.make_read_only()
	return Compiler.Compiled.new(data)

# Actual cast ordinals drive both alternatives and counted follow-ups.
# The joint period is the least common multiple of the enabled counters.
# Each is at most four, so at most twelve launches make one full pattern.
static func _cast_period(data: Dictionary) -> int:
	var period: int = data.choice.count if data.choice.get("mode") in ["sequence","cycle_looks"] else 1
	for rule in data.effective.rules:
		var every: int = Runtime.Choices.PERIOD.get(rule.get("condition",""),1)
		var step := period
		while period%every!=0: period += step
	return period

# Keep the single-cast floor. With a rotation, wait for BOTH arms to
# launch slot one again twice, then include its last possible payment
# and the expiry of that payment. Readiness can postpone a real launch.
func _cadence_check(before: Compiler.Compiled, after: Compiler.Compiled, last: int) -> Dictionary:
	var clock := maxi(Arena.RECOVERY_WINDOW,maxi(before.data.cooldown,after.data.cooldown))
	var tail := last+Arena.RECOVERY_WINDOW
	var ticks := tail+2*clock+last+1
	var period := _cast_period(before.data)
	var goal := 2*period+1 if period>1 else 0
	var returned := -1
	# With no new cast, every pending dose and its credit expire by tail.
	# Allow that gap per launch, including a delayed start. A condition
	# which never opens cannot provide evidence for a complete rotation.
	var limit := maxi(ticks,goal*maxi(clock,tail)+tail+1)
	var original := _injured(before)
	var proposed := _injured(after)
	var advance := -1
	var deficit := -1
	var error := ""
	for tick in limit:
		error = _pressure_step(original,tick)
		if error=="": error = _pressure_step(proposed,tick)
		if error!="": break
		if deficit<0:
			if proposed.stats.healing<original.stats.healing: deficit = tick
			elif advance<0 and proposed.stats.healing>original.stats.healing: advance = tick
		if goal and returned<0:
			if mini(original.stats.casts,proposed.stats.casts)<goal: continue
			returned = tick
			ticks = maxi(ticks,returned+tail+1)
		if tick+1>=ticks: break
	original.stop()
	proposed.stop()
	if error!="": return {"code":error}
	if goal and (returned<0 or ticks>limit): return {"code":"INCOMPLETE_CYCLE"}
	var proof := {"ticks":ticks,"first_deficit":deficit,"first_advance":advance}
	if goal: proof.rotation = {"period":period,"casts":goal,"returned":returned,"limit":limit}
	return proof

static func _only_automatic_healing(data: Dictionary) -> bool:
	if data.trigger!="auto": return false
	if data.choice.is_empty(): return data.bounds.get("recovery",{}).get("only",false)
	var plans: Dictionary = data.bounds.get("branch_recovery",{})
	return plans.size()==data.choice.count and plans.values().all(func(p):return p.get("only",false))

static func _injured(spell: Compiler.Compiled) -> Runtime:
	var w := Arena.new()
	w.run_seed = SEEDS[0]
	w.max_hp = 100.0
	w.hp = 20.0
	w.add(1,w.caster+Vector2(64,0),1000)
	return Runtime.new(spell,w)

# Three full windows from 20/100 stay below half even at the cap. Renew
# only the injury, never the ledger, pending effects or ordinal.
func _pressure_step(rt: Runtime, tick: int) -> String:
	if tick%24==0 and token.requested(): return "CANCELLED"
	if tick>0 and tick%(3*Arena.RECOVERY_WINDOW)==0: rt.world.hp = 20.0
	rt.step()
	if rt.stopped or rt.world.dense: return rt.fault if rt.fault!="" else "RESOLVER"
	return ""

func _sustained(spell: Compiler.Compiled) -> Dictionary:
	var rt := _injured(spell)
	var amount := 0.0
	var area := 0.0
	for tick in 3*Arena.RECOVERY_WINDOW:
		var error := _pressure_step(rt,tick)
		if error!="":
			rt.stop()
			return {"code":error}
		amount = rt.stats.healing
		area += amount
	rt.stop()
	return {"paid":amount,"area":area}

func _result(id: String, observe: bool) -> Dictionary:
	if observe:
		return C.freeze(cache[id].merged({"paid":_receipts[id]}))
	return cache[id]

func _evaluate(spell: Compiler.Compiled, last: int, draw: String, observe := false) -> Dictionary:
	var random := _has_draws(spell.data)
	var pair: bool = random and draw!=spell.data.draw_key
	var variant: bool = pair or last!=spell.data.bounds.last
	var id := key(spell)
	if variant: id = C.fingerprint([id,last,draw])
	if cache.has(id): return _result(id,observe)
	var receipts := Runtime.Payments.new()
	if pair: spell = _with_draw(spell,draw)
	var horizon := LENGTH + last + 1
	var report := {"id":"" if variant else spell.data.mechanics,"version":VERSION,"ok":true,"samples":0,"layouts":[],
		"horizon":horizon,"rolls":draw if random else "","direct":{},"periodic":{},"recovery_time":0.0,"arrival_time":0,
		"damage":0.0,"avoided":0.0,"healing":0.0,"control":0,"slow":0.0,"displacement":0.0,
		"casts":0,"gun_gain":0.0,"useful":0.0,"peak":0.0,"review":false,"max_denial":0,
		"boss_hits":0,"boss_damage":0.0,"cues":{},"seen":{},"work":{},
		"blocked":0.0,"hero_absorbed":0.0,"helper_absorbed":0.0,"travel":0.0,"swaps":0,"retrieved":0,"evidence":{},"witness":{"episodes":[],"reversed":[],"gates":{}}}
	if spell.data.choice.get("mode")=="cycle_looks":
		var slots := Compiler.Choices.look_slots(spell.data.effective)
		report.counterparts = {}
		for payload in slots[0].payloads:
			var group := Compiler.Choices.matching(slots,"damage",payload)
			for other in group: report.counterparts[other] = group
	for layout in LAYOUTS:
		var warnings := 0
		var setting: String = {"lone":"healthy","line":"still","pack":"near_wall"}.get(layout,"")
		# Also test the negative side of injury and movement guards. A
		# trial that always starts with HP missing or always walks cannot
		# establish the promise that the effect waits for that condition.
		var gates: Array = {"healthy":["healthy","injured"],"still":["still","moving","every_third_step","every_fifth_step"],"near_wall":["near_wall"]}.get(setting,[])
		if not spell.data.effective.rules.any(func(r):return r.get("condition","") in gates): setting = ""
		# Start one long traversal at full health. The player can leave a
		# sanctuary before a dose is needed. The other trials start wounded.
		if layout=="returns" and spell.data.effective.bodies.any(func(b):return b.get("utility",{}).get("kind")=="sanctuary"):
			setting = "healthy"
		if layout=="returns" and spell.data.effective.bodies.any(func(b):return b.has("orbit_shift")):
			setting = "stop_start"
		if layout=="returns" and spell.data.effective.bodies.any(func(b):return b.get("ramp",{}).get("on")=="hit_streak"):
			setting = "withdraw"
		if layout=="pack" and spell.data.effective.rules.any(func(r):return r.event=="slam"): setting = "slam"
		if spell.data.trigger in C.WALK_EDGES and layout in ["pack","returns","wounded"]: setting = "stop_start"
		var identical := _same_trial(layout,spell)
		var fixed := {}
		for seed_value in SEEDS:
			if token.requested(): return {"ok":false,"code":"CANCELLED"}
			var base := _reference(layout,seed_value,false,setting)
			var extra := _reference(layout,seed_value,true,setting)
			var result: Dictionary
			if identical and seed_value==SEEDS[1]:
				receipts.repeat_sample()
				result = fixed
			else:
				receipts.remember_next = identical
				result = _trial(layout,seed_value,spell,false,horizon,setting,receipts)
				if identical: fixed = result
			for row in [base,extra,result]:
				if row.has("code"): return {"ok":false,"code":row.code,"layout":layout}
			var capacity: int = result.potential*spell.data.bounds.budget
			var pressure := 0.0
			var peak := 0.0
			var active := 0.0
			var baseline := 0.0
			for i in horizon:
				baseline += base.timeline[i]
				active += result.timeline[i]
				pressure += base.timeline[i]-result.loss_timeline[i]
				if i>=60:
					active -= result.timeline[i-60]
					pressure -= base.timeline[i-60]-result.loss_timeline[i-60]
				peak = maxf(peak,active+maxf(0,pressure))
			var saved := maxf(0,baseline-result.loss)
			var useful: float = result.damage+saved+result.healing
			var gun_gain: float = extra.gun_vector[horizon-1] - base.gun_vector[horizon-1]
			if useful > capacity*2: warnings += 1
			if result.peak_denial>60 or result.damage>result.casts*spell.data.bounds.damage:
				return {"ok":false,"code":"INVARIANT","layout":layout}
			report.peak = maxf(report.peak,peak)
			report.max_denial = maxi(report.max_denial,result.peak_denial)
			if peak>spell.data.bounds.budget*2: report.review = true
			report.samples += 1
			token.finished_trial()
			report.avoided += saved
			report.gun_gain += gun_gain
			report.useful += useful
			for field in ["casts","damage","healing","displacement","slow","control","boss_damage","boss_hits"]:
				report[field] += result[field]
			for field in ["blocked","hero_absorbed","helper_absorbed","travel","swaps","retrieved"]: report[field] += result.get(field,0)
			report.evidence.merge(result.evidence)
			if result.has("witness"): Witness.merge(report.witness,result.witness)
			report.recovery_time += result.recovery_time
			report.arrival_time += result.arrival_time
			for field in ["cues","seen","direct","periodic"]:
				for k in result[field]: report[field][k] = report[field].get(k,0)+result[field][k]
			for field in result:
				if field.begins_with("peak_"): report.work[field] = maxi(report.work.get(field,0),result[field])
			report.layouts.append({"layout":layout,"seed":seed_value,"useful":useful,"cast_allowance":capacity,
				"casts":result.casts,"avoided":saved,"damage":result.damage,"control":result.control,"peak":peak})
		if warnings==2:
			report.ok = false
			report.code = "OUTLIER"
			report.layout = layout
			break
	if report.ok and _only_automatic_healing(spell.data):
		var sustained := _sustained(spell)
		if sustained.has("code"): return {"ok":false,"code":sustained.code}
		report.sustained = sustained
	if cache.size()>=48:
		var first: String = cache.keys()[0]
		_receipts.erase(first)
		cache.erase(first)
	_receipts[id] = C.freeze(receipts.totals)
	cache[id] = C.freeze(report)
	return _result(id,observe)

func reset_cancel() -> void:
	token = Cancellation.new()
