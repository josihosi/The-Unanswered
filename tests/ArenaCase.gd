extends RefCounted
## Integration fixture. Drive the real clock with ordinary enemies and scripted
## player input. Only positions, arena setup and disturbances are supplied here.
const F := preload("res://tests/Fixtures.gd")
const Scripted := preload("res://tests/ScriptedTransport.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
var t
var main
var game
var wm
var rt
var origin := Vector2(640,390)
var log := []
var name := ""
var snapshots := []
var span := 0
var bodies := {}
var units := {}
var previous
var peak_us := 0
var sequence := []
var recorded := false

func _init(runner):
	t = runner
	main = runner.main
	game = runner.game
	wm = main.wave_manager

static func compile(request: Dictionary, prior := {}) -> Dictionary:
	var d := Compiler.blank()
	var result := {}
	for op in F.edits(request):
		result = Compiler.edit(d,op[0],op[1],prior)
		if not result.ok: return result
		d = result.draft
	return result

func begin(label: String, request: Dictionary, preserve := false) -> bool:
	name = label
	seed(6461)
	wm.set_physics_process(false)
	if not preserve:
		# A preceding UI test may end on an unbound offer. Finish its
		# visit through Continue before resetting the game authority.
		if game.game_state=="shop": main.shop.continue_btn.pressed.emit()
		if game.game_state == "fight": main._leave_fight("gameover")
		main.start_game()
	if game.game_state != "fight": return false
	main._on_wave_ended()
	var session = main.shop.prayer.session
	if not session.provider is Scripted or session.provider.request_limit>0:
		session.configure(Scripted.new())
	# A prior test may have disabled the same offline transport.
	var local: Scripted = session.provider
	session.enable(true)
	if request.has("compact"): local.script_calls = request.compact.duplicate(true)
	else: local.plan(request)
	if t.has_method("preview"): main.shop.tab_prayer_btn.pressed.emit()
	var started := Time.get_ticks_msec()
	var accepted: bool = session.submit("Arena test")
	if not accepted or not await Scripted.until(t.root.get_tree(),session,["composing","checking"]) or session.phase!="offered":
		t.check(false,label+" rejected "+session.notice+" "+session.cause+" round="+str(session.decisions)+" "+str(local.last_feedback.get("code","")))
		if game.game_state=="shop": main.shop.continue_btn.pressed.emit()
		return false
	var offer: Dictionary = session.current_offer()
	t.check(local.valid_request and offer.report.samples==12 and local.script_calls.is_empty() and
		local.last_feedback.get("simulation",{}).get("ok",false) and session.repairs==0,label+" serial quote and 12 comparisons")
	if t.has_method("preview"): await t.preview(self)
	if not session.bind(preserve) or (session.phase!="settled" and not session.skip()):
		t.check(false,label+" bind")
		return false
	print("QUOTE ",label," points=",offer.quote.power,"/",offer.quote.budget," horizon=",offer.quote.last,
		" calls=",session.decisions," offline_ms=",Time.get_ticks_msec()-started)
	main.shop.continue_btn.pressed.emit()
	if game.game_state != "fight" or wm.magic == null:
		t.check(false, label+" Continue")
		return false
	wm.deadlines.clear()
	# Disable autonomous gunfire unless a fixture calls for a conventional hit.
	game.player_weapons.clear()
	game.player_stats.lifesteal = 0.0
	game.player_stats.armor = 0
	main.player._sync_stats()
	rt = wm.magic
	span = rt.spell.bounds.last
	units.clear()
	log.clear()
	snapshots.clear()
	sequence.clear()
	peak_us = 0
	return true

func unit(key: int, offset: Vector2, health := 100.0, boss := false):
	var enemy = wm.ENEMY_SCENE.instantiate()
	main.player.get_parent().add_child(enemy)
	enemy.global_position = origin+offset
	enemy.setup(health,0,0,1,1)
	enemy.damage_timer = 999
	enemy.is_boss = boss
	enemy.enroll()
	units[key] = enemy
	return enemy

func place(key: int, offset: Vector2, swept := true) -> void:
	units[key].global_position = origin+offset
	if not swept: units[key].previous = origin+offset

func targets(type: int) -> Array:
	return rt.bodies.values().filter(func(b):return b.type == type)

func events(kind: String) -> Array:
	return log.filter(func(e):return e.kind == kind)

func ticks(kind: String) -> Array:
	return events(kind).map(func(e):return e.tick)

func press(binding := KEY_Q) -> void:
	# Exercise the physical keyboard binding as well as the input handler.
	for down in [true,false]:
		var key := InputEventKey.new()
		key.device = 0
		key.keycode = binding
		key.physical_keycode = binding
		key.pressed = down
		t.root.push_input(key)

func step() -> void:
	if rt.tick < 0:
		var motion := InputEventMouseMotion.new()
		motion.position = main.player.get_canvas_transform() * (main.player.global_position+Vector2.RIGHT*80)
		t.root.push_input(motion,true)
		if rt.spell.trigger == "invoke": press()
	wm._physics_process(1.0/60.0)
	peak_us = maxi(peak_us,wm.last_step_usec)
	log.append_array(rt.events)
	if not game.live(wm._wave_id): return
	var data := []
	for f in game.enemies.values(): data.append([f.serial,f.global_position,f.hp,f.held,f.immobilized,f.slow_factor])
	for b in rt.bodies.values(): data.append([b.id,b.type,b.pos,b.phase,b.role,b.credit,b.root,b.get("frame",0)])
	sequence.append(data)
	if t.has_method("capture"): await t.capture(self)

func drain() -> void:
	while rt.tick <= span and not rt.stopped and rt.spell.trigger != "auto": await step()

func finish(expected_casts := 1) -> void:
	await drain()
	t.check(rt.stats.casts == expected_casts and rt.fault.is_empty(),name+" exact cast count without overflow "+rt.fault)
	t.check(rt.roots.is_empty() and rt.bodies.is_empty() and rt.queue.is_empty() and rt.holds.is_empty()
		and rt.statuses.is_empty() and rt._todo.is_empty(),name+" complete cleanup")
	var stats: Dictionary = game.player_stats
	# Session identifiers intentionally include the run number. Check them
	# against the exact launch, then compare the copied mechanics between runs.
	var receipts := log.duplicate(true)
	for receipt in receipts:
		if receipt.kind=="copy":
			t.check(receipt.snapshot==rt.spell.copy_id and not receipt.snapshot.is_empty(),name+" copied exact paid launch")
			receipt.snapshot = rt.spell.mechanics
	var digest := C.fingerprint([receipts,sequence,rt.stats,stats.total_damage,stats.total_kills,stats.level,stats.xp,stats.materials])
	if t.has_method("witness"): t.witness(name,digest)
	print("TRACE ",name," ",digest.left(16)," hp=",rt.stats.damage," bodies=",rt.stats.peak_live,
		" queue=",rt.stats.peak_queue," work=",rt.stats.peak_work," links=",rt.stats.peak_links,
		" kills=",stats.total_kills," materials=",stats.materials," xp=",stats.xp," healed=",rt.stats.healing,
		" controlled=",rt.stats.control," tested=",rt.stats.peak_tests," pieces=",rt.stats.peak_pieces)
	wm.set_physics_process(true)
