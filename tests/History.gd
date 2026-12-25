extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")
const HOSTILE := preload("res://scenes/EnemyBullet.tscn")

func run(t):
	var a := A.new(t)
	if not await a.begin("P09/source",F.frost()): return false
	t.check(a.game.book.history.is_empty() and not A.compile(F.mirror()).ok,"unlaunched proposal has no history")
	a.unit(1,Vector2(114,0))
	await a.finish()
	var source: Dictionary = a.game.book.history
	t.check(not source.is_empty() and a.ticks("slow")==[12],"actual frost launch in history")
	await t.process_frame
	if not await a.begin("P09",F.mirror(),true): return false
	t.check(a.rt.spell.bounds.power==13 and a.rt.spell.copy_id==source.id,"substitution re-enumerated and repriced")
	t.check(a.game.book.history.id==source.id,"binding leaves history untouched")
	a.unit(1,Vector2(178,0))
	for tick in 176:
		if tick==120:
			t.check(a.targets(2).is_empty(),"no premature copy at 119")
			a.main._toggle_pause()
			for n in 6: await t.physics_frame
			t.check(a.rt.tick==119 and a.targets(2).is_empty(),"pause across scheduled replay")
			a.main._toggle_pause()
		await a.step()
		if tick==120:
			t.check(a.targets(2).size()==1 and a.targets(2)[0].pos==a.origin+Vector2(64,0),"depart from live mirror")
	t.check(a.ticks("copy")==[120] and a.ticks("payment")==[132,144,156] and a.ticks("slow").is_empty(),
		"mechanical rider substitution "+str(a.ticks("payment")))
	t.check(a.game.book.history.spell.data.id==a.rt.spell.id and not A.compile(F.mirror(),a.game.book.history).ok,
		"replay cannot write history or nest")
	t.check(source.spell.data.effective.payloads[0].effects[1].kind=="slow","source immutable")
	await a.finish()
	await t.process_frame

	for variant in ["pair","lost","track"]:
		var track: bool = variant=="track"
		if not await a.begin("P17/"+variant,F.portal(not track,track)): return false
		a.unit(1,Vector2(130,0))
		a.unit(2,Vector2(382,-30))
		a.unit(3,Vector2(382,30))
		for tick in 150:
			if variant=="lost" and tick==20: a.rt.retire(a.targets(2)[1].id)
			await a.step()
			if tick==23 and variant=="pair":
				t.check(a.targets(5).size()==2 and a.targets(5).all(func(b):return b.routes.size()==1 and b.pos.x>a.origin.x+245),
					"exit children inherit spent route")
		if variant=="pair":
			t.check(a.ticks("transfer").size()==1 and a.units[1].hp==100 and a.units[2].hp==96 and a.units[3].hp==96,
				"two exit lanes, gap stays safe")
		elif variant=="lost":
			t.check(a.units[1].hp==96 and a.ticks("transfer").is_empty() and a.units[2].hp==100,"orphaned gate transparent")
		else:
			t.check(a.ticks("transfer").size()==1 and a.ticks("jump").size()==1 and a.units[1].hp==100,
				"reverse reader jumps over same gap "+str(a.ticks("jump")))
		await a.finish()
		await t.process_frame

	for variant in ["three","early","two","over"]:
		if not await a.begin("P18/"+variant,F.tortoise()): return false
		var hp: float = a.game.player_stats.hp
		t.check(a.rt.spell.bounds.power==61 and a.rt.spell.bounds.blocked==48,"P18 prevention cap")
		a.game.wave=10
		await a.step()
		if variant=="three":
			a.wm._spawn_boss(a.origin+Vector2(240,0),a.wm._find_boss_def(10))
			var boss = a.game.enemies.values().front()
			boss.speed=0
			boss._ability_timer=999
			boss._boss_shoot()
		elif variant=="early":
			_shot(a,Vector2(-90,0),Vector2.RIGHT,10)
			_shot(a,Vector2(24,0),Vector2.LEFT,10)
		elif variant=="two":
			_shot(a,Vector2(210,-20),Vector2.LEFT,12)
			_shot(a,Vector2(210,20),Vector2.LEFT,12)
		else:
			_shot(a,Vector2(210,0),Vector2.LEFT,17)
		for tick in range(1,244):
			if tick==35 and variant=="three": _shot(a,Vector2(240,0),Vector2.LEFT,10)
			await a.step()
		var charges := a.ticks("catch")
		if variant=="three":
			t.check(charges.size()==3 and a.rt.stats.blocked<=48,"real shooter shield claims "+str(charges))
			t.check(a.ticks("phase").size()==1 and a.events("spawn").size()==4 and
				a.events("spawn").back().tick==charges.back()+6,"three charges spent before windup")
			t.check(a.game.player_stats.hp==hp-10,"fourth reaches owner")
		else:
			t.check(charges.size()==(2 if variant=="two" else 0) and a.events("spawn").size()==1,
				"no early or over-limit charge "+variant)
			t.check(a.game.player_stats.hp==hp-{"two":0,"early":20,"over":17}[variant],"prevention is exclusive "+variant)
		await a.finish()
		await t.process_frame
	return true

func _shot(a, offset: Vector2, dir: Vector2, amount: int):
	var bullet := HOSTILE.instantiate()
	a.main.player.get_parent().add_child(bullet)
	bullet.global_position = a.origin+offset
	bullet.setup(dir,600,amount)
	return bullet
