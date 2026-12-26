extends RefCounted
## Synthetic decisions, never suggestions for the remote model. Require an
## effect in the resolver and contrast the nearest wrong interpretation.
const V := preload("res://tests/ActionFlow.gd")
const R := preload("res://tests/WishFlow.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const A := preload("res://tests/ArenaCase.gd")
const Observer := preload("res://scripts/spells/ActionWitness.gd")
var t

static func setup(clauses: Array, proposal: Dictionary, assigns: Array, profile := "lasting", avoid := []) -> Dictionary:
	var words := R.packet_for(R.read(clauses,avoid))
	var read := D.Reading.accept(words,"Fictional arena")
	if read.has("code"): return {"ok":false,"feedback":read}
	var first := D.interpreted(V.Compiler.blank(),{},0,"sketch_action",proposal.merged({"bind_parts":assigns}),{},read.facts)
	if not first.ok: return first
	return D.edit(first.draft,first.plan,1,"compose_action",V.selection(profile,first.plan.actions.then.size()),{})

func _test(s: Dictionary, label: String) -> bool:
	t.check(s.ok,label+" "+str(s.feedback.get("code","")))
	return s.ok

func _reach() -> void:
	var shot := V.act("projectile","seek",["hurt"],"nothing",{"traits":["grow_after_hit"],"toward":"right"})
	var clause := R.clause("creation","extend","any","hit_streak_until_miss","repeated")
	var plan := setup([clause],V.sketch(shot),[1],"quick")
	if not _test(plan,"bound reach"): return
	var w := World.new()
	var rt := Runtime.new(plan.review,w)
	rt.monitor = Observer.new()
	w.add(1,w.caster+Vector2.RIGHT*56,1000)
	var witness := rt.monitor
	var lengths := []
	var resets := 0
	for distance in [64,120,300,120]:
		var tip := 0.0
		w.foes[1].pos = w.caster+Vector2.RIGHT*distance
		w.foes[1].previous = w.foes[1].pos
		for tick in rt.spell.cooldown:
			rt.step(tick==0)
			for event in rt.events:
				if event.kind=="miss_reset": resets += 1
			for b in rt.bodies.values(): tip = maxf(tip,b.pos.distance_to(w.caster))
		lengths.append(roundi(tip))
	var learned := M.assess(R.read([clause]),witness.result())
	t.check(lengths==[96,108,120,96] and resets==1 and learned.unconfirmed.is_empty(),"hit reach, hit again, miss, reset "+str([lengths,resets,learned]))
	rt.stop()

func _impulse() -> bool:
	var a := A.new(t)
	var article := V.sketch(V.act("sweep","natural",["fear_this_object"],"nothing",{"toward":"right"}))
	var clause := R.clause("foe","be_pushed","hero","on_contact")
	var wish := R.read([clause],["damage"])
	if not await a.begin("events/physical",{"compact":R.flow(wish,article,["met"],"wide")}): return false
	a.rt.monitor = Observer.new()
	var foe = a.unit(1,Vector2.RIGHT*55)
	var start: Vector2 = foe.global_position
	var boss = a.unit(2,Vector2.RIGHT*116,100,true)
	await a.finish()
	var facts: Dictionary = a.rt.monitor.result()
	t.check(a.events("fear").is_empty() and a.events("push").size()==1 and foe.global_position.distance_to(a.origin)>start.distance_to(a.origin)+29,"the victim moves away from the player without fear")
	t.check(foe.hp==100 and boss.global_position==a.origin+Vector2.RIGHT*116 and a.rt.stats.control==0,"no implicit harm, boss shove or control")
	t.check(M.assess(wish,facts).unconfirmed.is_empty() and M.assess(R.read([R.clause("foe","flee","hero")]),facts).unconfirmed==[1],"physical impulse and retreat remain different observations")
	return true

func _dose() -> bool:
	var a := A.new(t)
	var article := V.sketch(V.act("projectile","seek",["hurt"]))
	var wish := R.read([R.clause("foe","poison")])
	if not await a.begin("events/doses",{"compact":R.flow(wish,article,["met"])}): return false
	a.rt.monitor = Observer.new()
	var foe = a.unit(1,Vector2.RIGHT*55)
	while a.events("hit").is_empty() and a.rt.tick<40: await a.step()
	t.check(foe.hp==100,"no immediate damage substituted")
	for gap in 4:
		for k in 15: await a.step()
		t.check(foe.hp==100-2*(gap+1),"metered dose "+str(gap))
	await a.finish()
	var proof: Dictionary = a.rt.monitor.result()
	t.check(M.assess(wish,proof).unconfirmed.is_empty() and M.assess(R.read([R.clause("foe","burn")]),proof).unconfirmed==[1],"poison needs an actual toxic payment")
	var appearance := V.sketch(V.act("area","stay_here",["slow"]))
	var plain := V.build(appearance)
	if _test(plain,"palette control"):
		var w := World.new()
		var idle := Runtime.new(plain.review,w)
		idle.monitor = Observer.new()
		w.add(1,w.caster,50)
		for i in 90: idle.step(i==0)
		t.check(M.assess(wish,idle.monitor.result()).unconfirmed==[1] and w.foes[1].hp==50,"a slow cannot confirm poison")
		idle.stop()
	return true

func _life() -> bool:
	var source := V.act("familiar","stay_here")
	var result := V.act("area","stay_here",["slow"])
	var article := V.sketch(source,[V.after("after_half_second",result)])
	var wish := R.read([R.clause("creation","vulnerable"),R.clause("creation","change_form","any","if_survives")])
	for lethal in [false,true]:
		var a := A.new(t)
		if not await a.begin("events/survive-"+str(lethal),{"compact":R.flow(wish,article,["met","met"],"quick",[1,2])}): return false
		a.rt.monitor = Observer.new()
		var foe = a.unit(1,Vector2.RIGHT*20)
		foe.damage_timer = 0
		foe.damage = 8 if lethal else 0
		await a.finish()
		var outcome := M.assess(wish,a.rt.monitor.result(),[1,2])
		t.check(a.ticks("destroyed")==([31] if lethal else []) and a.ticks("slow")==([] if lethal else [49]),"changing form requires survival "+str([a.ticks("destroyed"),a.ticks("slow")]))
		t.check(outcome.unconfirmed==([2] if lethal else []),"HP and expiry linked to the same actor "+str(outcome))
	return true

func run(runner) -> bool:
	t = runner
	_reach()
	if not await _impulse(): return false
	if not await _dose(): return false
	return await _life()
