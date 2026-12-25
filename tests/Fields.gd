extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")

func run(t):
	var a := A.new(t)
	if not await a.begin("P03",F.trail()): return false
	a.unit(1,Vector2(90,0))
	for tick in 80:
		if tick in range(9,20): a.place(1,Vector2(90+(tick-8)*9,0))
		if tick==17:
			a.unit(2,Vector2(123,40))
			a.unit(3,Vector2(134,25))
		if tick==18: a.place(2,Vector2(123,-42))
		await a.step()
		if tick==18: t.check(a.units[1].global_position.x-a.units[2].global_position.x>45,"moving host left the crossing")
	t.check(a.units[1].hp==94 and a.units[2].hp==97 and a.units[3].hp==100,"burn strip, through-pass and near miss")
	t.check(a.ticks("burn").size()==2 and a.ticks("spawn").size()==2,"no unpaid trail")
	await a.finish()
	await t.process_frame

	if not await a.begin("P19",F.heron()): return false
	for tick in 155:
		if tick==70:
			a.unit(1,Vector2(80,55))
			a.unit(2,Vector2(80,-55))
		if tick==71:
			a.place(1,Vector2(80,12))
			a.place(2,Vector2(80,-12))
		await a.step()
		if tick==66: t.check(a.targets(2).size()==3 and a.targets(1).is_empty(),"three independent feathers")
		if tick==71: t.check(a.targets(3).size()==1 and a.targets(2).size()==2,"one exclusive fold on simultaneous enter")
	t.check(a.rt.stats.hits==1 and a.ticks("spawn").size()==5,"one paid miniature, untouched feathers expire")
	await a.finish()
	await t.process_frame

	for variant in ["trio","single","late"]:
		var spec := F.choir(variant)
		if variant!="trio":
			# The original negative controls have no usable effect at all.
			# Check them unchanged in isolation, then add a separate paid
			# pulse so the same negative cases can enter a real arena too.
			var w := World.new()
			w.add(1,w.caster)
			w.add(2,w.caster+Vector2(0,130))
			var rt := Runtime.new(A.compile(spec).spell,w)
			for tick in 126: rt.step(tick==0)
			t.check(rt.stats.control==0 and rt.stats.casts==1 and rt.fault=="" and rt.roots.is_empty(),
				"no overlap payoff from unbound negative control "+variant)
			spec.payloads.append(F.packet([F.damage(1)]))
			spec.rules.append(F.rule(0,"timer",F.near(180),[F.apply(2,"cast")],1,{"at":112}))
		if not await a.begin("P23/"+variant,spec): return false
		a.unit(1,Vector2.ZERO)
		a.unit(2,Vector2(0,130))
		for tick in 115: await a.step()
		t.check(a.ticks("stun").size()==int(variant=="trio") and a.rt.stats.control==(18 if variant=="trio" else 0),
			"coverage counts distinct overlapping emitters "+variant)
		if variant=="trio": t.check(a.events("stun")[0].target==a.units[1].serial,"only the common subject")
		else: t.check(a.rt.stats.damage==1 and a.ticks("hit")==[112],"only the independent pulse paid")
		await a.finish()
		await t.process_frame
	return true
