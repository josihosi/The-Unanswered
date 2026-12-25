extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")

func run(t):
	var a := A.new(t)
	if not await a.begin("P01",F.spiral()): return false
	a.unit(1,Vector2(30,60))
	a.unit(2,Vector2(-60,0))
	a.unit(3,Vector2(220,-190))
	for tick in 91:
		a.main.player.global_position = a.origin+Vector2(tick,0)
		await a.step()
		if tick in [15,30,60,75]:
			var rel: Vector2 = a.targets(1)[0].pos-a.main.player.global_position
			t.check(absf(rel.length()-tick*2.0)<0.01 and rel.normalized().dot(Vector2.from_angle(PI*tick/60.0))>0.999,
				"spiral relative to moving player "+str(tick))
	t.check(a.units[1].hp==94 and a.units[2].hp==94 and a.units[3].hp==100,"two distinct spiral contacts")
	await a.finish()
	await t.process_frame

	if not await a.begin("P04",F.fragments()): return false
	a.unit(1,Vector2(100,0))
	for i in 2: a.unit(2+i, Vector2(210,35 if i else -35))
	for tick in 40:
		if tick==9: a.unit(4,Vector2(-20,0))
		await a.step()
		if tick==9:
			var children := a.targets(2)
			t.check(children.size()==2 and children.all(func(b):return b.dir.x>0.92 and b.exclude.has(-a.units[1].serial)),
				"fragments inherit forward direction and source exclusion")
	t.check(a.units[1].hp==97 and a.units[2].hp==96 and a.units[3].hp==96 and a.units[4].hp==100,"two forward lanes")
	t.check(a.ticks("slow").size()==2,"mechanical frost")
	await a.finish()
	await t.process_frame

	for second in [true,false]:
		if not await a.begin("P05/"+str(second),F.bats()): return false
		a.unit(1,Vector2(108,0))
		if second: a.unit(2,Vector2(135,140))
		for tick in 65:
			if tick in range(1,11): a.place(1,Vector2(108,tick*4))
			await a.step()
			if tick==8: t.check(a.targets(1)[0].dir.y>0.25,"bounded steering follows a moving target")
		t.check(a.units[1].hp==97 and a.ticks("rebound").size()==int(second),"no repeat bounce")
		if second: t.check(a.units[2].hp==97,"retargeted hit")
		await a.finish()
		await t.process_frame

	if not await a.begin("P12",F.boomerang()): return false
	a.unit(1,Vector2(90,0))
	a.unit(2,Vector2(144,0))
	for tick in 72:
		if tick==31:
			a.place(2,Vector2(144,150))
			a.unit(3,Vector2(48,0))
		await a.step()
		if tick==28:
			t.check(a.ticks("mark").size()==2 and a.rt.stats.damage==0,"marks precede shatter")
		if tick==60:
			t.check(a.rt.statuses.size()==1,"missed mark survives")
	t.check(a.units[1].hp==94 and a.units[2].hp==100 and a.units[3].hp==100,"consume only on matching pass")
	t.check(a.ticks("turn")==[30] and a.ticks("consume").size()==1,"one turn and shatter")
	await a.finish()
	await t.process_frame

	if not await a.begin("P22",F.hourglass()): return false
	a.unit(1,Vector2(0,100))
	a.unit(2,Vector2(0,0))
	var first := []
	for tick in 127:
		if tick==62:
			a.place(1,Vector2(250,200))
			a.unit(3,Vector2(-71,71))
		await a.step()
		if tick<60: first.append(a.targets(1)[0].pos)
		if tick==60:
			var track: Dictionary = a.rt.roots[1].tracks[1]
			first.append(track.points.back().pos)
			t.check(track.sealed and track.points.size()==61 and a.rt.bodies.is_empty(),"sealed track survives maker")
		if tick in [66,96,125]:
			t.check(a.targets(2)[0].pos==first[126-tick],"sampled reverse path "+str(tick))
	t.check(a.events("retire").back().pos==first[0],"exact final checkpoint")
	t.check(a.units[1].hp==95 and a.units[2].hp==100 and a.units[3].hp==95,"no chord shortcut")
	await a.finish()
	await t.process_frame
	return true
