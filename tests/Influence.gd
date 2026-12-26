extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Modes := preload("res://tests/Choices.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Bullet := preload("res://scenes/EnemyBullet.tscn")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

func _negative(t) -> void:
	var conflict: Dictionary = X.compose(Modes.pulse(["fear","stun"])).feedback
	t.check(conflict.code=="HARD_CONTROL_CONFLICT" and "only one" in conflict.get("hint",""),"explain incompatible orders")
	t.check(not X.compose(Modes.pulse(["damage"],[{"kind":"vitality","hp":8}])).ok,"HP requires an actor")
	t.check(X.compose(Modes.pulse(["damage"]),[V.child("on_destroyed",Modes.pulse(["damage"]))]).feedback.code=="NO_HEALTH",
		"a timeout cannot stand in for a kill")
	for kind in ["fear","panic","charm","shrink","transfigure"]:
		var design := X.compose(Modes.pulse([kind]))
		if not design.ok:
			t.check(false,str(design.feedback))
			continue
		var w := World.new()
		w.add(1,w.caster+Vector2(30,0),100,true)
		var rt := Runtime.new(design.review,w)
		for i in 12: rt.step(i==0)
		t.check(w.foes[1].order=="" and rt.stats.control==0 and w.targetable(1),"boss resists "+kind)
		rt.stop()
		w = World.new()
		w.add(1,w.caster+Vector2(30,0))
		rt = Runtime.new(design.review,w)
		for i in 4: rt.step(i==0)
		t.check(w.foes[1].order==kind and not w.foes[1].stagger,"genuine steering in trial "+kind)
		rt.stop()
		t.check(w.foes[1].order=="" and w.foes[1].hp==100 and w.foes[1].direction==Vector2.ZERO,"stop restores order and original HP")

func _groups(t) -> bool:
	for n in [1,2,3,4]:
		var control := V.piece("field","fixed",V.touch(n,["charm"]),{"aim":"radial"})
		var plan := X.compose(control)
		if not plan.ok:
			t.check(false,"group control failed "+str(plan.feedback))
			return false
		var duration: int = [54,54,42,30][n-1]
		var budget: Dictionary = plan.review.data.bounds
		t.check(plan.feedback.compiled.triggers[1].effects[0].duration==duration and
			budget.control==duration*n and budget.damage==6*n and budget.power==[25,49,61,65][n-1],
			"pay full group exposure and all possible ally strikes "+str(n))
		var tamper: Dictionary = plan.draft.duplicate(true)
		tamper.payloads[0].effects[0].duration = duration+1
		t.check(Compiler.compile(tamper,false).has("code"),"reject duration outside deterministic tiers")
	var a := A.new(t)
	var four := V.piece("field","fixed",V.touch(4,["charm"]),{"aim":"radial"})
	if not await a.begin("X13/group",X.request(four)): return false
	for id in range(1,6): a.unit(id,Vector2(25+id*4,0),100)
	for tick in 36:
		await a.step()
		if tick==5:
			t.check(a.units.values().filter(func(foe):return foe.order=="charm").size()==4 and
				a.units.values().filter(func(foe):return foe.targetable()).size()==1,
				"only four of five nearby foes change sides")
	t.check(a.rt.stats.control==120 and a.ticks("ally_hit").size()==4 and a.rt.stats.damage==24 and
		a.units.values().all(func(foe):return foe.targetable() and foe.order==""),
		"four shorter effects restore allegiance, one paid strike each")
	await a.finish()
	await t.process_frame
	return true

func _orders(t) -> bool:
	var a := A.new(t)
	for effect in ["fear","panic"]:
		if not await a.begin("X12/"+effect,X.request(Modes.pulse([effect]))): return false
		var enemy = a.unit(1,Vector2(64,0))
		enemy.speed = 120
		var samples := []
		for tick in 48:
			await a.step()
			if tick in [6,15,24,33]:
				samples.append(enemy.velocity.normalized())
				t.check(not enemy.immobilized and enemy.velocity.length()>110 and enemy.order==effect,
					"controlled enemy really moves at tick "+str(tick))
			if tick==34 and effect=="fear": t.check(enemy.global_position.x>a.origin.x+115,"flee away from owner")
		if effect=="panic": t.check(samples[0].dot(samples[1])<0 and samples[1].dot(samples[2])<0,"successive panic turns")
		t.check(enemy.order=="" and enemy.hp==100 and enemy.velocity.dot(a.origin-enemy.global_position)>0,
			"living enemy resumes pursuit")
		t.check(a.rt.stats.control==(36 if effect=="fear" else 42) and a.rt.stats.damage==0,
			"finite steering independent of damage")
		await a.finish()
		await t.process_frame
	if not await a.begin("X13/charm",X.request(Modes.pulse(["charm"]))): return false
	var turned = a.unit(1,Vector2(42,0),90)
	var id: int = turned.serial
	turned.hp = 69
	turned.speed = 120
	turned.damage = 20
	var victim = a.unit(2,Vector2(112,0),6)
	var boss = a.unit(3,Vector2(88,0),100,true)
	var other = a.unit(4,Vector2(132,0),6)
	var xp: int = a.game.player_stats.xp
	var coins: int = a.game.player_stats.materials
	for tick in 60:
		await a.step()
		if tick==5:
			t.check(turned.order=="charm" and turned.global_position.x>a.origin.x+42 and not turned.targetable(),
				"same living enemy changes allegiance and approaches opponent")
			t.check(a.main.player._find_nearest_enemy_within(60)==null and not turned.take_hit(5).accepted,
				"guns and direct damage skip friendly enemy")
		if tick==35:
			t.check(a.ticks("ally_hit").size()==1 and victim.is_dying and other.hp==6 and boss.hp==100,
				"one real ordinary victim, no second strike, no boss hit")
	t.check(turned.order=="" and turned.targetable() and turned.serial==id and turned.hp==69 and a.game.enemies[id]==turned,
		"restored original side, serial and HP")
	t.check(a.rt.stats.control==54 and a.rt.stats.damage==6 and a.rt.stats.kills==1 and a.game.player_stats.total_kills==1 and
		a.game.player_stats.xp==xp+1 and a.game.player_stats.materials==coins+1,"one paid kill and one reward "+str(a.rt.stats))
	await a.finish()
	await t.process_frame
	return true

func _vitality(t) -> bool:
	var a := A.new(t)
	var ally := V.piece("companion","fixed",V.touch(1,["slow"]),{"aim":"radial","duration":"brief",
		"options":[{"kind":"vitality","hp":8},X.cue("destroyed","confetti")]})
	var fall := V.child("on_destroyed",Modes.pulse(["damage"]),"diamond")
	var fade := V.child("on_expiry",Modes.pulse(["push"]),"arc","main")
	for damage in [true,false]:
		if not await a.begin("X14/lethal-"+str(damage),X.request(ally,[fall,fade])): return false
		var biter = a.unit(1,Vector2(22,0))
		biter.damage_timer = 0
		biter.damage = 4 if damage else 0
		for i in 55:
			await a.step()
			if i==12: t.check(a.targets(1)[0].hp==(4 if damage else 8),"visible remaining companion HP")
			if damage and i==32:
				t.check(a.targets(1).is_empty() and a.wm.spell_view.cues.any(func(c):return c.kind=="confetti"),
					"destroyed companion removed and impact cue emitted")
		t.check(a.ticks("wound")==([1,31] if damage else []) and a.ticks("destroyed")==([31] if damage else []),
			"contact respects bite cooldown "+str(a.ticks("wound")))
		t.check(a.events("spawn").map(func(e):return e.type)==([1,2] if damage else [1,3]),"lethal and expiry are exclusive")
		t.check(biter.hp==(88 if damage else 100) and a.ticks("push").size()==int(not damage),"distinct actual outcomes of lifecycle")
		await a.finish()
		await t.process_frame
	ally.form.path = "straight"
	if not await a.begin("X15/projectile",X.request(ally,[fall])): return false
	a.game.player_stats.dodge = 0
	var start: float = a.game.player_stats.hp
	for i in 25:
		if i==12:
			var shot := Bullet.instantiate()
			a.main.player.get_parent().add_child(shot)
			shot.global_position = a.origin+Vector2(112,0)
			shot.setup(Vector2.LEFT,1800,9)
		await a.step()
	t.check(a.rt.stats.blocked==9 and a.ticks("destroyed")==[12] and a.game.player_stats.hp==start and
		a.events("wound")[0].cause=="strike","incoming projectile claimed once by a vulnerable ally")
	await a.finish()
	return true

func _forms(t) -> bool:
	for kind in ["shrink","transfigure"]:
		var a := A.new(t)
		var first := V.piece("field","fixed",V.touch(1,[kind]),{"aim":"radial"})
		if not await a.begin("shape/"+kind,X.request(first)): return false
		var enemy = a.unit(1,Vector2(62,0))
		enemy.speed = 60.0
		var serial: int = enemy.serial
		var original: Vector2 = enemy.sprite.scale
		var icon: Texture2D = enemy.sprite.texture
		for tick in 10: await a.step()
		if not a.rt.holds.has(serial):
			t.check(false,"missing shape order")
			return false
		var state: Dictionary = a.rt.holds[serial]
		t.check(enemy.order==kind and not enemy.immobilized and enemy.hp==100 and enemy.targetable() and
			state.end-state.start-1==a.rt.spell.bounds.control,"single priced status with same health and identity")
		if kind=="shrink":
			t.check(enemy.sprite.scale==original*0.5 and a.rt.world.foes[serial].radius==8 and enemy.velocity.length()==30,
				"sprite, collision radius and speed all halved")
		else:
			t.check(not enemy.sprite.visible and enemy.velocity==Vector2.ZERO and state.art==1 and
				a.wm.spell_view.transformed_frame(state)!=null,"imposed drawing is visible in place of the original")
		var hp: float = a.game.player_stats.hp
		enemy.damage_timer = 999
		a.place(1,Vector2(20,0),false)
		await a.step()
		t.check(a.game.player_stats.hp==hp,"suppressed ordinary attack")
		enemy.take_hit(7)
		while a.rt.tick<=state.end: await a.step()
		t.check(enemy.sprite.visible and enemy.sprite.scale==original and enemy.sprite.texture==icon and
			a.rt.world.foes[serial].radius==16 and enemy.order=="" and enemy.serial==serial and enemy.hp==93 and
			a.rt.immunity.has(serial) and a.events(kind).size()==1 and a.ticks("release")==[state.end],
			"same living foe restored with damage retained and fresh control immunity")
		await a.finish()
		t.check(not X.compose(Modes.pulse([kind,"stun"])).ok,"cannot combine shape change and stun")
	return true

func run(t):
	_negative(t)
	if not await _groups(t): return false
	if not await _orders(t) or not await _forms(t): return false
	return await _vitality(t)
