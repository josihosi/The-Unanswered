extends RefCounted
## Compare what each pulse actually buys. Test the middle ordinal as well
## as the last, a delayed descendant and two rules due on the same tick.
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
const Trace := preload("res://scripts/spells/UpgradeTrace.gd")
const Proof := preload("res://scripts/spells/UpgradeProof.gd")
const B := preload("res://scripts/spells/SpellBalancer.gd")
var balance := B.new()

func _example(reset: int, dependent: bool, late_reset: bool, mode: String) -> Dictionary:
	var mark := {"kind":"point","life":72,"art":1}
	var bodies := [mark]
	var spells := [F.packet([F.damage(2)])]
	var rules := [F.cast([F.launch()])]
	var shift := 3 if dependent else 0
	var close := F.rule(1,"timer",F.SELF,[{"kind":"phase","ref":"source","value":1}],1,F.repeat_at(31 if dependent else 27))
	var resume := F.rule(1,"timer",F.SELF,[{"kind":"phase","ref":"source","value":0}],1,F.repeat_at(reset+shift))
	var clock := F.rule(1,"timer",F.near(180),[F.apply()],4,F.repeat_at(8,4,17))
	var tests := [{"kind":"phase","value":0}]
	if not dependent: clock.tests = tests
	rules.append_array([close,clock,resume] if late_reset else [close,resume,clock])
	if dependent:
		spells.append(F.packet([F.damage(1)]))
		rules.append(F.rule(-1,"hit",F.SUBJECT,[F.apply(2,"impact")],4,{"tests":tests,"delay":3,"each":4}))
	if mode!="":
		for rule in rules: rule.branch = {"mode":mode,"slot":2}
		var id := spells.size()+1
		bodies.append(mark.duplicate())
		spells.append(F.packet([F.damage(3)]))
		for other in [F.cast([F.launch(2)]),F.rule(2,"timer",F.near(180),[F.apply(id)],4,F.repeat_at(8,4,17))]:
			other.branch = {"mode":mode,"slot":1}
			rules.append(other)
	var d := C.blank().merged(F.definition(bodies,spells,rules,{"cooldown":180}),true)
	d.style = F.STYLE
	return d

func _play(t,spell,slot: int) -> Dictionary:
	var w := R.World.new()
	w.add(1,w.caster+Vector2(96,0),1000)
	var rt := R.new(spell,w)
	rt.receipts = Trace.new()
	rt.receipts.begin()
	var count := slot if spell.data.choice.get("mode")=="sequence" else 1
	if spell.data.choice.get("mode")=="manual": rt.manual = slot
	if spell.data.choice.get("mode")=="seeded":
		for n in 64:
			w.run_seed = n
			if rt.next_slot()==slot: break
	var start: int = spell.data.cooldown*(count-1)
	var times := {1:[],2:[],3:[]}
	for i in start+spell.data.bounds.last+2:
		rt.step(i==0 or i==start)
		for e in rt.events:
			if e.kind=="payment" and i>=start: times[int(e.amount)].append(i-start)
	t.check(rt.stats.casts==count and not rt.stopped and rt.fault=="" and not rt.roots and not rt.queue,"complete casts")
	var data := {"times":times,"trace":rt.receipts.totals}
	rt.stop()
	return data

func _compare(t,reset: int,dependent := false,late_reset := false,mode := "") -> void:
	var label := str([reset,dependent,late_reset,mode])
	var d := _example(reset,dependent,late_reset,mode)
	var old := C.compile(d)
	var change := {"id":3 if late_reset else 4,"field":"gap"}
	var new := C.compile(d,true,{},[change])
	t.check(old.has("spell") and new.has("spell"),"funded "+label+" "+str([old.get("code"),new.get("code")]))
	if not old.has("spell") or not new.has("spell"): return
	var slot := 0 if mode=="" else 2
	var a := _play(t,old.spell,slot)
	var b := _play(t,new.spell,slot)
	var expected := reset<30 or (reset==30 and not late_reset)
	t.check(a.times[2]==[8,25,42,59],"original moments "+label)
	t.check(b.times[2]==([8,19,30,41] if expected or dependent else [8,19,41]),"primary pulse "+label+" "+str(b.times))
	if dependent:
		t.check(a.times[1]==[11,28,45,62] and b.times[1]==([11,22,33,44] if expected else [11,22,44]),"child payments "+label+" "+str([a.times,b.times]))
	t.check(Trace.preserved(a.trace,b.trace,false),"same operations despite changed firing "+label)
	t.check(Trace.preserves_firings(a.trace,b.trace)==expected,"actual ordinals "+label)
	t.check(Proof._keeps_schedule(old.spell,new.spell,change,balance)==expected,"independent stationary check "+label)
	t.check(old.spell.data.effective==d and new.spell.data.effective.rules[change.id-1].gap==11,"pure interval edit "+label)
	if mode!="":
		t.check(_play(t,new.spell,1).times[3]==[8,25,42,59],"no change to other branch "+label)

func _first_repeat(t, gate: int) -> void:
	# An extra paid pulse must not suppress a previously paid action
	# just because the original spell had no repeated rule at all.
	var on := {"kind":"phase","ref":"source","value":1}
	var off := {"kind":"phase","ref":"source","value":0}
	var reset := F.repeat_at(gate,1,0,{"tests":[{"kind":"phase","value":0}]})
	var raw := F.definition([{"kind":"point","life":60,"art":1}],[F.packet([F.damage(2)]),F.packet([F.damage(3)])],
		[F.cast([F.launch()]),F.rule(1,"timer",F.near(160),[F.apply(),on],1,F.repeat_at(20)),
		F.rule(1,"timer",F.SELF,[off],1,F.repeat_at(30)),F.rule(1,"timer",F.near(160),[F.apply(2)],1,reset)])
	var original := C.blank().merged(raw,true).merged({"style":F.STYLE},true)
	var edit := {"id":2,"field":"pulse"}
	var base := C.compile(original)
	var extra := C.compile(original,true,{},[edit])
	t.check(base.has("spell") and extra.has("spell"),"new pulse is independently affordable "+str(extra.get("code")))
	if not base.has("spell") or not extra.has("spell"): return
	var a := _play(t,base.spell,0)
	var b := _play(t,extra.spell,0)
	t.check(a.times[3]==[gate] and b.times[2]==[20,40] and b.times[3]==([gate] if gate<40 else []),"other timer actual payment "+str([gate,b.times]))
	t.check(Proof._keeps_schedule(base.spell,extra.spell,edit,balance)==(gate<40),"preserve separate clock on first extra pulse")

func run(t):
	for gate in [39,40,41]: _first_repeat(t,gate)
	for reset in [29,30,31]:
		_compare(t,reset)
		_compare(t,reset,true)
	_compare(t,30,false,true)
	for mode in ["sequence","manual","seeded"]:
		for reset in [30,31]: _compare(t,reset,true,false,mode)
	return true
