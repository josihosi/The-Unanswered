extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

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
		if not await a.begin("P23/"+variant,F.choir(variant)): return false
		a.unit(1,Vector2.ZERO)
		a.unit(2,Vector2(0,130))
		for tick in 115: await a.step()
		t.check(a.ticks("stun").size()==int(variant=="trio") and a.rt.stats.control==(18 if variant=="trio" else 0),
			"coverage counts distinct overlapping emitters "+variant)
		if variant=="trio": t.check(a.events("stun")[0].target==a.units[1].serial,"only the common subject")
		await a.finish()
		await t.process_frame
	return true
