extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Tools := preload("res://scripts/prayer/DesignTools.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")

static func mode(name: String) -> Dictionary:
	return {"kind":"choice","mode":name}

static func guard(test: String, on := "create") -> Dictionary:
	return {"kind":"only_if","test":test,"on":on}

static func pulse(effects: Array, options := []) -> Dictionary:
	return V.piece("field","fixed",V.touch(1,effects),{"options":options,"aim":"radial"})

func _sample(t, spell, value: int) -> Array:
	var w := World.new()
	w.run_seed = value
	w.add(1,w.caster+Vector2(8,0),1000)
	var rt := Runtime.new(spell,w)
	var order := []
	var spawns := []
	for tick in spell.data.cooldown*10:
		rt.step(true)
		for event in rt.events:
			if event.kind=="cast": order.append(event.slot)
			if event.kind=="spawn": spawns.append(event.type)
	t.check(rt.fault=="" and order==spawns and order.size()==10,"exactly one outcome at each cooldown")
	rt.stop()
	return order

func _schedules(t) -> void:
	var first := pulse(["burn"],[mode("sequence")])
	first.contact.element = "ember"
	var other := pulse(["burn"])
	other.contact.element = "venom"
	var priced := X.compose(first,[V.child("on_cast",other)])
	t.check(priced.ok,"different periodic schedules fit "+str(priced.get("feedback",{})))
	if not priced.ok: return
	var arena := World.new()
	arena.add(1,arena.caster+Vector2(6,0),1000)
	var rt := Runtime.new(priced.review,arena)
	var charge_at := 0
	var payments := {}
	for tick in 2*rt.spell.cooldown:
		rt.step(true)
		for event in rt.events:
			if event.kind=="hit":
				charge_at = tick
				payments[event.element] = []
			if event.kind=="payment" and event.periodic:
				var element: String = rt.d.payloads[event.payload-1].element
				payments[element].append([tick-charge_at,event.amount])
	t.check(payments=={"ember":[[12,2.0],[24,2.0],[36,2.0]],"venom":[[15,2.0],[30,2.0],[45,2.0],[60,2.0]]},
		"confirmed alternating ticks and amounts "+str(payments))
	rt.stop()
	other.contact.element = "neutral"
	var duplicate := X.compose(first,[V.child("on_cast",other,"diamond")])
	t.check(not duplicate.ok and duplicate.feedback.code=="SAME_BRANCH" and "3 doses every 12" in duplicate.feedback.hint,
		"palette or nominal element cannot invent a schedule")
	first.contact = V.touch(1,["damage"])
	other.contact = V.touch(1,["damage"],"storm")
	t.check(X.compose(first,[V.child("on_cast",other)]).feedback.code=="SAME_BRANCH","electric sparks are still direct damage")
	first.options = [mode("cycle_looks")]
	other.contact = V.touch(1,["damage"])
	var cosmetic := X.compose(first,[V.child("on_cast",other,"diamond")])
	t.check(cosmetic.ok and "2 looks" in Lines.brief(cosmetic.review.data)
		and _sample(t,cosmetic.review,7).slice(0,4)==[1,2,1,2],"explicit alternate art remains a visual option")
	t.check(X.compose(first,[V.child("on_cast",other)]).feedback.code=="SAME_LOOK","no fabricated visual difference")
	t.check(X.compose(first,[V.child("on_cast",pulse(["slow"]),"diamond")]).feedback.code=="LOOKS_DIFFER","cosmetic-only does not silently change the action")

func _bounds(t) -> void:
	_schedules(t)
	var more := [V.child("on_cast",pulse(["damage","slow"])),V.child("on_cast",pulse(["burn"])),
		V.child("on_cast",pulse(["push"]))]
	var first := pulse(["damage"],[mode("seeded")])
	var plan := X.compose(first,more)
	if not plan.ok:
		t.check(false,"seeded graph "+str(plan.feedback))
		return
	var spell = plan.review
	var brief := Lines.brief(spell.data)
	t.check("can repeat" in brief,"the player sees the risk of a random streak")
	t.check("A · deal damage" in brief and "C · set foes alight" in brief and "D · push foes back" in brief and
		"at once" not in brief,"brief separates alternate outcomes "+brief)
	var quote: Dictionary = spell.data.bounds
	t.check(quote.branch_power==[13,15,7,4] and quote.power==15 and quote.created==1 and quote.damage==12 and
		quote.applications==4 and quote.remaining==quote.budget-15,"componentwise worst cost rather than summed or average cost "+str(quote.branch_power))
	var order := _sample(t,spell,606)
	seed(20261)
	for j in 16: randi()
	t.check(order==_sample(t,spell,606) and order!=_sample(t,spell,702),"seeded draw independent of unrelated RNG")
	var unique := {}
	for slot in order: unique[slot] = true
	t.check(unique.size()>1,"seeded draws vary by cast")
	var cycle := X.compose(pulse(["damage"],[mode("sequence")]),more)
	t.check(_sample(t,cycle.review,91)==[1,2,3,4,1,2,3,4,1,2],"wrap four-step sequence")
	var tamper: Dictionary = plan.draft.duplicate(true)
	tamper.rules[1].branch.slot = 2
	t.check(Compiler.compile(tamper).has("code"),"no cross-branch payload")
	t.check(X.compose(first).feedback.code=="CHOICE_COUNT" and
		X.compose(pulse(["damage"],[mode("manual")]),more).feedback.code=="CHOICE_COUNT","choice cardinality")
	var upgraded := Compiler.compile(plan.draft,true,{},[{"id":2,"field":"damage"}])
	t.check(upgraded.has("spell") and upgraded.bounds.power==16 and upgraded.bounds.branch_power[0]==13,
		"upgrade requotes each branch")
	var overlap := X.compose(pulse(["damage"],[mode("sequence"),{"kind":"delay","ticks":120}]),
		[V.child("on_cast",pulse(["slow"]))])
	var w := World.new()
	w.add(1,w.caster,100)
	var rt := Runtime.new(overlap.review,w)
	var emitted := []
	for tick in 129:
		rt.step(true)
		for e in rt.events:
			if e.kind=="spawn": emitted.append([e.tick,e.type])
	t.check(emitted==[[90,2],[120,1]] and rt.stats.damage==12 and rt.stats.slow>0 and rt.fault=="",
		"overlapping delayed branch stays with original launch "+str(emitted))
	rt.stop()
	t.check(rt.queue.is_empty() and rt.bodies.is_empty() and rt.roots.is_empty(),"cancel overlapping branches")

func _conditions(t) -> void:
	for test in ["still","moving","injured","half_hp","healthy","near_wall","crowded","isolated","foe_near",
			"ordinary","boss","wounded","ahead","behind","close","distant"]:
		var foe: bool = test in ["ordinary","boss","wounded","ahead","behind","close","distant"]
		var primary := pulse(["damage"],[guard(test,"hit" if foe else "create")])
		if test in ["distant","close"]: primary = V.piece("projectile","straight",V.touch(1,["damage"]),{"aim":"radial","options":[guard(test,"hit")]})
		var plan := X.compose(primary)
		if not plan.ok:
			t.check(false,"predicate "+test+" "+str(plan.feedback))
			continue
		for accept in [true,false]:
			var w := World.new()
			if test=="near_wall" and accept: w.caster = World.ARENA.position+Vector2(60,60)
			w.before = w.caster
			if test=="moving" and accept: w.before -= Vector2.RIGHT
			if (test in ["injured","half_hp"] and accept) or (test=="healthy" and not accept): w.hp = 42
			var offset := 24.0
			if (test=="ahead" and not accept) or (test=="behind" and accept): offset = -24
			if (test=="distant" and accept) or (test=="close" and not accept) or (test=="foe_near" and not accept): offset = 185
			w.add(1,w.caster+Vector2.RIGHT*offset,100,(test=="boss" and accept) or (test=="ordinary" and not accept))
			if test=="wounded" and accept: w.foes[1].hp = 88
			if (test=="crowded" and accept) or (test=="isolated" and not accept):
				for id in [2,3]: w.add(id,w.caster+Vector2(0,20*id))
			var rt := Runtime.new(plan.review,w)
			for j in 45: rt.step(j==(18 if test=="still" and accept else 0))
			t.check((rt.stats.damage>0)==accept and rt.fault=="","actual conditional damage "+test+" "+str(accept))
			if not foe: t.check(rt.stats.casts==int(accept),"failed creation conditions keep cooldown "+test)
			rt.stop()

func _rolls(t,spell,value: int,ordinary := true) -> Array:
	var w := World.new()
	w.run_seed = value
	w.add(1,w.caster+Vector2.RIGHT*34,1000,not ordinary)
	var rt := Runtime.new(spell,w)
	var rolls := []
	var arrivals := []
	var commits := []
	for tick in 78:
		rt.step(tick==0)
		for e in rt.events:
			if e.kind=="roll":
				rolls.append([e.tick,e.ordinal,e.value])
				if e.value==0: commits.append(e.tick+6)
			if e.kind=="spawn" and e.type==2: arrivals.append(e.tick)
	t.check(arrivals==commits and rolls.size()==(4 if ordinary else 0) and rt.fault=="" and
		(ordinary or rt.stats.control==0),"a paid hit rolls just once and only the winning jobs arrive "+str(rolls))
	rt.stop()
	return rolls

func _bonus(t) -> bool:
	var first := V.piece("field","fixed",V.touch(4,["slow"],"frost","repeat"),{"aim":"radial",
		"options":[guard("ordinary","hit")]})
	var child := pulse(["push"],[{"kind":"delay","ticks":6}])
	var chance := [V.child("sometimes_on_hit",child)]
	var every := [V.child("on_hit",child)]
	var maybe := X.compose(first,chance)
	var all_hits := X.compose(first,every)
	if not maybe.ok or not all_hits.ok:
		t.check(false,"paid effects "+str([maybe.feedback,all_hits.feedback]))
		return false
	var bill: Dictionary = maybe.review.data.bounds
	t.check(bill.power==all_hits.review.data.bounds.power and bill.created==5 and bill.forced==40 and
		bill.applications==8 and "50%" in Lines.brief(maybe.review.data) and "50%" not in Lines.brief(all_hits.review.data),
		"per-hit chance always charges for every child")
	t.check(Evidence.difference(maybe.draft,{"avoid":["random"]}).conflicts==["random"],
		"chance conflicts with a random prohibition")
	for avoid in [[],["random"]]:
		var wire := Tools.schema("compose",1,true,1,avoid)
		var local := Tools.schema("compose",1,false,1,avoid)
		var events: Dictionary = wire["$defs"].event
		t.check(wire.properties.reactions.items.properties.when=={"$ref":"#/$defs/event"} and
			events==local.properties.reactions.items.properties.when and
			events.enum.has("sometimes_on_hit")==avoid.is_empty(),
			"shared event choices respect the local chance restriction "+str(avoid))
	var passive := V.piece("field","fixed",V.PASSIVE)
	t.check(X.compose(passive,chance).feedback.code=="NEED_HITS","touch alone is not a paid hit")
	var bad: Dictionary = maybe.draft.duplicate(true)
	bad.rules[0].one_in = 2
	t.check(Compiler.compile(bad).get("code")=="HIT_CHANCE","no chance on root launch")
	bad = maybe.draft.duplicate(true)
	bad.rules[2].one_in = 1
	t.check(Compiler.compile(bad).has("code"),"no invented odds")
	var one := _rolls(t,maybe.review,42)
	seed(987654)
	for i in 10: randi()
	t.check(one==_rolls(t,maybe.review,42) and one.map(func(e):return e[1])==[1,2,3,4],"stable keyed order per paid hit")
	var results := {}
	for i in 8: results[str(_rolls(t,maybe.review,i))] = true
	t.check(results.size()>1 and _rolls(t,maybe.review,42,false).is_empty(),"different run seeds and ineligible boss")
	var a := A.new(t)
	for group in [every,chance]:
		var random: bool = group==chance
		if not await a.begin("choice/"+("sometimes" if random else "each"),X.request(first,group)): return false
		var target = a.unit(1,Vector2.RIGHT*28)
		for i in 64: await a.step()
		var count: int = a.events("roll").filter(func(e):return e.value==0).size() if random else 4
		t.check(a.ticks("roll").size()==(4 if random else 0) and a.ticks("push").size()==count and
			a.ticks("spawn").size()==1+count and absf(target.global_position.x-a.origin.x-28-10*count)<0.001,
			"real control and paid knockback follow exactly the admitted releases")
		await a.finish()
		await t.process_frame
	return true

func run(t):
	if not await _bonus(t): return false
	_bounds(t)
	_conditions(t)
	var a := A.new(t)
	var first := pulse(["damage"],[mode("manual"),{"kind":"delay","ticks":12}])
	var child := V.child("on_cast",pulse(["slow"]))
	if not await a.begin("X05/modes",X.request(first,[child])): return false
	a.unit(1,Vector2(32,0))
	await a.step()
	var due: int = a.rt.ready_at
	a.press(KEY_E)
	a.press()
	await a.step()
	t.check(a.rt.manual==2 and a.rt.stats.casts==1 and a.rt.ready_at==due,"E changes mode without a second Q cast")
	t.check("A/B" in Lines.brief(a.rt.spell) and "B · " in str(Lines.timeline(a.rt.spell)),"player receives mode and key information")
	await a.drain()
	t.check(a.units[1].hp==88 and a.ticks("slow").is_empty(),"queued mode A survives input switch")
	await a.finish()
	await t.process_frame
	a = A.new(t)
	var maker := V.piece("field","fixed",V.touch(3,["damage"],"storm","repeat"),{"aim":"radial"})
	var burst := V.child("on_third_hit",pulse(["push"],[X.attach("victim_only")]))
	t.check(X.compose(pulse(["damage"]),[burst]).feedback.code=="NEED_HITS","counter depends on enough hits")
	for full in [true,false]:
		if not await a.begin("X06/counter-"+str(full),X.request(maker,[burst])): return false
		a.unit(1,Vector2(30,0))
		for j in 42:
			if j==16 and not full: a.place(1,Vector2(150,0),false)
			await a.step()
		t.check(a.ticks("spawn")==([0,25] if full else [0]) and a.ticks("push").size()==int(full),
			"only a third accepted hit creates an impulse "+str(a.ticks("spawn")))
		t.check(a.units[1].hp==(88 if full else 92),"actual number of paid hits")
		await a.finish()
		await t.process_frame
	return true
