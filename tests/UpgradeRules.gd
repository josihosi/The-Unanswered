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

func run(t):
	_looks(t)
	_nested(t)
	return true
