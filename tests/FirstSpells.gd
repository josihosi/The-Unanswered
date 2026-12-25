extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

func run(t):
	for variant in ["loop","cut","last","delay","dye"]:
		var a := A.new(t)
		var spec := F.mesh("last" if variant=="last" else "first",18 if variant=="delay" else 12)
		spec.rules[0].actions[0].heading = "radial"
		if variant == "dye": spec.drawings[0].palette = "violet"
		if not await a.begin("P11/"+variant,spec): return false
		var rt = a.rt
		t.check(rt.spell.bounds.power == 55 and rt.spell.bounds.applications == 18 and rt.spell.bounds.adjacency == 36,"P11 ledger")
		for clock in range(294):
			if clock == 69: a.unit(1,Vector2(45,18))
			if clock == 70: a.place(1,Vector2(45,33))
			if clock == 71: a.place(1,Vector2(180,165))
			if clock == 115:
				for i in 3: a.unit(i+2,a.targets(3)[3+i].pos-a.origin)
			if clock == 150 and variant=="cut": rt.retire(a.targets(3)[4].id)
			await a.step()
			if clock == 40:
				t.check(a.targets(3).size()==3 and a.targets(2).size()==3,"P11 triangle")
				t.check(a.wm.spell_view.frames[2].track=="action","creation drives articulated action")
			if clock == 108:
				t.check(a.targets(1).is_empty() and a.targets(3).size()==6,"pinned web outlives maker")
			if clock == 150 and variant == "cut": t.check(rt.queue.is_empty(),"broken stripe vanishes immediately")
		var expected := [120,132,132,144,156,168]
		if variant == "cut": expected = [120,132,132,144]
		if variant == "last": expected = [120,132,144,156,156,168]
		if variant == "delay": expected = [120,138,138,156,174,192]
		t.check(a.ticks("arrival")==expected and a.wm.spell_view.arrivals == expected.size(),
			"P11 committed burst order and drawn footprints "+variant+" "+str(a.ticks("arrival")))
		t.check(a.ticks("slow")==[70] and rt.stats.slow==120,"P11 cross slow")
		if variant in ["loop","dye"]:
			t.check(a.ticks("payment")==[144,156,168] and rt.stats.damage==9,"P11 empty seed still propagates")
		if variant=="last": t.check(a.ticks("payment")==[120,132,144],"last seed reverses ignition")
		if variant=="cut": t.check(a.ticks("payment")==[144],"in-flight cut")
		await a.finish()
		await t.process_frame
	var a := A.new(t)
	if not await a.begin("P10",F.bell()): return false
	a.unit(1,Vector2(72,0))
	a.unit(2,Vector2(-72,0))
	for clock in 123:
		if clock==37: a.place(2,Vector2(-280,0))
		if clock==67: a.place(2,Vector2(-72,0))
		await a.step()
		if clock in [81,82,99,100]:
			t.check(a.units[1].immobilized==(clock in [82,99]) and not a.units[2].immobilized,"P10 exact timed movement "+str(clock))
		if clock==100: t.check(a.rt.immunity.get(a.units[1].serial)==190,"P10 release and immunity")
	t.check(a.ticks("stun")==[81] and a.rt.stats.control==18 and a.rt.stats.damage==5,"P10 ordinal gate")
	await a.finish()
	await t.process_frame
	var bolt := F.definition([F.SHOT],[F.packet([F.damage(5)])],
		[F.cast([F.make(1,{"heading":"radial"})]), F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])])
	a = A.new(t)
	if not await a.begin("M1/bolt",bolt): return false
	a.unit(1, Vector2(100,0),3)
	a.unit(2, Vector2(104,0))
	for clock in 12: await a.step()
	t.check(a.rt.stats.damage==3 and a.rt.stats.kills==1 and a.units[2].hp==100,"single swept bolt settles clamped HP")
	await a.finish()
	await t.process_frame
	return true
