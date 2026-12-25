extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

func run(t):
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
