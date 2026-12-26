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

func _collision(wrong := false) -> Dictionary:
	var receiver := V.act("area","place_ahead",[],"nothing",{"toward":"right"})
	var arrival := V.act("projectile","fly",[],"nothing",{"toward":"up" if wrong else "right"})
	var burst := V.act("projectile","fly",["hurt"],"nothing",{"copies":3})
	return V.sketch(receiver,[V.after("also_on_cast",arrival),V.after("two_parts_meet",burst)])

func _meeting(a: A) -> bool:
	var spec := _collision()
	if not await a.begin("spatial/meeting",{"compact":V.calls(spec)}): return false
	a.rt.monitor = Watch.new()
	var foe = a.unit(1,Vector2(184,0))
	await a.finish()
	var births := a.events("spawn")
	var entered := a.events("meet")
	var proof := Proof.assess(V.D.Actions.request(spec),a.rt.monitor.result())
	a.t.check(entered.size()==1 and births.size()==5 and foe.hp<100 and proof.unverified.is_empty(),"clocked meeting caused damage "+str(proof))
	if entered.size()==1 and births.size()==5:
		var e: Dictionary = entered[0]
		var headings := {}
		for child in births.slice(2):
			headings[child.dir] = true
			a.t.check(child.pos.distance_to(e.pos)<0.1 and child.tick==e.tick and child.parent==e.id,"fan starts on the actual contact")
		a.t.check(headings.size()==3 and e.pos.distance_to(a.origin)>50 and e.pos.distance_to(foe.global_position)>50 and e.tick>1,
			"three physical headings, independent of foe position")
	return true

func _noncontacts(t) -> void:
	for overlap in [true,false]:
		var spec := _collision(not overlap)
		if overlap: spec.first.motion = "stay_here"
		var forged := V.build(spec)
		if not forged.ok:
			t.check(false,"noncontact compile "+str(forged.feedback))
			continue
		var w := W.new()
		w.add(1,w.caster+Vector2(192,0))
		var rt := Runtime.new(forged.review,w)
		var spawns := 0
		for i in 91:
			rt.step(i==0)
			spawns += rt.events.filter(func(e):return e.kind=="spawn").size()
		t.check(spawns==2 and rt.stats.damage==0 and not rt.stopped,"born already overlapping or missing the other disk does not emit a volley")
		rt.stop()
		var altered: Dictionary = forged.draft.duplicate(true)
		altered.rules[2].peer = altered.rules[2].source
		t.check(C.compile(altered,true).get("code")=="MEETING_PAIR","no self contact")
	var invalid := _collision()
	invalid.cast_parts = "switch_A_B"
	t.check(V.build(invalid).feedback.get("code")=="CROSS_CHOICE","a rendezvous cannot cross mutually exclusive alternatives")

func _miss(t) -> void:
	var tool := V.act("thrust","natural",["slow"],"nothing",{"toward":"right"})
	var after := V.act("area","wear_on_hero",[],"heal")
	var miss := V.build(V.sketch(tool,[V.after("on_miss",after)]))
	if not miss.ok:
		t.check(false,"miss reaction "+str(miss.feedback))
		return
	for reachable in [true,false]:
		var w := W.new()
		w.hp = 55
		w.add(1,w.caster+Vector2.RIGHT*(45 if reachable else -45))
		var rt := Runtime.new(miss.review,w)
		var triggers := 0
		for i in 42:
			rt.step(i==0)
			triggers += rt.events.filter(func(e):return e.kind=="miss").size()
		t.check(triggers==int(not reachable) and (rt.stats.slow>0)==reachable and rt.stats.healing==(0 if reachable else 4),
			"only a genuine empty attack can restore health")
		rt.stop()

func run(t):
	_loops(t)
	_noncontacts(t)
	_miss(t)
	if not await _meeting(A.new(t)): return false
	if not await _perimeter(A.new(t)): return false
	return await _lure(A.new(t))
