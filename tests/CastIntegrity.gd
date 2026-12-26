extends RefCounted
## A payment, movement discontinuity, ability launch or wave boundary must
## mean the same thing in a practice fight and the player's next prayer.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Branch := preload("res://tests/Choices.gd")
const U := preload("res://tests/Utility.gd")
const Room := preload("res://scripts/prayer/SpellTrial.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Ui := preload("res://scripts/ui/Ui.gd")

func _eligible(t) -> bool:
	for condition in ["ordinary","boss","wounded","behind"]:
		var a := A.new(t)
		var pulse := Branch.pulse(["damage"],[X.attach("victim_only"),Branch.guard(condition)])
		if not await a.begin("eligible/"+condition,X.request(pulse)): return false
		a.unit(1,Vector2(45,0),100,condition=="ordinary")
		await a.step()
		t.check(a.rt.ready_at==0 and a.rt.stats.casts==0 and a.rt.last_launch.is_empty() and
			a.game.book.history.is_empty() and a.ticks("waiting")==[0] and a.rt.roots.is_empty(),
			"failed "+condition+" selection waits without paying or writing launch history")
		var foe = a.unit(2,Vector2(-115,0),100,condition=="boss")
		if condition=="wounded": foe.hp = 80
		var hp: float = foe.hp
		a.press()
		await a.step()
		await a.drain()
		t.check(a.ticks("cast")==[1] and a.ticks("spawn")==[1] and a.rt.ready_at==a.rt.spell.cooldown+1 and
			not a.game.book.history.is_empty() and a.units[1].hp==100 and foe.hp==hp-12,
			"retry selects the eligible foe even when another is nearer "+condition)
		await a.finish()
		await t.process_frame
	return true

func _hurt(t) -> bool:
	for variant in ["consecutive","spaced","paused"]:
		var a := A.new(t)
		var ward := U.part({"kind":"barrier","hp":8})
		if not await a.begin("react/"+variant,{"compact":V.steps(V.sketch("hurt"),V.behavior(ward))}): return false
		a.game.player_stats.hp = 10.0
		a.game.player_stats.dodge = 0.0
		for i in 3:
			var foe = a.unit(i,Vector2(24,0))
			foe.damage = 4
			foe.damage_timer = 0.499 - i*(2 if variant=="spaced" else 1)/60.0
		for tick in 6:
			await a.step()
			if tick==0 and variant=="paused":
				for active in [true,false]:
					var key := InputEventKey.new()
					key.device = InputMap.action_get_events("ui_cancel")[0].device
					key.keycode = KEY_ESCAPE
					key.physical_keycode = KEY_ESCAPE
					for down in [true,false]:
						key.pressed = down
						t.root.push_input(key)
					t.check(t.paused==active,"Escape toggles the pause menu")
					await t.physics_frame
		var blocked := 8 if variant=="spaced" else 4
		t.check(a.ticks("cast")==[1] and a.rt.stats.blocked==blocked and a.game.player_stats.hp==blocked-2
			and a.game.game_state=="fight","first nonlethal hit retained across "+variant+" "+str(a.ticks("cast")))
		a.main._on_player_died()
		t.check(a.rt.stopped and a.rt._hurt<0 and not a.rt._hurt_due and a.game.book.history.is_empty(),
			"ending the wave invalidates manual and damage intent")
		await t.process_frame
	return true

func _hit_direction(t) -> bool:
	for direct in [false,true]:
		if not await _hit_trial(t,direct): return false
	return true

func _hit_trial(t,direct: bool) -> bool:
	# Both fights take the same incoming damage and hit the same enemy.
	# The spell itself also hurts that enemy. Only the ordinary shot counts.
	for trigger in ["weapon_hit","hurt"]:
		var a := A.new(t)
		var pulse := Branch.pulse(["damage"])
		var compact = V.steps(V.sketch(trigger),V.behavior(pulse))
		if direct:
			var weave = load("res://tests/Weaving.gd")
			var start := "hero_weapon_damages_enemy" if trigger=="weapon_hit" else "hero_loses_health"
			compact = weave.calls(weave.idea(weave.part("disk","on_hero",["damage"]),[],{"start":start}))
		if not await a.begin(("weave/" if direct else "paid/")+trigger,{"compact":compact}): return false
		a.game.player_stats.dodge = 0
		var victim = a.unit(1,Vector2(42,0),180)
		var target: int = victim.serial
		for clock in 25:
			if clock==3: a.main.player.take_damage(2)
			if clock in [0,10,11]:
				var bullet = a.main.player.BULLET_SCENE.instantiate()
				a.main.get_node("GameObjects").add_child(bullet)
				bullet.global_position = victim.global_position
				bullet.setup(Vector2.RIGHT,0 if clock==0 else 3,1)
			await a.step()
		var outgoing: bool = trigger=="weapon_hit"
		t.check(a.ticks("cast")==[11 if outgoing else 3] and a.rt.stats.damage>0 and
			victim.hp==174-a.rt.stats.damage,"only the selected paid cause launches "+trigger+" "+str(a.log))
		t.check(not a.events("cast").is_empty() and a.ticks("weapon_hit")==([10,11] if outgoing else []) and
			a.events("cast").front().get("target",0)==(-target if outgoing else 0),
			"both ordinary impacts paid, only first ready, with the right actor "+trigger)
		a.rt.weapon_hit({"accepted":true,"credit":"spell","applied":50,"serial":target,"source":12})
		t.check(a.rt._weapon_target==0,"spell payments cannot recurse")
		a.span += a.rt.last_launch.get("tick",0)
		await a.finish()
		await t.process_frame
	return true

func _boss(t) -> bool:
	var a := A.new(t)
	if not await a.begin("boss/settlement",X.request(Branch.pulse(["damage"]))): return false
	a.game.wave = 5
	a.wm._spawn_boss(a.origin+Vector2.RIGHT*34,a.wm._find_boss_def(5))
	var boss = a.game.enemies.values().front()
	boss.speed = 0.0
	boss.hp = 7
	for i in 6:
		await a.step()
		if a.game.game_state!="fight": break
	var session = a.main.shop.prayer.session
	t.check(a.game.game_state=="shop" and a.rt.stopped and a.main.player.defense==null,
		"finishing spell ends the wave once, immediately after its payment")
	if a.game.game_state!="shop": return false
	session.provider.script_calls = [["ask",{"axis":"timing"}]]
	t.check(session.submit("What happened last wave?"),"next prayer started")
	await t.process_frame
	var totals: Dictionary = session.provider.context.last_wave
	var stats: Dictionary = a.game.player_stats
	t.check(totals.damage==7 and totals.kills==1 and totals.casts==1 and stats.total_damage==7
		and stats.total_kills==1 and a.rt.stats.damage==7 and a.rt.stats.hits==1 and a.rt.stats.kills==1,
		"all three ledgers include exactly the same finishing hit")
	a.main.shop.continue_btn.pressed.emit()
	await t.process_frame
	return true

func _exchange(t) -> bool:
	var opts := [{"kind":"exchange","reach":240}]
	var field := V.piece("field","follow_owner",V.touch(2,["damage"]),{"aim":"radial","size":"small","options":opts})
	var a := A.new(t)
	if not await a.begin("swap/jump",X.request(field)): return false
	a.unit(1,Vector2(110,0),100,true)
	a.unit(2,Vector2(220,0))
	a.unit(3,Vector2(220,30))
	await a.drain()
	t.check(a.rt.stats.swaps==1 and a.units[1].hp==100 and a.units[2].hp==100 and a.units[3].hp==93,
		"swap hits only a real endpoint, never the gap "+str(a.events("hit")))
	await a.finish()
	await t.process_frame
	field.options = []
	var w := World.new()
	w.add(1,w.caster+Vector2(110,0),100,true)
	var rt := Runtime.new(X.compose(field).review,w)
	rt.step(true)
	w.move_owner(w.caster+Vector2(220,0))
	rt.step()
	t.check(w.foes[1].hp==93,"a genuinely continuous sweep still hits the midpoint")
	rt.stop()
	return true

func _practice(t) -> void:
	var saved: String = Ui.language
	Ui.language = "en"
	var plan := X.compose(Branch.pulse(["damage"],[Branch.guard("healthy")]))
	var room := Room.new()
	t.root.add_child(room)
	room.start(plan.review,114,150,true)
	room.set_physics_process(false)
	var hp: float = t.game.player_stats.hp
	for layout in 2:
		t.check((room.world.hp==room.world.max_hp)==(layout==0),"healthy and injured practice starts")
		room.runtime.invoke()
		for i in 20: room.advance_tick(Vector2.ZERO,Vector2.RIGHT)
		if layout==0:
			t.check(room.runtime.stats.casts==1 and room.runtime.stats.damage>0,"full health guard succeeds in practice")
		else:
			t.check(room.runtime.stats.casts==0 and "full health" in room._status.text,
				"missed guard remains explained after twenty ticks "+room._status.text)
		room.advance()
	t.check(t.game.player_stats.hp==hp,"practice preserves run HP")
	room.stop()
	room.queue_free()
	await t.process_frame
	Ui.language = saved

func run(t):
	if not await _eligible(t): return false
	if not await _hurt(t): return false
	if not await _hit_direction(t): return false
	if not await _boss(t): return false
	if not await _exchange(t): return false
	await _practice(t)
	return true
