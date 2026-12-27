extends RefCounted
## A target can qualify only at the intersection of several searches.
## Measure HP and individual hit times on independent, hand-placed foes.
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
const P := preload("res://scripts/spells/UpgradeProof.gd")
const B := preload("res://scripts/spells/SpellBalancer.gd")
const W := preload("res://scripts/spells/UpgradeWitness.gd")
const DIST := [53,103,176]
const HP := [305,472,646]
var balance := B.new()

func _graph(mode: String, gate: int, gap := 24) -> Dictionary:
	# The first search admits the two farther, tougher foes. The nearer
	# pair can qualify for the second channel. Foe 1 needs the late dose.
	var delayed := mode in ["listener","split","nested","delivery","origins"]
	var tags := []
	var channels := []
	var tests := []
	var rules := [F.cast([F.launch()])]
	var searches := [F.near(237,2,"strongest"),F.near(136,2,"strongest")]
	if mode=="distance": searches[1] = F.near(226,2)
	if mode=="broad": searches[1].radius = 237
	if mode in ["three","copies"]: searches.append(F.near(126,2))
	if mode=="copies": searches[2] = searches[1].duplicate()
	for i in searches.size():
		var count := i==1 and mode=="count"
		var qty := i+1
		channels.append(F.channel("count" if count else "mark",qty,82,"victim"))
		tests.append({"kind":"amount" if count else "mark","min":qty,"channel":i+1})
		var action := {"kind":"add","amount":qty,"channel":i+1}
		if not count:
			tags.append(F.packet([{"kind":"mark","amount":qty,"channel":i+1}]))
			action = F.apply(tags.size())
		rules.append(F.rule(1,"timer",searches[i],[action],2,F.repeat_at(2+i*3)))
	var burst := F.near(237,3,"strongest")
	rules.append(F.rule(1,"timer",burst,[F.apply()],3,F.repeat_at(gate)))
	if mode=="reverse": tests.reverse()
	var effects := [F.damage(1)]
	if mode=="delivery":
		tests.remove_at(0)
		effects.append({"kind":"consume","amount":1,"channel":1})
	var leading := []
	if mode=="split": leading.append(tests.pop_back())
	var change := {"id":rules.size()+1,"field":"gap"}
	rules.append(F.rule(1,"timer",burst,[F.apply(tags.size()+1)],6,
		F.repeat_at(13,2,gap,{"tests":leading if delayed else tests})))
	if delayed:
		tags.append(F.packet([F.damage(1)]))
		if mode=="origins":
			rules.append(F.rule(1,"timer",F.near(223,1,"strongest"),[F.apply(tags.size())],1,F.repeat_at(9)))
		if mode=="nested":
			rules.append(F.rule(-tags.size(),"hit",F.SUBJECT,[F.apply(tags.size()+1,"impact")],6,{"delay":3,"each":6}))
			tags.append(F.packet([F.damage(1)]))
		rules.append(F.rule(-tags.size(),"hit",F.SUBJECT,[F.apply(tags.size()+1,"impact")],7,
			{"tests":tests,"delay":4,"each":7}))
	tags.append(F.packet(effects))
	var raw := F.definition([{"kind":"point","art":1,"life":64}],tags,rules,{"channels":channels})
	return {"edit":change,"graph":C.blank().merged(raw,true).merged({"style":F.STYLE},true)}

func _fight(t, spell, moving: bool) -> Dictionary:
	var w := R.World.new()
	for i in 3: w.add(i+1,w.caster+Vector2.RIGHT*DIST[i],HP[i])
	var rt := R.new(spell,w)
	var bonus := []
	var lead := []
	for tick in spell.data.bounds.last+2:
		if moving:
			for i in 3:
				var f: Dictionary = w.foes[i+1]
				f.previous = f.pos
				f.pos = w.caster+Vector2.from_angle(i*TAU/3+tick*0.021)*DIST[i]
		rt.step(tick==0)
		for e in rt.events:
			if e.kind!="payment": continue
			if e.payload==spell.data.effective.payloads.size(): bonus.append([tick,e.target])
			else: lead.append([tick,e.target])
	var loss := []
	for i in 3: loss.append(HP[i]-w.foes[i+1].hp)
	t.check(rt.fault=="" and rt.stats.casts==1 and not rt.stopped and not rt.roots and not rt.queue and not rt.statuses,"complete separate payment run")
	rt.stop()
	return {"loss":loss,"bonus":bonus,"lead":lead}

func _compare(t,mode: String,gate: int,keep: bool,again := false) -> void:
	var s := _graph(mode,gate,30 if again else 24)
	var label := str([mode,gate,again])
	var prev := C.compile(s.graph)
	if not prev.has("spell"):
		t.check(false,"compile "+label+str(prev.get("code")))
		return
	if again:
		var first := C.evolve(prev.spell,{},s.edit)
		t.check(first.has("spell") and P._keeps_schedule(prev.spell,first.spell,s.edit,balance),"safe first choice "+label)
		prev = first
	var edit := C.evolve(prev.spell,{},s.edit)
	if not edit.has("spell"):
		t.check(false,"edit "+label+str(edit.get("code")))
		return
	for moving in [false,true]:
		var a := _fight(t,prev.spell,moving)
		var b := _fight(t,edit.spell,moving)
		var leads: int = {"listener":6,"split":4,"nested":12,"delivery":6,"origins":7}.get(mode,0)
		var start: Array = {"split":[2,2,0],"nested":[4,4,4],"origins":[2,2,3]}.get(mode,
			[2,2,2] if leads else [0,0,0])
		var totals := [0,2,2] if mode=="broad" else [1,2,0]
		var expected := totals.duplicate()
		if not keep:
			expected[0] = 0
			# The first spend used foe 2's mark as well. It needs a refill.
			if mode=="delivery": expected[1] = 1
		t.check(a.lead.size()==leads and b.lead.size()==leads,"preserve primary hits "+label)
		for i in 3:
			t.check(a.bonus.filter(func(e):return e[1]==i+1).size()==totals[i] and
				b.bonus.filter(func(e):return e[1]==i+1).size()==expected[i],"qualifying hits "+label+str(i))
			t.check(a.loss[i]==start[i]+totals[i] and b.loss[i]==start[i]+expected[i],"recipient HP "+label+str(i))
		if keep and a.bonus and b.bonus: t.check(a.bonus.back()[0]-b.bonus.back()[0]==6,"earlier payoff "+label)
	t.check(P._keeps_schedule(prev.spell,edit.spell,s.edit,balance)==keep,"timing offer "+label)

# Structural checks only. The separate combat fixtures above go through
# the compiler. Here we also supply incomplete selection graphs directly.
func _isolation(t):
	var d: Dictionary = _graph("listener",32).graph
	var token := B.Cancellation.new()
	token.cancel()
	var result := W.encounters(d,0,token)
	t.check(not result.complete and not result.layouts,"discard interrupted conjunctions")
	var r: Dictionary = d.rules[-1]
	var hit: Dictionary = d.rules[-2]
	hit.select = F.SUBJECT
	hit.event = "contact"
	result = W.encounters(d,0)
	t.check(not result.complete and not result.layouts,"withhold unresolved joint origin")
	var second := r.duplicate(true)
	second.tests = [r.tests.pop_back()]
	d.rules.append(second)
	t.check(W.encounters(d,0).complete,"sibling listeners do not form a conjunction")
	d.rules.pop_back()
	r.tests += second.tests
	d.channels[1] = F.channel("count",2,82,"root")
	d.rules[2].actions = [{"kind":"add","channel":2,"amount":2}]
	r.tests[1].kind = "amount"
	t.check(W.encounters(d,0).complete,"a shared counter cannot constrain the same foe")
	# Same channel numbers can be reused by two mutually exclusive
	# casts. Compare the whole-spell tables to both individual slots.
	d = _graph("direct",32).graph
	var alt: Dictionary = _graph("direct",30).graph
	var count: int = d.rules.size()
	for item in d.rules: item.branch = {"mode":"sequence","slot":1}
	for item in alt.rules:
		item.branch = {"mode":"sequence","slot":2}
		if item.source==1: item.source = 2
		for a in item.actions:
			if a.has("body"): a.body += 1
			if a.has("payload"): a.payload += d.payloads.size()
	d.bodies += alt.bodies
	d.payloads += alt.payloads
	d.rules += alt.rules
	var combined := C.compile(d)
	t.check(combined.has("spell"),"compile the two sequence branches "+str(combined.get("code")))
	if not combined.has("spell"): return
	var both := W._gates(d,0)
	t.check(both.size()==4,"separate channel spaces per cast")
	for slot in [1,2]:
		var edit := {"field":"gap","id":slot*count}
		var changed := C.evolve(combined.spell,{},edit)
		t.check(changed.has("spell") and P._keeps_schedule(combined.spell,changed.spell,edit,balance)==(slot==2),
			"independent interval decision per cast "+str(slot))
		var active := W._gates(d,slot)
		t.check(active.size()==2,"two needs on one active branch")
		for group in active:
			var index := both.find_custom(func(g):return g.need==group.need and g.channel==group.channel)
			t.check(index>=0 and both[index].supply==group.supply and group.supply.keys().all(
				func(id):return (id<count)==(slot==1)),"no contributions borrowed between branches")

func run(t):
	_isolation(t)
	for mode in ["direct","reverse","count","distance","listener","split","origins","copies","three"]:
		_compare(t,mode,31,true)
		_compare(t,mode,32,false)
	_compare(t,"broad",32,true)
	_compare(t,"listener",31,true,true)
	_compare(t,"listener",32,false,true)
	# The eligibility check on the *next* hit and the payment-time spend
	# have different last useful ticks, even when both awards are delayed.
	_compare(t,"nested",34,true)
	_compare(t,"nested",35,false)
	_compare(t,"delivery",35,true)
	_compare(t,"delivery",36,false)
	return true
