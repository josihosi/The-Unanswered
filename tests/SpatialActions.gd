extends RefCounted
const V := preload("res://tests/ActionFlow.gd")
const A := preload("res://tests/ArenaCase.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const W := preload("res://scripts/spells/Battlefield.gd")
const Proof := preload("res://scripts/spells/ActionProof.gd")
const Watch := preload("res://scripts/spells/ActionWitness.gd")

func _loops(t) -> void:
	for path in ["figure_eight","ellipse","orbit_hero"]:
		var pick := V.build(V.sketch(V.act("projectile",path,["slow"])),"far")
		if not pick.ok:
			t.check(false,"path "+path+" "+str(pick.feedback))
			continue
		var w := W.new()
		var rt := Runtime.new(pick.review,w)
		rt.monitor = Watch.new()
		var crossings := 0
		var lobes := {}
		var pole := INF
		w.add(1,w.caster,100)
		for i in 145:
			rt.step(i==0)
			if rt.bodies.is_empty(): continue
			var b: Dictionary = rt.bodies.values()[0]
			var point: Vector2 = b.pos-w.caster
			pole = minf(pole,point.length())
			if point.length()<9: crossings += 1
			if absf(point.x)>40 and absf(point.y)>20:
				lobes[Vector2i(signi(roundi(point.x)),signi(roundi(point.y)))] = true
		var check := Proof.assess(pick.plan.actions,rt.monitor.result())
		t.check(lobes.size()==4 and (crossings>0)==(path=="figure_eight") and (rt.stats.slow>0)==(path=="figure_eight"),
			"actual swept path and center hit "+path)
		t.check(check.unverified.is_empty()==(path=="figure_eight"),"orbital motion alone cannot prove a contact "+path+" "+str(check))
		t.check(absf(pole-{"figure_eight":0,"ellipse":38,"orbit_hero":76}[path])<4,"minor axis "+path)
		if path!="orbit_hero":
			var forged: Dictionary = pick.draft.duplicate(true)
			forged.bodies[0].curve = "other"
			t.check(C.compile(forged,true).get("code")=="CURVE_LIMIT","unregistered path refused")
		rt.stop()

func _perimeter(a: A) -> bool:
	var idea := V.sketch(V.act("surrounding_ring","wear_on_hero",["hurt"]))
	if not await a.begin("spatial/band",{"compact":V.calls(idea,"wide")}): return false
	var west = a.unit(1,Vector2.LEFT*108)
	var center = a.unit(2,Vector2.ZERO)
	var east = a.unit(3,Vector2.RIGHT*108)
	var beyond = a.unit(4,Vector2.UP*180)
	for i in 14: await a.step()
	a.t.check(west.hp<100 and east.hp<100 and center.hp==100 and beyond.hp==100,"opposite sides simultaneous with a hollow interior")
	a.place(4,Vector2.UP*108)
	for i in 3: await a.step()
	a.t.check(beyond.hp<100 and center.hp==100,"a later arrival meets the same radius")
	await a.finish()
	return true

func _lure(a: A) -> bool:
	var decoy := V.act("familiar","stay_here",["chase_this_actor"],"nothing",{"toward":"right","traits":["in_front"]})
	if not await a.begin("spatial/lure",{"compact":V.calls(V.sketch(decoy),"lasting")}): return false
	var victim = a.unit(1,Vector2(26,60))
	var boss = a.unit(2,Vector2(-80,40),100,true)
	victim.speed = 70
	var start: Vector2 = victim.global_position
	for tick in 18: await a.step()
	a.t.check(victim.order=="lure" and victim.global_position.x>start.x+6 and not a.rt.world.concealed and boss.order=="" and
		a.rt.stats.control>=12 and a.events("pursuit").size()==1,"enemy visibly changes direction to follow the actor while hero remains exposed")
	for tick in 33: await a.step()
	var finish: Vector2 = victim.global_position
	for tick in 5: await a.step()
	a.t.check(victim.order=="" and victim.global_position.x<finish.x and a.rt.stats.control<=48,"ordinary pursuit restored on time")
	await a.finish()
	return true

func run(t):
	_loops(t)
	if not await _perimeter(A.new(t)): return false
	return await _lure(A.new(t))
