extends RefCounted
## Reachable economic counts and conservative runtime quotas have distinct
## jobs. Exercise both on independently specified combat outcomes.
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const W := preload("res://scripts/spells/Battlefield.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
var t

func _source(body: Dictionary, rules: Array, amount := 1, cd := 120) -> Dictionary:
	var d := F.definition([body],[F.packet([F.damage(amount)])],rules,{"cooldown":cd})
	return C.blank().merged(d,true).merged({"style":F.STYLE},true).duplicate(true)

func _price(d: Dictionary, points: int, damage: int) -> Dictionary:
	var q := C.price_preview(d)
	t.check(q.has("bounds"),"valid delivery "+str(q.get("code","")))
	if not q.has("bounds"): return {}
	var b: Dictionary = q.bounds
	var sum := 0
	for line in b.costs:
		sum += line[1]
		t.check(b.rules[line[0]-1].power==line[1],"rule includes its repeat and guidance costs")
	t.check(sum==points and b.power==points and b.damage==damage and b.reserved_damage>=damage,
		"price %d damage %d got %d/%d"%[points,damage,sum,b.damage])
	return b

func _fire(d: Dictionary, expected: int) -> void:
	var c := C.compile(d)
	t.check(c.has("spell"),"deliverable after final validation")
	if not c.has("spell"): return
	var w := W.new()
	w.run_seed = 73
	w.add(1,w.caster+Vector2.RIGHT*145,1000,true)
	var rt := R.new(c.spell,w)
	for tick in c.bounds.last+2: rt.step(tick==0)
	t.check(not rt.stopped and rt.fault=="" and rt.roots.is_empty() and rt.queue.is_empty() and
		rt.stats.casts==1 and rt.stats.attempt==expected and w.foes[1].hp==1000-expected,
		"scheduled payments and clean drain "+str([rt.stats.damage,expected,rt.fault]))
	rt.stop()

func _rank() -> void:
	for order in ["nearest","strongest","largest","smallest"]:
		for pick in [false,true]:
			var aim := {"heading":"toward" if pick else order}
			var cast := F.rule(0,"cast",F.near(480,1,order) if pick else F.SELF,
				[F.make(1,aim.merged({"count":6,"spread":5})),F.make(1,aim)])
			var d := _source(F.SHOT,[cast,F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE],7)],1,60)
			_price(d,7 if order=="nearest" else 14,7)
			d.payloads[0].effects[0].amount = 2
			if order=="nearest": _price(d,14,14)
			else:
				var over := C.price_preview(d)
				t.check(over.get("code")=="OVER_POWER" and over.used==21 and over.contributors==[[2,21]],"both ranked routes pay once")
	# Only the launcher using the ranked reference acquires by rank.
	var mixed := F.rule(0,"cast",F.near(300,1,"strongest"),[F.make(1,{"heading":"toward"}),F.make(1)])
	var d := _source(F.SHOT,[mixed,F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,[F.apply()],3)])
	var bill := _price(d,4,3)
	if bill.has("rules"): t.check(bill.rules[2].ranked==1,"one of three uses of the same body")
	_fire(d,3)

func _delivery() -> void:
	for seek in [false,true]:
		var path := {"kind":"seek","speed":390,"turn":540,"reach":480} if seek else {"kind":"line","speed":390}
		var shot := F.mobile(F.SHOT,84,path,{"shape":F.disk(15)})
		for event in ["contact","stay"]:
			for ceiling in [1,7]:
				var cast := F.cast([F.make(1)])
				cast.quota = ceiling
				var d := _source(shot,[cast,F.rule(1,event,F.SUBJECT,[F.apply()],7,{"each":7})],1,90)
				var bill := _price(d,20 if seek else 13,7)
				if bill.has("rules"): t.check(bill.rules[1].pierces==6,"one shot, six additional contacts")
				_fire(d,7)
				if seek:
					d.payloads[0].effects[0].amount = 3
					var over := C.price_preview(d)
					t.check(over.get("code")=="OVER_POWER" and over.used==34 and over.contributors==[[2,34]],"all costs explained on rejection")
	for n in [1,3]:
		for each in [1,6]:
			var timer := F.rule(1,"timer",F.near(300),[F.apply()],6,{"at":12,"repeat":n,"each":each,"gap":24 if n>1 else 0})
			var d := _source(F.ACTOR,[F.cast([F.make(1)]),timer],4,60)
			var bill := _price(d,1+4*n,4*n)
			if bill.has("rules"): t.check(bill.rules[1].quota==mini(6,n*each) and bill.rules[1].priced==n,"unchanged reserve, scheduled pulses")
			_fire(d,4*n)

func _receipts() -> void:
	for level in [0,1,3]:
		for repeat in [1,2]:
			var hit := F.rule(-1,"hit",F.SUBJECT,[F.apply()],6,{"delay":1,"tests":[{"kind":"generation","max":level}],
				"each":6,"repeat":repeat,"gap":6 if repeat>1 else 0})
			var d := _source(F.SHOT,[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()]),hit],3)
			var count := 1
			for i in level+1: count = mini(7,1+repeat*count)
			var b := _price(d,3*count,3*count)
			if b.has("rules"): t.check(b.reserved_damage==21 and b.rules[2].quota==6,"recursive capacity preserved")
			_fire(d,3*count)
			d.rules[2].tests.clear()
			t.check(C.price_preview(d).get("code")=="CYCLE","unbounded feedback is still illegal")
	for scale in [25,100,125,150]:
		var d := _source(F.SHOT,[F.cast([F.make(1)]),F.rule(1,"spawn",F.near(300,6),[F.apply()],6)])
		d.payloads[0].scale = scale
		_price(d,6,6)
		_fire(d,1)
	t.check(C.C.damage_units(7,100,25,2)==10 and C.C.damage_units(0,100,25,2)==0,"spent stacks use the same integer arithmetic")

func run(runner):
	t = runner
	_rank()
	_delivery()
	_receipts()
	return true
