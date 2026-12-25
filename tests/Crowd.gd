extends RefCounted
## Paired, isolated physics sample. Deliberately place moving ordinary foes
## in measured lanes at late-wave densities. The full route has no such setup.
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")
const Journey := preload("res://tests/Journey.gd")

func run(t):
	for wave in [15,19]:
		var pair := []
		for magic in [false,true]:
			var result := await _sample(t,wave,magic)
			if result.is_empty(): return false
			pair.append(result)
		var off: Dictionary = pair[0]
		var on: Dictionary = pair[1]
		print("CROWD wave=%d enemies=%d paired_ticks=%d off95_us=%d on95_us=%d extra95_us=%d off99_us=%d on99_us=%d extra99_us=%d off_max_us=%d on_max_us=%d"%[
			wave,on.enemies,on.ticks,off.p95,on.p95,on.p95-off.p95,off.p99,on.p99,on.p99-off.p99,off.worst,on.worst])
	return true

func _sample(t,wave: int,magic: bool) -> Dictionary:
	var a := A.new(t)
	var wm = a.wm
	var game = a.game
	var main = a.main
	if game.game_state=="fight": main._leave_fight("gameover")
	wm.set_physics_process(false)
	seed(6461)
	main.start_game()
	game.wave = wave-1
	if magic:
		var d := F.mesh()
		d.rules[0].actions[0].heading = "radial"
		if not await a.begin("Crowd/"+str(wave),d,true): return {}
	else:
		main._on_wave_ended()
		main.shop.continue_btn.pressed.emit()
		wm.deadlines.clear()
		game.player_weapons.clear()
		main.player._sync_stats()
	var count := 36 if wave==15 else 48
	var units := []
	for i in count:
		var at := _at(i,0)
		wm._do_spawn(at,wm.ENEMY_TYPES[2+i%2])
		var enemy = game.enemies.values().back()
		# Same scripted lanes and input in both arms. Preserve their real
		# HP, renderer and registry while isolating changes to the spell.
		enemy.speed = 0
		enemy.damage_timer = 999
		units.append(enemy)
	t.check(game.wave==wave and game.enemies.size()==count and (wm.magic!=null)==magic,"equal crowded arrangement")
	var samples := []
	for tick in 1200:
		for i in count: units[i].global_position = _at(i,tick)
		if tick%300==0 and magic: a.press()
		wm._physics_process(1.0/60.0)
		if tick>=300: samples.append(wm.last_step_usec)
		if tick%10==0: await t.process_frame
		if not game.live(wm._wave_id) or game.enemies.size()!=count: return {}
	if magic:
		t.check(wm.magic.fault=="" and wm.magic.stats.casts==4 and wm.magic.stats.peak_links==6,
			"full repeated cast under load")
		print("PEAK wave=",wave," bodies=",wm.magic.stats.peak_live," links=",wm.magic.stats.peak_links,
			" queue=",wm.magic.stats.peak_queue," work=",wm.magic.stats.peak_work," tests=",wm.magic.stats.peak_tests,
			" memory_MB=%.1f"%(OS.get_static_memory_usage()/1048576.0))
	main._leave_fight("gameover")
	wm.set_physics_process(true)
	await t.process_frame
	samples.sort()
	return {"ticks":samples.size(),"enemies":count,"p95":Journey.percentile(samples,0.95),
		"p99":Journey.percentile(samples,0.99),"worst":samples.back()}

func _at(i: int, tick: int) -> Vector2:
	var angle := TAU*(i/12.0+tick/float(600+i*3))
	var radius := 74.0+floori(i/12.0)*86.0+sin(tick/20.0+i)*22.0
	return Vector2(640,390)+Vector2.from_angle(angle)*radius
