extends "res://tests/Audience.gd"
## Real shop transactions, verifier and weapon contacts. Only opponent
## position and time are controlled after leaving the shop.
const W := preload("res://tests/Weaving.gd")
const Pilot := preload("res://tests/Pilot.gd")

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	var wm = main.wave_manager
	wm.set_physics_process(false)
	var ok := true
	for kind in ["none","gun","utility","ordinary","solo","owned"]:
		if not await _visit(wm,kind):
			ok = false
			break
	wm.set_physics_process(true)
	return ok

func _visit(wm, kind: String) -> bool:
	seed(6461)
	await _reset_scene()
	game.wave = 4
	game.player_stats.materials = 5
	speaker = Scripted.new()
	s.configure(speaker)
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	var unarmed := kind!="owned"
	if unarmed:
		await _key(KEY_F1)
		var sell := shop.slots_grid.get_child(0).find_child("Sell",true,false) as Button
		t.check(sell.is_visible_in_tree() and not sell.disabled,kind+" legal last sale")
		sell.pressed.emit()
		await _frame()
		t.check(game.player_weapons.is_empty() and Pilot.new()._train(shop,game,"max_hp") and game.player_stats.materials==0,
			kind+" no money to buy back")
		t.check("Borrowed pistol" in shop.hint.text,kind+" warning after transaction")
	if kind not in ["none","owned"]:
		await _key(KEY_F4)
		s.enable(true)
		match kind:
			"gun":
				speaker.script_calls = W.calls(W.idea(W.part("disk","on_hero",["damage"]),[],{"start":"hero_weapon_damages_enemy"}))
			"utility":
				speaker.script_calls = W.calls(W.idea(W.part("disk","on_hero",["absorb_hits"])),"quick")
			"ordinary":
				speaker.script_calls = Scripted.precision(F.definition([F.SHOT],[F.packet([F.damage(6)])],[
					F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE],1,{"tests":[{"kind":"ordinary"}]})]))
			"solo": speaker.script_calls = W.example()
		await _submit("Give me a spell for the coming wave")
		if not await _await_offer(kind): return false
		t.check(s.bind(false) and s.phase=="settled" and not s.skip(),kind+" equip")
		await _frame()
		t.check(("Spell only" if kind=="solo" else "Borrowed pistol") in shop.hint.text,kind+" refresh after binding")
		_layout(kind+" unarmed")
	var wallet: int = game.player_stats.materials
	shop.continue_btn.pressed.emit()
	var p = main.player
	t.check(game.wave==5 and p.loan_available==unarmed and p.loan_active==(unarmed and kind!="solo"),kind+" default")
	wm.deadlines.clear()
	wm._spawn_boss(p.global_position+Vector2(84,0),wm._find_boss_def(5))
	var foe = game.enemies.values().front()
	foe.speed = 0
	var hp: float = foe.hp
	p.point_at_world(foe.global_position)
	if kind=="solo": wm.magic.invoke()
	wm.timeout_tick = wm.age+1
	for i in 25:
		wm._physics_process(1.0/60)
		await t.process_frame
	t.check(foe.hp<hp and wm.overtime and wm.seconds_left()==0,kind+" boss hurt, overtime keeps the objective")
	if kind=="gun": t.check(wm.magic.stats.casts>0,"real pistol triggers the spell")
	if kind=="ordinary": t.check(wm.magic.stats.damage==0,"ordinary-only magic cannot pay")
	if kind=="solo": t.check(wm.magic.stats.damage>0 and p._loan_wait==0,"real unaided boss damage")
	main.hud.update_hud(wm.seconds_left())
	await _frame()
	t.check("boss" in main.hud.wave_label.text and main.hud.reserve.visible==unarmed,kind+" boss objective")
	if unarmed:
		t.check(Rect2(0,0,1280,720).encloses(main.hud.reserve.get_global_rect()),kind+" reserve in bounds")
	await _key(KEY_ESCAPE)
	t.check(t.paused and main.reserve_button.visible==unarmed,kind+" pause access")
	var armed: bool = p.loan_active
	var remaining: float = p._loan_wait
	main.reserve_button.pressed.emit()
	t.check(p.loan_active==(unarmed and not armed),kind+" reversible fallback")
	main.reserve_button.pressed.emit()
	t.check(p.loan_active==armed and p._loan_wait==remaining,kind+" cannot reset by toggling")
	await _key(KEY_ESCAPE)
	t.check(not t.paused and game.player_weapons.is_empty()==unarmed and game.player_stats.materials==wallet,kind+" no free inventory")
	main._leave_fight("gameover")
	t.check(not p.loan_available and not p.loan_active,kind+" teardown")
	await _frame()
	return true
