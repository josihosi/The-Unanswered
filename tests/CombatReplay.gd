extends SceneTree
## Replay a local Journey receipt offline. This is a new simulation using
## the recorded, recompiled weapon. It never counts as a model decision.
const Log := preload("res://tests/CombatLog.gd")
const Strict := preload("res://scripts/spells/StrictJson.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")

class Probe extends "res://tests/Pilot.gd":
	# Alternate human inputs only. No stat, damage, enemy or spawn writes.
	# This is deliberately separate from reproducing the recorded wave.
	var mode := ""

	func move(main, state) -> void:
		if state.wave!=2: return super.move(main,state)
		var at: Vector2 = main.player.global_position
		var aim: Vector2 = main.ARENA_RECT.get_center()
		closest_dist = INF
		sturdy = INF
		for enemy in state.enemies.values():
			if not enemy.targetable(): continue
			var dist := at.distance_to(enemy.global_position)
			if enemy.hp>24: sturdy = minf(sturdy,dist)
			if dist>=closest_dist: continue
			closest_dist = dist
			aim = enemy.global_position
		var tick: int = main.wave_manager.age
		var dir := at.direction_to(aim)
		if mode=="shuttle" and tick%180>=90: dir = -dir
		if mode=="perimeter":
			var edge: Rect2 = main.ARENA_RECT.grow(-32)
			var goals := [edge.position,Vector2(edge.end.x,edge.position.y),edge.end,Vector2(edge.position.x,edge.end.y)]
			dir = at.direction_to(goals[floori(tick/390.0)%4])
		steer_toward(main,dir,aim)

class Review extends "res://tests/Journey.gd":
	const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
	const Balance := preload("res://scripts/spells/SpellBalancer.gd")
	var receipt: Dictionary
	var plan
	var directory := ""
	var start := 0
	var stop := 0
	var frame := 0
	var probe := ""

	func _ready():
		_run_control.call_deferred()

	func fail(code: String):
		print("REPLAY FAILED ",code)
		get_tree().quit(1)

	func _run_control():
		game = get_tree().root.get_node("GameManager")
		# This expedited PNG-only review has no audio track. At hundreds
		# of physics ticks per second the real-time audio mixer could
		# otherwise still hold active voices on exit.
		if directory!="": get_tree().root.get_node("AudioBus")._streams.clear()
		main = load("res://scenes/Main.tscn").instantiate()
		get_tree().root.add_child(main)
		get_tree().current_scene = main
		wm = main.wave_manager
		panel = main.shop.prayer
		session = panel.session
		if session.provider.enabled or session.provider.capabilities().configured: return fail("isolated environment required")
		open_prayer = receipt.route in ["live-prayer","offline-open-control"]
		if probe!="":
			var alternate := Probe.new()
			alternate.mode = probe
			pilot = alternate
			print("OFFLINE PROBE · changed inputs, separate from the recorded encounter")
		await get_tree().process_frame
		seed(1)
		main.front.cards.get_node("CharCard_tank").pressed.emit()
		main.front.start.pressed.emit()
		if str(game.book.run_seed)!=receipt.run_seed: return fail("run seed")
		await _wave()
		pilot.release()
		await get_tree().process_frame
		await get_tree().process_frame
		if game.game_state!="shop" or game.wave!=1 or abort!="": return fail("first wave")
		var book = game.book
		var balance := Balance.new()
		var result: Dictionary = balance.evaluate(plan)
		if not result.get("ok",false): return fail("invalid trial")
		var voucher: Dictionary = book.issue(plan,1,result)
		if voucher.is_empty() or not book.bind(voucher.id,1,false): return fail("binding")
		var choices := Draft.generate(book.upgrade_context(),balance)
		if not book.accept_choices(choices): return fail("choices")
		var chosen: Dictionary = book.choices[0]
		for card in book.choices:
			if card.change.field=="damage":
				chosen = card
				break
		if not book.choose(chosen.id,game.player_stats): return fail("upgrade")
		promise = book.identity()
		if promise!=receipt.identity or book.equipped.data.mechanics!=receipt.mechanics: return fail("upgraded identity")
		main.shop.continue_btn.pressed.emit()
		if wm.magic==null or game.wave!=2: return fail("wave 2")
		var fight = wm.magic
		recorder = CombatLog.new()
		if directory!="": recorder.stepped.connect(_frame_out)
		await _wave()
		pilot.release()
		await get_tree().process_frame
		if session.provider.requests!=0 or abort!="" or not fight.stopped or fight.fault!="": return fail("end or API")
		if not recorder.complete(fight): return fail("incomplete sampling")
		var actual := recorder.result(fight)
		if probe!="":
			print("PROBE FINISHED inputs=",probe," id=",promise," state=",game.game_state," replay_requests=0")
			get_tree().quit(0)
			return
		if actual.stats.size()!=receipt.stats.size(): return fail("metric count")
		for key in actual.stats:
			var n = receipt.stats.get(key)
			if not (n is int or n is float) or not is_finite(n) or absf(float(n)-float(actual.stats[key]))>0.00001:
				return fail("metric "+key)
		for key in ["evidence","event_counts","events","positions","ticks","aims"]:
			if actual[key]!=receipt.get(key): return fail(key)
		if not Log.same_samples(actual.event_samples,receipt.get("event_samples")): return fail("event_samples")
		print("REPLAY MATCH origin=",receipt.model," id=",promise," casts=",fight.stats.casts,
			" damage=",fight.stats.damage," events=",actual.events," frames=",frame," replay_requests=0")
		get_tree().quit(0)

	func _frame_out(tick: int) -> void:
		if tick<start or tick>=stop or (tick-start)%3!=0: return
		RenderingServer.force_draw(false,0.05)
		var img := get_viewport().get_texture().get_image()
		if img==null or img.get_width()!=1280 or img.get_height()!=720 or img.save_png(directory+"/%04d.png"%frame)!=OK:
			fail("frame")
			return
		frame += 1

# No load(), resource paths, scripts or object deserialization from input.
static func validate(d: Dictionary) -> Dictionary:
	if d.get("format")!=Log.FORMAT or d.get("rules")!=C.RULES or d.get("engine")!=Engine.get_version_info().string:
		return {}
	if d.get("wave")!=2 or d.get("fault")!="" or d.get("stopped")!=true or not d.get("run_seed") is String: return {}
	for key in ["events","positions","aims"]:
		if not d.get(key) is String or d[key].length()!=64 or not d[key].is_valid_hex_number(false): return {}
	if d.get("route") not in Log.KINDS or not d.get("requests") is int: return {}
	if d.route.begins_with("live-"):
		var limit: int = C.MAX_DECISIONS*2 if d.route=="live-prayer" else 16
		if not Log.Wire._model(d.get("model")) or d.requests<=0 or d.requests>limit: return {}
	elif d.get("model")!="OFFLINE" or d.requests!=0: return {}
	if not d.get("source") is Dictionary or not d.get("upgrades") is Array or not d.get("stats") is Dictionary: return {}
	if d.upgrades.size()>1: return {}
	for change in d.upgrades:
		if not change is Dictionary or change.size()!=2 or not change.get("id") is int or not change.get("field") is String:
			return {}
	var raw := Compiler.compile(d.source,true)
	if not raw.has("spell"): return {}
	var revised := Compiler.compile(d.source,true,{},d.upgrades)
	if not revised.has("spell"): return {}
	var plan: Dictionary = revised.spell.data
	if plan.id!=d.get("identity") or plan.mechanics!=d.get("mechanics") or plan.topology!=d.get("topology"): return {}
	return raw

func _initialize():
	_begin.call_deferred()

func _begin():
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1,2,4] or not args[0].is_absolute_path(): quit(2); return
	if args.size()==2 and args[1] not in ["contact","shuttle","perimeter"]: quit(2); return
	var f := FileAccess.open(args[0],FileAccess.READ)
	if f==null or f.get_length()>Log.LIMIT: quit(2); return
	var decoded := Strict.decode(f.get_buffer(f.get_length()),Log.LIMIT,true)
	f.close()
	if not decoded.ok or not decoded.value is Dictionary: quit(2); return
	var d: Dictionary = decoded.value
	var raw := validate(d)
	if raw.is_empty():
		print("REPLAY FAILED invalid receipt or identity")
		quit(2)
		return
	var stage := Review.new()
	stage.receipt = d
	stage.plan = raw.spell
	if args.size()==2: stage.probe = args[1]
	if args.size()==4:
		stage.directory = args[1]
		stage.start = int(args[2])
		stage.stop = int(args[3])
		if not stage.directory.is_absolute_path() or not DirAccess.dir_exists_absolute(stage.directory) or \
				not DirAccess.get_files_at(stage.directory).is_empty() or stage.start<0 or stage.stop>1560 or \
				stage.stop<=stage.start or stage.stop-stage.start>540 or DisplayServer.get_name()=="headless":
			stage.free()
			quit(2)
			return
	root.add_child(stage)
