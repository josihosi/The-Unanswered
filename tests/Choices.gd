extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")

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

func _bounds(t) -> void:
	var more := [V.child("on_cast",pulse(["damage","slow"])),V.child("on_cast",pulse(["burn"])),
		V.child("on_cast",pulse(["push"]))]
	var first := pulse(["damage"],[mode("seeded")])
	var plan := X.compose(first,more)
	if not plan.ok:
		t.check(false,"seeded graph "+str(plan.feedback))
		return
	var spell = plan.review
	var brief := Lines.brief(spell.data)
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

func run(t):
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
