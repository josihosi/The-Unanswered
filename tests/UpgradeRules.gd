extends RefCounted
## Offline branch, rounding, payment and comparison regressions.
const F := preload("res://tests/Fixtures.gd")
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Modes := preload("res://tests/Choices.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Book := preload("res://scripts/spells/Grimoire.gd")
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")

func _payments(s, distance: int) -> Array:
	var world := World.new()
	world.add(1,world.caster+Vector2(distance,0),1000)
	var rt := Runtime.new(s,world)
	var amount := []
	for i in s.data.cooldown*4:
		rt.step(true)
		for event in rt.events:
			if event.kind=="payment": amount.append(int(event.amount))
	if rt.stopped or rt.stats.casts!=4: return [-1]
	rt.stop()
	return amount

func _looks(t) -> void:
	var pair := X.compose(Modes.pulse(["damage"],[Modes.mode("cycle_looks")]),[V.child("on_cast",Modes.pulse(["damage"]),"diamond")])
	t.check(pair.ok,"two identical gameplay branches")
	if not pair.ok: return
	var old: Dictionary = pair.review.data.source
	var damage := {"id":1,"field":"damage"}
	var radius := {"id":2,"field":"radius"}
	var raised := Compiler.compile(old,true,{},[damage])
	var wide := Compiler.compile(old,true,{},[radius])
	t.check(raised.has("spell") and wide.has("spell"),"either slot maps to its counterparts")
	if not raised.has("spell") or not wide.has("spell"): return
	t.check(raised.bounds.branch_power==[14,14] and raised.bounds.power==14 and raised.bounds.budget==22
		and raised.spell.data.upgrades==[damage],"one charge and strongest complete slot")
	t.check(_payments(pair.review,6)==[12,12,12,12] and _payments(raised.spell,6)==[13,13,13,13],"all turns gain one HP")
	t.check(_payments(pair.review,96)==[] and _payments(wide.spell,96)==[12,12,12,12],"same ring of reach on every turn")
	var options := Draft._options(pair.review.data,RandomNumberGenerator.new())
	t.check(options[1]==[damage] and options[2].all(func(c):return c.id==1),"one offer per homologous edit")
	var bad := old.duplicate(true)
	bad.payloads[1].effects[0].amount += 1
	t.check(Compiler.compile(bad).get("code")=="LOOKS_DIFFER","cannot declare unequal effects cosmetic in precision graph")
	for mode in ["manual","seeded","sequence"]:
		var src := bad.duplicate(true)
		for rule in src.rules: rule.branch.mode = mode
		var change := Compiler.compile(src,true,{},[{"id":2,"field":"damage"}])
		t.check(change.has("spell") and change.bounds.branch_power==[13,15],"independent payout "+mode)
		if change.has("spell") and mode=="sequence":
			t.check(_payments(change.spell,6)==[12,14,12,14],"true alternation stays independent")

func _nested(t) -> void:
	var bodies := []
	var rules := []
	var channels := []
	var packets := []
	var drawings := []
	# Interleaved storage with independent channel/handle numbers.
	for id in [1,2,3]:
		channels.append(F.channel("status",1,48,"victim"))
		drawings.append(F.art("still",["jade","amber","violet"][id-1]))
		bodies.append({"kind":"point","life":12,"art":id})
		bodies.append(F.ZONE.merged({"life":12,"art":id},true))
		var index: int = 4-id
		packets.append(F.packet([F.damage(3),{"kind":"burn","amount":1,"interval":12,"ticks":2,"channel":index}]))
		for rule in [F.cast([F.make(id*2-1)]),F.rule(id*2-1,"timer",F.SELF,[F.make(id*2)],1,{"at":6}),
				F.rule(id*2,"enter",F.SUBJECT,[F.apply(index)])]:
			rule.branch = {"mode":"cycle_looks","slot":id}
			rules.append(rule)
	var src := Compiler.blank().merged(F.definition(bodies,packets,rules,{"channels":channels,"drawings":drawings}),true)
	src.style = F.STYLE
	var edit := Compiler.compile(src,true,{},[{"id":2,"field":"damage"}])
	t.check(edit.has("spell"),"nested equivalents "+str(edit.get("code","")))
	if not edit.has("spell"): return
	t.check(_payments(edit.spell,10)==[4,1,1,4,1,1,4,1,1,4,1,1],"descendants change together without altering doses")
	src.rules[4].at += 1
	t.check(Compiler.compile(src).get("code")=="LOOKS_DIFFER","do not confuse unequal descendants with art")
	src.rules[4].at -= 1
	src.channels[2].life += 6
	t.check(Compiler.compile(src).get("code")=="LOOKS_DIFFER","independent channel definitions checked")

var balance := Balance.new()

func _offer(t, spell, seed_value := 1811587497) -> Array:
	var book := Book.new()
	book.reset(1,seed_value)
	book.earn_level(2)
	book.enter(1)
	var quote := book.issue(spell,1,balance.evaluate(spell))
	if quote.is_empty() or not book.bind(quote.id,1,false) or not book.accept_choices(Draft.generate(book.upgrade_context(),balance)):
		t.check(false,"failed to earn a valid upgrade choice")
		return []
	return book.choices.map(func(c):return c.change)

func _comparison(t,spell,edit: Dictionary,expect: bool,reason: String) -> Dictionary:
	var choice := Compiler.compile(spell.data.source,true,{},[edit])
	t.check(choice.has("spell"),"within budget "+reason)
	if not choice.has("spell"): return {}
	var proof := balance.comparison(spell,choice.spell)
	if not proof.ok:
		t.check(false,"failed to run paired trials "+reason)
		return {}
	t.check(proof.base.horizon==proof.result.horizon and proof.base.rolls==proof.result.rolls and
		Draft._useful(edit,proof.base,proof.result)==expect,"matched observation "+reason)
	return proof

func _windows(t) -> void:
	var life := {"id":1,"field":"life"}
	for duration in ["brief","lasting"]:
		var dash := V.piece("field","fixed",V.PASSIVE,{"duration":duration,"aim":"radial","options":[{"kind":"dash","distance":120}]})
		var spell = X.compose(dash,[],[],"start_walking" if duration=="lasting" else "invoke").review
		var proof := _comparison(t,spell,life,false,duration)
		if proof.is_empty(): continue
		t.check(proof.base.travel==proof.result.travel and proof.base.avoided==proof.result.avoided and
			proof.base.id=="" and life not in _offer(t,spell),"no benefit from observing only the new spell for longer "+duration)
		var book := Book.new()
		book.reset(1,17)
		book.enter(1)
		t.check(book.issue(spell,1,proof.base).is_empty(),"diagnostic window cannot bind")
	var radius := {"id":1,"field":"radius"}
	var parent := V.piece("companion","orbit",V.PASSIVE,{"aim":"radial","duration":"medium"})
	var pulse := V.piece("field","fixed",V.touch(1,["damage"]),{"aim":"radial","duration":"brief"})
	var familiar := X.compose(parent,[V.child("after_half_second",pulse),V.child("sometimes_on_hit",pulse)])
	var support := V.piece("field","follow_owner",V.PASSIVE,{"aim":"radial","options":[{"kind":"restore","hp":4},Modes.mode("seeded")]})
	var random := X.compose(support,[V.child("on_cast",Modes.pulse(["damage"]))])
	for sample in [familiar,random]:
		t.check(sample.ok,"chance or random composition")
		if not sample.ok: continue
		var s = sample.review
		var after = Compiler.compile(s.data.source,true,{},[radius]).spell
		var key: String = after.data.draw_key
		var raw := balance.evaluate(after)
		var pair := _comparison(t,s,radius,false,"passive radius")
		if pair.is_empty(): continue
		t.check(pair.base.damage==pair.result.damage and pair.base.healing==pair.result.healing and
			pair.base.seen==pair.result.seen and pair.base.rolls==s.data.draw_key and pair.result.id=="","no new outcomes from re-rolling")
		t.check(key!=s.data.draw_key and after.data.draw_key==key and raw.rolls==key and raw==balance.evaluate(after),
			"pairing leaves real draws and normal cache intact")
		t.check(Draft._unused_radius(s.data,radius) and radius not in _offer(t,s,2),"suppress edits without a gameplay reader")

func _sanctuary(t) -> void:
	var part := V.piece("field","straight",V.PASSIVE,{"aim":"radial","options":[{"kind":"sanctuary","hp":2}]})
	var src: Dictionary = X.compose(part).review.data.source.duplicate(true)
	src.cast.cooldown = 60
	var spell = Compiler.compile(src).spell
	var radius := {"id":1,"field":"radius"}
	var proof := _comparison(t,spell,radius,true,"moving field occupancy")
	if proof.is_empty(): return
	t.check(radius in _offer(t,spell) and proof.base.healing==144 and proof.result.healing==190,"useful radius without contact rule")
	var larger = Compiler.compile(src,true,{},[radius]).spell
	for speed in [1,0,-1]:
		for sample in [spell,larger]:
			var w := World.new()
			w.hp = 20
			var rt := Runtime.new(sample,w)
			for i in 13:
				w.before = w.caster
				if i: w.caster.x += speed
				rt.step(i==0)
			var dist: int = 78-speed*12
			t.check(is_equal_approx(w.caster.distance_to(rt.bodies.values()[0].pos),float(dist))
				and w.hp==(22 if dist<=sample.data.effective.bodies[0].shape.radius else 20),
				"occupancy at boundary "+str(dist))
			rt.stop()

func run(t):
	_looks(t)
	_nested(t)
	_windows(t)
	_sanctuary(t)
	return true
