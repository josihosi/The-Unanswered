extends RefCounted
func run(t):
	var main = t.main
	var game = t.game
	var waves = main.wave_manager
	seed(23)
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.keycode = KEY_Q
	q.device = 0
	q.pressed = true
	t.check(q.is_action_pressed("cast_spell"), "physical Q on the default keyboard invokes a spell")
	var start = main.get_node("TitleScreen/Panel/VBox/StartBtn")
	main.get_node("TitleScreen/Panel/VBox/CharScroll/CharGrid/CharCard_tank").pressed.emit()
	start.pressed.emit()
	t.check(game.wave == 1 and game.player_stats.max_hp == 140, "character and start")
	Input.action_press("move_right")
	for i in 10: await t.physics_frame
	Input.action_release("move_right")
	t.check(main.player.global_position.x > 640, "movement")
	while waves.age < 80: await t.physics_frame
	t.check(waves.deadlines.any(func(d): return d.kind == "birth" and d.due == 121), "ordinary warning 51")
	await _pause(t)
	while game.game_state == "fight" and waves.age < 1400: await t.physics_frame
	t.check(waves.age == 1380 and game.game_state == "shop", "exact wave deadline")
	t.check(game.player_stats.total_damage > 0 and game.player_stats.materials > 0 and game.player_stats.total_kills > 0, "auto fire and rewards")
	var before = game.player_stats.duplicate()
	for i in 120: await t.physics_frame
	t.check(before == game.player_stats and game.active_tick == 1380 and main.get_node("GameObjects").get_child_count() == 1, "shop freeze")
	var next = main.get_node("Shop/Panel/VBox/Footer/ContinueBtn")
	next.pressed.emit()
	next.pressed.emit()
	t.check(game.wave == 2 and game.game_state == "fight", "one Continue")
	var unit = _unit(main)
	unit.hp = 3
	game.player_stats.lifesteal = 0.5
	game.player_stats.hp = 30
	var damage = game.player_stats.total_damage
	var kills = game.player_stats.total_kills
	var first = unit.take_hit(20)
	t.check(first.applied == 3 and not unit.take_hit(10).accepted and game.player_stats.total_damage == damage + 3, "actual applied HP")
	t.check(game.player_stats.total_kills == kills + 1 and game.player_stats.hp == 31.5, "one reward and clamped leech")
	waves._prepare_spawn()
	var old = waves.deadlines.duplicate()
	main.player.take_damage(20000)
	t.check(game.game_state == "gameover" and waves.deadlines.is_empty(), "death cancels warnings")
	main.get_node("GameOverScreen/Panel/VBox/RestartBtn").pressed.emit()
	waves.deadlines.append_array(old)
	for i in 60: await t.physics_frame
	t.check(game.enemies.is_empty() and game.wave == 1, "stale generation after restart")
	for index in [5, 10, 15, 20]:
		main._leave_fight("gameover")
		game.wave = index
		main._start_wave()
		t.check(not waves.overtime and waves.seconds_left()>0, "fresh boss countdown")
		waves.timeout_tick = 2
		# Isolate the boss from unrelated adds. The last boss uses its real delay.
		waves.deadlines = waves.deadlines.filter(func(d): return d.kind == "boss")
		if index != 20: waves.deadlines[0].due = 4
		await _pause(t)
		while waves.age < 45: await t.physics_frame
		t.check(game.game_state == "fight" and waves.timeout_tick > waves.age, "boss timer rollover")
		t.check(waves.overtime and waves.seconds_left()==0, "no new countdown after boss overtime")
		waves.timeout_tick = waves.age + 1
		var prior := int(waves.timeout_tick)
		while waves.age < prior+1: await t.physics_frame
		t.check(waves.overtime and waves.timeout_tick==prior+int(game.get_wave_duration()*60)
			and waves.seconds_left()==0, "later boss deadlines retain the objective")
		await _pause(t)
		while game.enemies.is_empty() and waves.age <= 120: await t.physics_frame
		t.check(waves.age == (120 if index == 20 else 94), "boss spawn %d" % index)
		var boss = game.enemies.values().front()
		t.check(boss.is_boss, "registered boss")
		if index == 15:
			boss._boss_summon()
			t.check(game.enemies.size() == 4, "minion registration")
		var n = game.player_stats.total_kills
		boss.take_hit(50000.0)
		t.check(not boss.take_hit(50000.0).accepted and game.player_stats.total_kills == n + 1, "boss paid once")
		t.check(game.game_state == ("win" if index == 20 else "shop"), "boss exit")
		if index != 20: next.pressed.emit()
		await t.process_frame
	main.get_node("WinScreen/Panel/VBox/RestartBtn").pressed.emit()
	t.check(game.wave == 1 and game.game_state == "fight", "restart after victory")
	return true

func _unit(main):
	main.wave_manager._do_spawn(Vector2(550, 420), main.wave_manager.ENEMY_TYPES[0])
	return main.get_node("GameObjects").get_child(-1)

func _pause(t):
	var age = t.main.wave_manager.age
	var stamp = t.game.active_tick
	t.main._toggle_pause()
	for i in 4: await t.physics_frame
	t.check(t.game.active_tick == stamp and t.main.wave_manager.age == age, "pause freezes clock")
	t.main.get_node("PauseScreen/Panel/VBox/ResumeBtn").pressed.emit()
