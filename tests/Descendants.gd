extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

func run(t):
	var a := A.new(t)
	for miss in [false,true]:
		if not await a.begin("P07/"+str(miss),F.garden()): return false
		t.check(a.rt.spell.bounds.power==43 and a.rt.spell.bounds.last==272,"P07 hand quote and feedback depth")
		for i in 2:
			for j in 4:
				a.unit(i*10+j,Vector2([-20,56,112,168][j], -115 if i==0 else 115),4.0)
		for clock in 210:
			if clock == 10: a.units[0].take_hit(10)
			if clock == 15: a.units[10].take_hit(10)
			if clock == 29 and miss:
				for j in range(1,4): a.place(j,Vector2(j*76-20,-350),false)
			await a.step()
		var growth := a.events("spawn").filter(func(e):return e.type==2)
		var shots := a.events("spawn").filter(func(e):return e.type==3)
		if miss: t.check(growth.size()==4 and shots.size()==4,"one missed seed stops only its own lineage")
		else:
			t.check(growth.map(func(e):return e.tick)==[10,15,35,40,60,65],"prepaid germination "+str(growth.map(func(e):return e.tick)))
			t.check(growth.map(func(e):return e.gen)==[0,0,1,1,2,2] and shots.size()==6,"three generations, all fire")
			t.check(a.ticks("payment").front()==34 and a.rt.stats.kills==6,"lethal seed retires and prepays")
		await a.finish()
		await t.process_frame

	for lost in [false,true]:
		if not await a.begin("P13/"+str(lost),F.moons()): return false
		a.unit(1,Vector2(70,115))
		a.unit(2,Vector2(-125,80))
		for clock in 110:
			a.main.player.global_position = a.origin + Vector2(mini(55,clock),0)
			if clock==66:
				if lost: a.units[1].take_hit(300)
				else: a.place(1,Vector2(86,111))
				a.place(2,Vector2(-139,96))
			await a.step()
			if clock in [24,48]:
				t.check(a.targets(2).back().pos==a.targets(1)[0].pos,"child born at live parent "+str(clock))
			if clock==49:
				var moons := a.targets(2)
				t.check(moons.size()==2 and moons[0].frame!=moons[1].frame and moons[0].frame<0,"distinct host locks")
			if clock==90:
				t.check(a.targets(2).size()==(1 if lost else 2),"independent anchor loss")
				for b in a.targets(2):
					var center: Vector2 = a.rt.pos(b.frame)
					t.check(absf(center.distance_to(b.pos)-32)<0.02,"orbit follows host")
					a.unit(b.id+100,b.pos-a.origin+Vector2(0,5))
		t.check(a.rt.stats.hits>0,"released moons can harm other enemies")
		await a.finish()
		await t.process_frame

	for flee in [false,true]:
		if not await a.begin("P14/"+str(flee),F.flock()): return false
		t.check(a.rt.spell.bounds.power==54 and a.rt.spell.bounds.heal10==80,"P14 prices both trips")
		a.game.player_stats.hp=40.0
		a.unit(1,Vector2(108,0),3)
		a.unit(2,Vector2(-108,0))
		for clock in 185:
			if clock == 17:
				t.check(a.game.player_stats.hp==40,"no heal before return")
				if flee: a.main.player.global_position = a.origin+Vector2(581,-574)
			if clock==26 and not flee: a.unit(3,Vector2(108,0))
			await a.step()
		var settled := a.events("recovery")
		if flee: t.check(settled.is_empty() and a.game.player_stats.hp==40,"moving owner can escape catch")
		else:
			t.check(a.ticks("return").size()==4 and a.ticks("depart").size()==2,"two physical trips for each actor "+str(a.ticks("return")))
			t.check(a.events("bank").map(func(e):return e.value).slice(0,2)==[15,20],"credit actual tenths")
			t.check(a.rt.stats.healing==7.5 and a.game.player_stats.hp==47.5,"two returns settle actual loss "+str(settled))
		await a.finish()
		await t.process_frame

	if not await a.begin("P15",F.procession()): return false
	a.unit(1,Vector2(-60,-40))
	a.unit(2,Vector2(30,90))
	a.unit(3,Vector2(115,0))
	for tick in 270:
		if tick==4: a.units[1].take_hit(200)
		if tick==8: a.units[2].take_hit(200)
		if tick==45: a.main.player.last_direction = Vector2.UP
		await a.step()
		if tick==42:
			t.check(a.targets(2).map(func(b):return b.pos-a.origin)==[Vector2(-36,0),Vector2(-72,0)],"ordered trailing slots")
		if tick==86:
			t.check(a.targets(2).map(func(b):return b.pos-a.origin)==[Vector2(0,36),Vector2(0,72)],"formation turned")
			t.check(a.targets(2).all(func(b):return b.credit=="ally" and b.has("silhouette")),"defeated silhouettes retained")
			t.check(a.game.enemies.size()==1 and a.rt.world.spent_defeats.size()==2,"no hostile allies")
	t.check(a.units[3].hp==84 and a.game.player_stats.total_kills==2,"ally payments and no recursive rewards")
	await a.finish()
	await t.process_frame
	return true
