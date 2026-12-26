extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Trials := preload("res://scripts/spells/SpellBalancer.gd")

func _followups(t) -> void:
	for scenario in ["death","lethal","alive","later","detached","lost","two_routes"]:
		var pair: bool = scenario=="two_routes"
		var graph := F.network(pair)
		var recipients := 2 if pair else 1
		var event := "death" if scenario=="death" else "hit"
		var wait := 6 if scenario in ["later","lost"] else 0
		graph.payloads = [F.packet([F.damage(2)]),F.packet([F.damage(3)])]
		graph.rules.append(F.rule(-1,event,{"kind":"connected","group":1,"hops":3,"limit":recipients},[F.apply(2,"impact")],recipients,{"delay":wait}))
		var response := A.compile(graph)
		t.check(response.ok,"connected quote "+scenario+" "+str(response.get("feedback",{})))
		if not response.ok: continue
		t.check(response.bounds.adjacency>=recipients*32,"connected scan priced")
		var w := World.new()
		w.add(1,w.caster+Vector2(45,0),5 if scenario=="alive" else 1)
		w.add(2,w.caster+Vector2(100,0),10)
		if pair: w.add(3,w.caster+Vector2(110,0),10)
		var rt := Runtime.new(response.spell,w)
		var payments := []
		for tick in 32:
			if tick==18 and scenario=="detached": rt.retire(rt.roots[1].edges.keys().front())
			if tick==26 and scenario=="lost":
				w.hit(2,10)
				w.add(4,w.caster+Vector2(100,0),10)
			if tick==26 and scenario=="later": w.foes[2].pos += Vector2(90,0)
			rt.step(tick==0)
			for e in rt.events:
				if e.kind=="payment": payments.append([e.tick,e.target,e.amount])
		var expected := [[24,1,2.0 if scenario=="alive" else 1.0]]
		if scenario not in ["lost","detached"]: expected.append([24+wait,2,3.0])
		if pair: expected.append([24,3,3.0])
		t.check(payments==expected and rt.fault=="",scenario+" exact recipient, timing and amount "+str(payments))
		t.check(rt.stats.kills==int(scenario!="alive") and rt.stats.peak_adjacency<=response.bounds.adjacency,scenario+" bounded and credited once")
		rt.stop()
		if scenario!="death": continue
		var bad := graph.duplicate(true)
		bad.rules.back().select = F.SUBJECT
		t.check(A.compile(bad).feedback.code=="DEAD_SUBJECT","defeat never pays deceased recipient")
		bad = graph.duplicate(true)
		bad.rules[0].select = graph.rules.back().select
		t.check(A.compile(bad).feedback.code=="LINK_ORIGIN","reject impossible cast-root traversal")
		# Bypass the compiler only to exercise the independent trial guard.
		var damaged: Dictionary = response.spell.data.duplicate(true)
		damaged.effective.rules[0].select = graph.rules.back().select
		var report := Trials.new().evaluate(A.Compiler.Compiled.new(damaged))
		t.check(not report.ok and report.code=="LINK_ORIGIN","never issue a proof after a selector fault")

const Motion := preload("res://scripts/spells/SpellMotion.gd")

func _moving_cross(t) -> void:
	# Move the line itself past a stationary target, then reverse the
	# same trajectory. An approach side cannot be fabricated on a tie.
	var p := Vector2.ZERO
	var a := Vector2(-30,0)
	var b := -a
	var up := Vector2(0,-2)
	for sign_value in [1,-1]:
		var step: Vector2 = up*sign_value
		var entering := Motion.cross_boundary(a+step,a,b+step,b,p,p,0)
		t.check(entering.x==INF and entering.y==sign_value,"moving line arrival")
		var passing := Motion.cross_boundary(a,a-step,b,b-step,p,p,int(entering.y))
		var contact := Motion.cross_boundary(a,a+step,b,b+step,p,p,int(entering.y))
		t.check(passing==Vector2.ZERO and contact.x==INF and contact.y==0,"moving line crossing versus a tangent")
		t.check(Motion.cross_boundary(a,a-step,b,b-step,p,p,0).x==INF,"starting on a line is not a crossing")
	t.check(Motion.cross_boundary(a,b,b,a,p,p,1).y==0,"collapsing or inverted endpoints clear the stored side")
	t.check(Motion.cross_boundary(a,a,b,b,p,b,1).y==0,"no stored side on an endpoint")

func run(t):
	_moving_cross(t)
	_followups(t)
	var a := A.new(t)
	if not await a.begin("P16",F.lightning()): return false
	a.unit(1,Vector2(50,0))
	a.unit(2,Vector2(160,0))
	a.unit(3,Vector2(270,0))
	for tick in 106:
		if tick==18:
			a.place(1,Vector2(50,90))
			a.place(2,Vector2(160,90))
		if tick==19:
			a.unit(4,Vector2(100,115))
			a.unit(5,Vector2(100,15))
		if tick==20:
			a.place(4,Vector2(100,60))
			a.place(5,Vector2(100,-15))
		if tick==21: a.place(4,Vector2(100,120))
		await a.step()
		if tick==13: t.check(a.targets(1).size()==2,"two live arcs")
	t.check(a.ticks("payment")==[0,6,12,20],"three unique hits and one moved crossing "+str(a.ticks("payment")))
	t.check(a.units[4].hp==98 and a.units[5].hp==100,"crossing the old location is safe")
	await a.finish()
	await t.process_frame

	for variant in ["two","one","none","loop","lethal"]:
		var def := F.network(variant=="loop")
		if variant=="lethal":
			def.channels.append(F.channel("bank",80,120,"instance"))
			def.payloads[0].bank = 2
			def.payloads[0].leech = 50
			def.cast.cooldown = 300
			t.check(A.compile(def).feedback.get("code")=="BANK_SETTLEMENT","a shared payment alone cannot promise healing")
			def.bodies[0] = F.mobile(F.ACTOR,120,{"kind":"return","age":26,"speed":120})
			def.rules.append(F.rule(1,"return",F.SELF,[{"kind":"settle","channel":2}]))
		if not await a.begin("P21/"+variant,def): return false
		if variant=="lethal": a.game.player_stats.hp -= 10
		a.unit(1,Vector2(60,0),5 if variant=="lethal" else 100)
		a.unit(2,Vector2(96,80),2 if variant=="lethal" else 100)
		a.unit(3,Vector2(96,-80))
		for tick in 26:
			if tick==10:
				a.place(2,Vector2(115,64))
				if variant in ["one","none"]: a.rt.retire(a.targets(2).back().id)
				if variant=="none": a.rt.retire(a.targets(2).front().id)
			await a.step()
			if tick==11 and variant=="two":
				t.check(a.targets(2)[0].pb==a.units[2].global_position,"moving endpoint visible")
		var amounts := a.events("payment").map(func(e):return int(e.amount))
		var expected := {"two":[14,3,3],"one":[14,6],"none":[20],"loop":[14,3,3],"lethal":[5,2,3]}
		t.check(amounts==expected[variant],"conserved split "+variant+" "+str(amounts))
		t.check(a.rt.evidence.has("-1.share")==(variant!="none"),"only a paid neighbor proves sharing "+variant)
		t.check(a.ticks("hit").size()==1 and a.rt.stats.attempt==20,"terminal shares never emit extra receipts")
		if variant=="lethal":
			t.check(a.events("bank").size()==1 and a.events("bank")[0].value==50 and a.rt.stats.kills==2,
				"one bank on combined applied loss")
		await a.finish()
		if variant=="lethal": t.check(a.rt.stats.healing==5,"shared damage settles once on the same returning actor")
		await t.process_frame
	return true
