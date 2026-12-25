extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

func run(t):
	var a := A.new(t)
	for offset in [0,5]:
		var trail := F.ZONE.merged({"life":38,"shape":{"kind":"strip","width":20,"points":8}},true)
		var source := F.definition([trail],[F.packet([{"kind":"push","amount":15}])],
			[F.cast([F.make(1,{"heading":"radial"})]),F.rule(1,"contact",F.SUBJECT,[F.apply()],6,
				{"each":6,"policy":"interval","rehit":12})])
		if not await a.begin("X00/push-"+str(offset),source): return false
		a.unit(1,Vector2(offset,0))
		a.unit(2,Vector2.ZERO,100,true)
		await a.drain()
		t.check(a.rt.stats.displacement==45 and a.units[1].global_position==a.origin+Vector2(45+offset,0),
			"centered and offset trail push in the incoming direction "+str(a.events("push")))
		t.check(a.units[2].global_position==a.origin and a.units[1].hp==100,"boss immune and no substitute damage")
		await a.finish()
		await t.process_frame
	for cut in [false,true]:
		if not await a.begin("P02/"+str(cut),F.carrier()): return false
		a.unit(1,Vector2(80,0))
		for tick in 115:
			if tick==16:
				a.unit(2,Vector2(65,18))
				a.unit(3,Vector2(65,30),100,true)
			if tick==20 and cut: a.rt.retire(a.targets(1)[0].id)
			await a.step()
			if tick==18:
				t.check(a.units[1].held and not a.units[1].targetable() and not a.units[1].visible,"held and hidden")
				t.check(not a.units[2].held and not a.units[3].held,"one ordinary hold")
		t.check(a.units[1].targetable() and a.units[1].visible and a.ticks("hold").size()==1,"carrier cleanup")
		t.check(a.units[2].hp<100 and a.targets(2).is_empty(),"later entrant and finite cloud")
		var release_hits := a.events("hit").filter(func(e):return e.payload==3)
		t.check(release_hits.size()==int(not cut) and a.rt.stats.control==(6 if cut else 36),"no bonus on carrier loss "+str([a.ticks("hold"),a.rt.stats.control,release_hits.size()]))
		await a.finish()
		await t.process_frame

	if not await a.begin("P06",F.blade()): return false
	a.origin = Vector2(1170,390)
	a.main.player.global_position = a.origin
	a.unit(1, Vector2(95,0))
	a.unit(2, Vector2(-64,0))
	a.unit(3, Vector2(60,-20))
	for tick in 31:
		if tick==9: a.place(3,Vector2(-160,70),false)
		if tick==23: a.unit(4,Vector2(50,30))
		await a.step()
		if tick==16:
			var tip: Vector2 = a.targets(1)[0].pos
			t.check(tip.distance_to(a.origin+Vector2(110,0))<0.01,"pose and swept angle agree")
	t.check(a.ticks("push").size()==1 and a.units[1].hp==96 and a.units[1].global_position.x==1274,
		"single radial push clamped to wall")
	t.check(a.units[2].hp==100 and a.units[3].hp==100 and a.units[4].hp==100,"windup, back and recovery safe")
	await a.finish()
	await t.process_frame

	a = A.new(t)
	if not await a.begin("P08",F.lantern()): return false
	a.unit(1,Vector2(70,0))
	a.unit(2,Vector2(126,0))
	a.unit(3,Vector2(240,0))
	for tick in 111:
		await a.step()
		if tick==25:
			t.check(a.units[1].global_position.x==a.origin.x+50 and a.units[2].global_position.x==a.origin.x+106,
				"two inward pulls")
	var pushes := a.ticks("push")
	t.check(pushes.size()==4 and pushes[0]<pushes[1] and pushes[1]<pushes[2] and pushes[2]<pushes[3],
		"two fronts travel to near then far")
	t.check(a.units[3].global_position.x==a.origin.x+240 and a.ticks("phase")==[30],"bounded fronts")
	await a.finish()
	await t.process_frame

	for missing in [false,true]:
		if not await a.begin("P20/"+str(missing),F.twins()): return false
		var order := []
		for tick in 150:
			if tick in [10,70,130]:
				if a.units.has(1):
					a.place(1,Vector2(-200,100))
					a.place(2,Vector2(200,100))
				a.unit(1,Vector2(-120,0))
				a.unit(2,Vector2(120,0))
			if tick==50 and missing: a.rt.retire(a.targets(1)[1].id)
			await a.step()
			if tick in [12,72,132]: order.append(a.targets(1).map(func(b):return b.role))
		if missing:
			t.check(order==[[0,1],[0],[0]] and a.ticks("swap").is_empty(),"missing partner leaves survivor unchanged")
		else:
			t.check(order==[[0,1],[1,0],[0,1]] and a.ticks("swap")==[60,120],"identity-preserving periodic swap")
			t.check(a.ticks("stun")==[12,72,132] and a.ticks("pull")==[12,72,132],"roles change the actual effects")
		await a.finish()
		await t.process_frame
	return true
