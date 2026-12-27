extends RefCounted
## Independent spell and enemy placements. Assert the payments themselves
## before asking the card checker. No trial world is supplied to the checker.
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
const P := preload("res://scripts/spells/UpgradeProof.gd")
const B := preload("res://scripts/spells/SpellBalancer.gd")
const W := preload("res://scripts/spells/UpgradeWitness.gd")
var balance := B.new()

func _definition(mode: String, at: int, interval: int) -> Dictionary:
	var width := 4
	var writers := [F.near(216,2), F.near(216,2,"strongest"), F.near(216,1,"largest")]
	var read := F.near(216,width)
	var minimum := 2
	var times := [2,4,at]
	var amounts := [1,1,1]
	var counter := mode in ["counter","add_twice","spend_count"]
	var delayed := mode in ["hit","late_spend","descendant"]
	var spend := mode in ["spend","late_spend"]
	match mode:
		"nested":
			# Evading the first three searches takes a stronger rival
			# in each of three distinct bands.
			writers = [F.near(120,1,"strongest"),F.near(172,2,"strongest"),
				F.near(240,3,"strongest"),F.near(74,1,"strongest")]
			amounts = [1,1,1,1]
			times = [2,4,6,at]
			minimum = 1
			read = F.near(120,2,"strongest")
		"mixed":
			writers = [F.near(216,2),F.near(216,2,"largest"),F.near(114,1,"strongest")]
		"third":
			# Two supports are needed, but the third early writer must
			# miss the same foe. Admitting every early writer hides this.
			writers = [F.near(216,3),F.near(216,2,"strongest"),F.near(216,2,"largest"),F.near(73)]
			amounts = [1,1,1,1]
			times = [2,4,6,at]
			minimum = 3
		"heavier","counter","spend_count":
			amounts = [2,2,1]
			minimum = 3
		"duplicate":
			writers.insert(1,writers[0].duplicate())
			amounts.append(1)
			times = [2,3,5,at]
			minimum = 3
		"repeat","add_twice": minimum = 3
		"redundant": writers[1] = writers[0].duplicate()
	var rules := [F.cast([F.launch()])]
	var packets := []
	for i in writers.size():
		var action: Dictionary
		if counter: action = {"kind":"add","channel":1,"amount":amounts[i]}
		else:
			packets.append(F.packet([{"kind":"mark","amount":amounts[i],"channel":1}]))
			action = F.apply(packets.size())
		var again := i==0 and mode in ["repeat","add_twice"]
		var clock := F.repeat_at(times[i],2,6) if again else F.repeat_at(times[i])
		rules.append(F.rule(1,"timer",writers[i],[action],writers[i].limit*(2 if again else 1),clock))
	var test := [] if spend else [{"kind":"amount" if counter else "mark","min":minimum,"channel":1}]
	var effects := [F.damage(1)]
	if spend: effects.append({"kind":"consume","amount":minimum,"channel":1})
	var delivery := F.repeat_at(10,2,interval,{"tests":[] if delayed else test})
	var rid := rules.size()+1
	var actions := [F.apply(packets.size()+1)]
	if mode=="spend_count": actions.push_front({"kind":"consume","amount":minimum,"channel":1})
	rules.append(F.rule(1,"timer",read,actions,read.limit*2,delivery))
	if delayed:
		packets.append(F.packet([F.damage(1)]))
		if mode=="descendant":
			rules.append(F.rule(-packets.size(),"hit",F.SUBJECT,[F.apply(packets.size()+1,"impact")],8,
				{"delay":3,"each":8}))
			packets.append(F.packet([F.damage(1)]))
		rules.append(F.rule(-packets.size(),"hit",F.SUBJECT,[F.apply(packets.size()+1,"impact")],8,
			{"tests":test,"delay":4,"each":8}))
	packets.append(F.packet(effects))
	var channel := F.channel("count" if counter else "mark",minimum,70,"victim")
	var raw := F.definition([{"kind":"point","life":58,"art":1}],packets,rules,{"channels":[channel]})
	return {"design":C.blank().merged(raw,true).merged({"style":F.STYLE},true),"edit":{"id":rid,"field":"gap"}}

func _fight(t,spell,mode: String,rotate: bool) -> Dictionary:
	var w := R.World.new()
	var hp := [800,1400,1100,670]
	if mode=="nested": hp = [590,760,965,1270]
	if mode=="mixed": hp = [1260,990,850,1680]
	for i in hp.size():
		w.add(i+1,w.caster+Vector2.RIGHT*[49,87,143,191][i],hp[i],i==1 and mode in ["mixed","third"])
	if mode=="mixed":
		w.direct(1,"shrink",Vector2.ZERO)
		w.direct(4,"shrink",Vector2.ZERO)
	var rt := R.new(spell,w)
	var bonus := []
	var first := []
	for tick in spell.data.bounds.last+2:
		if rotate:
			for i in hp.size():
				var f: Dictionary = w.foes[i+1]
				f.previous = f.pos
				f.pos = w.caster+Vector2.from_angle(i*TAU/4+tick*0.022)*[49,87,143,191][i]
		rt.step(tick==0)
		for e in rt.events:
			if e.kind!="payment": continue
			if e.payload==spell.data.effective.payloads.size(): bonus.append([tick,e.target])
			else: first.append([tick,e.target])
	var paid := []
	for i in hp.size(): paid.append(hp[i]-w.foes[i+1].hp)
	t.check(rt.fault=="" and not rt.stopped and rt.stats.casts==1 and not rt.roots and not rt.queue and not rt.statuses,"settlement "+mode)
	rt.stop()
	return {"paid":paid,"bonus":bonus,"parents":first}

func _pair(t,mode: String,when: int,keep: bool,second := false) -> void:
	var source := _definition(mode,when,28 if second else 22)
	var left := C.compile(source.design)
	var label := str([mode,when,second])
	if not left.has("spell"):
		t.check(false,label+" initial "+str(left.get("code")))
		return
	if second:
		var middle := C.evolve(left.spell,{},source.edit)
		t.check(middle.has("spell") and P._keeps_schedule(left.spell,middle.spell,source.edit,balance),"first advance remains useful "+label)
		left = middle
	var right := C.evolve(left.spell,{},source.edit)
	if not right.has("spell"):
		t.check(false,label+" advance "+str(right.get("code")))
		return
	for moving in [false,true]:
		var a := _fight(t,left.spell,mode,moving)
		var b := _fight(t,right.spell,mode,moving)
		var parents := 16 if mode=="descendant" else (8 if mode in ["hit","late_spend"] else 0)
		var total := 2 if mode in ["spend","spend_count","late_spend"] else (4 if mode=="redundant" else 3)
		t.check(a.parents.size()==parents and b.parents.size()==parents,label+" independent hits")
		t.check(a.bonus.size()==total and b.bonus.size()==total-int(not keep),label+" qualifying hits "+str([a,b]))
		t.check((a.paid==b.paid)==keep,label+" actual HP "+str([a.paid,b.paid]))
		if keep and a.bonus and b.bonus: t.check(b.bonus.back()[0]==a.bonus.back()[0]-6,label+" earlier payment")
	t.check(P._keeps_schedule(left.spell,right.spell,source.edit,balance)==keep,label+" interval availability")

func _frontier(t) -> void:
	# Exercise the encounter planner directly. This synthetic maximum
	# search isn't a claim that the price checker would fund the graph.
	var d: Dictionary = _definition("hit",27,22).design
	var stop := B.Cancellation.new()
	stop.cancel()
	var cancelled := W.encounters(d,0,stop)
	t.check(not cancelled.complete and cancelled.layouts.is_empty(),"never use partial cancelled evidence")
	var gate: Dictionary = W._gates(d,0)[0]
	var clock := W._clock(d,5,gate.origins)
	t.check(clock.check==32 and clock.last==36,"check at hit, pay later")
	d.rules[3].at = 34
	var supply := W._supply(d,gate,5)
	t.check(supply.weights[gate.writers[2]]==Vector2i(0,1),"a late mark can refresh but cannot enable the hit")
	d = _definition("repeat",27,22).design
	gate = W._gates(d,0)[0]
	supply = W._supply(d,gate,4)
	t.check(supply.weights[gate.writers[0]]==Vector2i(2,2),"count both earlier additions")
	d.rules = [d.rules[0]]
	for order in ["strongest","largest","smallest"]:
		for limit in range(1,4):
			d.rules.append(F.rule(1,"timer",F.near(75+42*limit,limit,order),[F.apply()],limit,F.repeat_at(d.rules.size())))
	var test := [{"kind":"mark","min":1,"channel":1}]
	var read := F.rule(1,"timer",F.near(64),[F.apply(4)],2,F.repeat_at(10,2,22,{"tests":test}))
	d.rules.append(read)
	var overflow := W.encounters(d,0)
	t.check(not overflow.complete and overflow.layouts.is_empty(),"no acceptance from clipped rank partitions")
	read.tests = []
	var plain := W.encounters(d,0)
	t.check(plain.complete and plain.layouts.is_empty(),"unrelated timers do not inherit the limit")

func run(t):
	_frontier(t)
	for mode in ["nested","mixed","third","heavier","counter","duplicate","repeat","add_twice","spend","spend_count","hit"]:
		_pair(t,mode,26,true)
		_pair(t,mode,27,false)
	_pair(t,"redundant",27,true)
	_pair(t,"hit",26,true,true)
	_pair(t,"hit",27,false,true)
	# Spend on delivery vs an eligibility check at a delayed parent's hit.
	_pair(t,"late_spend",29,true)
	_pair(t,"late_spend",31,false)
	_pair(t,"descendant",28,true)
	_pair(t,"descendant",30,false)
	return true
