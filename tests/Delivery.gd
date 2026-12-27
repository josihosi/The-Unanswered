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

# A child can point along the incoming angle or explicitly pick another.
# Keep the same bodies and the same two targets on opposite axes.
func _inherited() -> void:
	var stop := F.mobile(F.SHOT,1,{"kind":"fixed"})
	for mode in ["strongest","toward","nearest","aim","mixed"]:
		for reset in ["tangent","nearest","strongest"]:
			var origins := [F.make(2,{"heading":"nearest" if mode=="mixed" else mode})]
			if mode=="mixed": origins.append(F.make(2,{"heading":"toward"}))
			var n := origins.size()
			var send := F.rule(0,"cast",F.near(270,1,"strongest"),origins)
			var via := F.rule(2,"spawn",F.SELF,[F.make(3,{"heading":"tangent"}),F.RETIRE],n)
			var out := F.rule(3,"spawn",F.SELF,[F.make(1,{"heading":reset,"count":2,"spread":5}),F.RETIRE],n)
			var hit := F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE],2*n)
			var d := _source(F.SHOT,[send,via,out,hit])
			d.bodies.append_array([stop,stop])
			var ranked := 0
			if reset=="strongest": ranked = 2*n
			elif reset=="tangent" and mode in ["strongest","toward","mixed"]: ranked = 2
			var bill := _price(d,2*n+ranked,2*n)
			if not bill.is_empty():
				t.check(bill.rules[-1].ranked==ranked and bill.rules[-1].pierces==0,"ranked subset "+mode+" "+reset)
			var c := C.compile(d)
			t.check(c.has("spell"),"two independent retiring carriers")
			if not c.has("spell"): continue
			var w := W.new()
			w.add(1,w.caster+Vector2.RIGHT*90,100)
			w.add(2,w.caster+Vector2.UP*144,200)
			var rt := R.new(c.spell,w)
			for tick in c.bounds.last+2: rt.step(tick==0)
			t.check(rt.fault=="" and rt.roots.is_empty() and w.foes[1].hp==100-2*n+ranked and w.foes[2].hp==200-ranked,
				"actual heading "+mode+" "+reset+" "+str([w.foes[1].hp,w.foes[2].hp]))
			rt.stop()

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

	# A shot that has only one possible victim cannot pierce several
	# enemies under the once policy. Every paid touch here needs its
	# own real shot, even when the safety quota permits twelve touches.
	for each in [1,4]:
		var body := F.mobile(F.SHOT,24,{"kind":"fixed"},{"only_victim":true})
		var cast := F.rule(0,"cast",F.near(300),[F.make(1,{"count":3,"at":"target","frame":"target"})])
		var d := _source(body,[cast,F.rule(1,"contact",F.SUBJECT,[F.apply()],12,{"each":each,"policy":"once"})])
		var bill := _price(d,3,3)
		if bill.has("rules"): t.check(bill.rules[1].pierces==0 and bill.rules[1].quota==3*each,"no phantom pierce")
		_fire(d,3)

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

func _saved() -> void:
	for replace in ["none","nearest","guarded","repeat"]:
		var slots := [F.channel("handle"),F.channel("handle")]
		var rules := [F.rule(0,"cast",F.near(300,1,"strongest"),[F.store(1,"target")])]
		if replace=="repeat":
			rules[0].merge({"repeat":2,"gap":12,"quota":2},true)
		elif replace!="none":
			var write := F.rule(0,"cast",F.near(300),[F.store(1,"target")])
			if replace=="guarded": write.condition = "injured"
			rules.append(write)
		rules.append(F.cast([F.store(2,"slot1")]))
		rules.append(F.rule(0,"cast",{"kind":"stored","channel":2},[F.make(1,{"heading":"toward"})]))
		rules.append(F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE]))
		var d := _source(F.SHOT,rules,2)
		d.channels = slots
		_price(d,2 if replace=="nearest" else 3,2)
		var c := C.compile(d)
		t.check(c.has("spell"),"forwarded handle")
		if not c.has("spell"): continue
		for injured in [false,true]:
			var w := W.new()
			if injured: w.hp -= 5
			w.add(1,w.caster+Vector2.RIGHT*90,100)
			w.add(2,w.caster+Vector2.UP*144,200)
			var rt := R.new(c.spell,w)
			for tick in c.bounds.last+2: rt.step(tick==0)
			var right: bool = replace=="nearest" or replace=="guarded" and injured
			t.check(rt.fault=="" and w.foes[1].hp==(98 if right else 100) and w.foes[2].hp==(200 if right else 198),
				"two saved reads and actual overwrite "+replace+str(injured))
			rt.stop()

func _relays() -> void:
	var carrier := F.mobile(F.SHOT,84,{"kind":"seek","speed":390,"turn":540,"reach":480},{"shape":F.disk(15)})
	var child := F.mobile(F.SHOT,1,{"kind":"fixed"})
	for copies in [1,2]:
		var rules := [F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,
			[F.make(2,{"at":"target","heading":"radial","count":copies})],4,{"each":4}),
			F.rule(2,"spawn",F.near(24),[F.apply(),F.RETIRE],4*copies)]
		var d := _source(carrier,rules,1)
		d.bodies.append(child)
		var q := _price(d,7+4*copies,4*copies)
		if q.has("power"):
			t.check(q.rules[1].pierces==3 and q.rules[1].guided==4 and q.rules[2].priced==4*copies,"shared guided contact, separately paid children")
		_fire(d,4*copies)
	# The child can make a real new choice after the first victim dies.
	for order in ["nearest","strongest"]:
		var rules := [F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,[F.make(2,{"at":"target","heading":"radial"}),F.apply(),F.RETIRE]),
			F.rule(2,"spawn",F.near(36,1,order),[F.apply(),F.RETIRE])]
		var d := _source(carrier,rules)
		d.bodies.append(child)
		_price(d,3+int(order=="strongest"),2)
		var c := C.compile(d)
		t.check(c.has("spell"),"post-impact acquisition")
		if not c.has("spell"): continue
		var w := W.new()
		w.add(1,w.caster+Vector2.RIGHT*120,1)
		w.add(2,w.caster+Vector2.RIGHT*130,20)
		w.add(3,w.caster+Vector2.RIGHT*142,60)
		var rt := R.new(c.spell,w)
		var contacts := []
		for tick in c.bounds.last+2:
			rt.step(tick==0)
			for e in rt.events:
				if e.kind=="payment": contacts.append(e.target)
		t.check(rt.fault=="" and contacts==[1,2 if order=="nearest" else 3],"new target after lethal hit "+str(contacts))
		rt.stop()
	for n in [1,3]:
		var cast := F.cast([F.make(1,{"count":n+1}),{"kind":"retire","ref":"out1"}])
		var d := _source(carrier,[cast,F.rule(1,"stay",F.SUBJECT,[F.apply()],4,{"each":1})])
		var q := _price(d,2*n,n)
		if q.has("power"): t.check(q.reserved_damage==n+1 and q.shots==n+1 and q.rules[1].pierces==0,"only the retired output disappears from the price")
		_fire(d,n)

func run(runner):
	t = runner
	_rank()
	_inherited()
	_delivery()
	_receipts()
	_saved()
	_relays()
	return true
