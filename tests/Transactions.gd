extends RefCounted
## Compiler and contact-transaction regressions. Use the same scripted wire,
## combat clock and physical Q binding as other gameplay tests.
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")

func _orders(t) -> void:
	for actions in [
		[F.apply(),F.RETIRE,{"kind":"turn"}],
		[F.RETIRE,F.apply()],
		[F.RETIRE,F.launch(1,{"at":"impact","frame":"source"})],
		[F.RETIRE,{"kind":"anchor","frame":"world"}],
		[F.RETIRE,F.RETIRE],
		[F.RETIRE,{"kind":"role","ref":"source","value":2}]]:
		var bad := F.definition([F.SHOT],[F.packet([F.damage(2)])],
			[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,actions)])
		var result := A.compile(bad)
		t.check(not result.ok and result.feedback.code=="RETIRED_REFERENCE" and result.feedback.rule==2
			and result.feedback.action==actions.size(),"reject use after retirement at edit "+str(actions.back()))
	var alias := F.definition([F.SHOT],[F.packet([F.damage(2)])],
		[F.cast([F.launch()]), F.rule(1,"timer",F.SELF,[{"kind":"retire","ref":"target"},{"kind":"turn"}],1,{"at":4}),
		F.rule(1,"contact",F.SUBJECT,[F.apply()])])
	t.check(A.compile(alias).feedback.get("code")=="RETIRED_REFERENCE","self aliases source")
	# A slot may alias the source only at runtime. Reject this tuple even
	# though the payment precedes the invalid turn. A later rule still runs.
	var spec := F.definition([F.SHOT],[F.packet([F.damage(8)]),F.packet([F.damage(2)])],
		[F.cast([F.launch(),F.store(1,"out1")]),F.rule(1,"contact",F.SUBJECT,
		[F.apply(),{"kind":"retire","ref":"slot1"},{"kind":"turn"}]),
		F.rule(1,"contact",F.SUBJECT,[F.apply(2),F.RETIRE])],{"channels":[F.channel("handle")]})
	var c := A.compile(spec)
	t.check(c.ok,"runtime alias coverage")
	if not c.ok: return
	var w := World.new()
	w.add(1,w.caster+Vector2.RIGHT*70)
	var rt := Runtime.new(c.spell,w)
	for tick in 16: rt.step(tick==0)
	t.check(rt.stats.hits==1 and w.foes[1].hp==98 and rt.bodies.is_empty() and rt.fault=="",
		"no partial payment, turn or retirement on a failed plan. Independent hit retires normally")

func _linked() -> Dictionary:
	return F.definition([F.ACTOR,F.EDGE],[F.packet([F.damage(2)])],[
		F.cast([F.launch(1,{"offset":100})]),
		F.rule(1,"contact",F.SUBJECT,[F.edge(2,"source","target")]),
		F.rule(1,"timer",F.SELF,[{"kind":"travel","group":1,"hops":1,"visits":6,"fan":1,"delay":8}],1,{"at":3}),
		F.rule(1,"arrival",F.near(360),[F.apply()])])

func _arrivals(t) -> bool:
	var a := A.new(t)
	var spec := _linked()
	if not await a.begin("travel/endpoint",spec): return false
	a.unit(1,Vector2(112,0))
	for step in 13: await a.step()
	t.check(a.rt.spell.bounds.arrivals==2 and a.ticks("arrival")==[3,11] and a.events("arrival").back().id<0
		and a.wm.spell_view.arrivals==2,
		"paid actor and enemy endpoints share the traversal")
	await a.finish()
	while a.rt.tick<a.rt.ready_at-1 and not a.rt.stopped: await a.step()
	a.press()
	for step in 13: await a.step()
	t.check(a.rt.stats.casts==2 and a.rt.stats.damage==4 and a.events("arrival").size()==4 and a.rt.fault=="",
		"second linked cast still works in this wave")
	await t.process_frame
	# Poison the ledger only in a local test runtime. A fatal reservation
	# must abort the traversal before it can read freed endpoints.
	var w := World.new()
	w.add(1,w.caster+Vector2(112,0))
	var rt := Runtime.new(A.compile(spec).spell,w)
	for step in 3: rt.step(step==0)
	rt.roots[1].used.arrivals = 1
	rt.step()
	t.check(rt.stopped and rt.fault=="OVER_ARRIVALS" and rt.bodies.is_empty() and rt.queue.is_empty(),
		"corrupt reservation fails closed without stale endpoint reads")
	return true

func _receipts(t) -> bool:
	for event in ["spawn","timer","distance"]:
		for delay in [0,6]:
			var body := F.SHOT if event=="distance" else F.ACTOR
			var r := F.rule(1,event,F.near(220),[F.apply()],1,
				{"at":{"spawn":0,"timer":12,"distance":40}[event],"delay":delay})
			var spec := F.definition([body],[F.packet([F.damage(2)]),F.packet([F.damage(5)])],
				[F.cast([F.launch()]),r,F.rule(-1,"hit",F.SUBJECT,[F.apply(2)],1,{"delay":delay})])
			var a := A.new(t)
			if not await a.begin("receipt/%s-%d"%[event,delay],spec): return false
			a.unit(1,Vector2(85,0))
			await a.drain()
			var first: int = {"spawn":0,"timer":12,"distance":4}[event]+delay
			t.check(a.ticks("hit")==[first,first+delay] and a.units[1].hp==93,
				"each payment publishes a fresh receipt "+event+" "+str(delay)+" "+str(a.ticks("hit")))
			await a.finish()
			await t.process_frame
	return true

func run(t):
	_orders(t)
	if not await _arrivals(t): return false
	return await _receipts(t)
