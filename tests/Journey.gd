extends Node
## One ordinary run under scripted player input. Offline by default. Live mode
## uses only the production adapter and stops after the first upgraded wave.
const Pilot := preload("res://tests/Pilot.gd")
const Scripted := preload("res://tests/ScriptedTransport.gd")
const F := preload("res://tests/Fixtures.gd")
const Samples := preload("res://tests/CompositionSamples.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const CombatLog := preload("res://tests/CombatLog.gd")
const Goals := preload("res://scripts/spells/SpellIntent.gd")
const LIVE_LIMIT := 16
const SINGLE_LIMIT := preload("res://scripts/spells/SpellContract.gd").MAX_DECISIONS
const QUESTION_LIMIT := 2
const OBSERVED := ["acquire","arrival","rebound","transfer","turn","depart","copy","jump","swap","hold","release",
	"catch","bank","return","recovery","burn","stun","slow","push","pull","mark","consume","threshold","overlap",
	"stage","wall","slam","blocked","reset_speed","retrieve","absorb","dash","backtrack","exchange","grow","accelerate",
	"bind_target","follow_hit","attach","handoff","orbit_shift","miss_reset","refill",
	"wound","destroyed","fear","panic","charm","ally_hit","roll","grapple","steer","evade","stride","remember","visited","orbit","pursue","bait","pursuit","placed","alarm","surrounded","meet","miss","converge","attract","land","reclaim","fled","lap"]
@export var record_run := false
const WISH := "When I press the cast key, a little clockwork spider should circle me, pin a branching web that slows enemies crossing it, then disappear. Ignite the oldest thread first. I want to see small damaging blasts spread from thread to thread after the spider has gone."
const COUNTER := "Keep the same web, but start the chain from the newest thread, so the last part to be built bursts first."
const DIR := "res://.godot/journey/"
var pilot := Pilot.new()
var game
var main
var wm
var session
var panel
var live := false
var early := false
var route := "offline-scripted"
var promise := ""
var screenshot := false
var report: FileAccess
var started := 0
var wait_ms := 0
var visits := 0
var bosses := []
var abort := ""
var peak_memory := 0
var cleanup := 0
var casts := 0
var errors := 0
var badge: Label
var web_links := 0
var web_trips := 0
var web_seed := false
var web_damage := 0.0
var crossings := 0
var frame_times := []
var last_draw := 0
var replies := 0
var open_prayer := false
var custom_wish := ""
var custom_change := ""
var request_cap := LIVE_LIMIT
var combat_evidence := false
var answered_offer := false
var recorder: CombatLog

func _post_draw() -> void:
	var now := Time.get_ticks_usec()
	if last_draw: frame_times.append(now-last_draw)
	last_draw = now

func _ready() -> void:
	_run.call_deferred()

func _note(line: String) -> void:
	print(line)
	if report!=null:
		report.store_line(line)
		report.flush()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if record_run and not args.is_empty():
		get_tree().quit(2)
		return
	open_prayer = args==PackedStringArray(["--live-prayer"]) or args==PackedStringArray(["--two-waves-open"])
	live = args==PackedStringArray(["--live-smoke"]) or args==PackedStringArray(["--live-prayer"])
	early = record_run or live or open_prayer or args==PackedStringArray(["--two-waves"])
	if not early and not args.is_empty():
		get_tree().quit(2)
		return
	var label := OS.get_environment("UNANSWERED_COMBAT_LABEL")
	if label!="" and early and not record_run:
		recorder = CombatLog.new()
		if not recorder.open(label):
			_note("BLOCKED invalid or occupied combat label | requests=0")
			get_tree().quit(2)
			return
	screenshot = DisplayServer.get_name()!="headless" and not live
	if screenshot:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
		report = FileAccess.open(DIR+"journey.txt",FileAccess.WRITE)
		RenderingServer.frame_post_draw.connect(_post_draw)
	game = get_tree().root.get_node("GameManager")
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	wm = main.wave_manager
	panel = main.shop.prayer
	session = panel.session
	session.decision_complete.connect(_decision)
	session.constraints_checked.connect(_constraints)
	session.action_preview.connect(_actions)
	session.wish_read.connect(_reading)
	if live:
		route = "live-prayer" if open_prayer else "live-smoke"
		if not session.provider.capabilities().configured:
			_note("BLOCKED no configured credential | requests=0")
			_finish(false)
			return
		if open_prayer:
			if not _read_prayer():
				_note("BLOCKED invalid prayer or change | requests=0")
				_finish(false)
				return
			request_cap = SINGLE_LIMIT if custom_change=="" else 2*SINGLE_LIMIT
		session.provider.request_limit = request_cap
	else:
		session.configure(Scripted.new())
		session.provider.pretty_echo = true
		if early: session.provider.request_limit = request_cap
		if open_prayer:
			route = "offline-open-control"
			session.provider.request_limit = SINGLE_LIMIT*2
			custom_wish = "Launch a small frost bolt and slow what it hits."
			custom_change = "Launch it automatically."
		main.front.refresh()
		if screenshot and not record_run:
			var layer := CanvasLayer.new()
			layer.layer = 30
			add_child(layer)
			badge = Label.new()
			layer.add_child(badge)
			badge.position = Vector2(27,79)
			badge.text = "OFFLINE TEST   /   Scripted input and spell tools"
			badge.add_theme_font_size_override("font_size",16)
			badge.add_theme_color_override("font_color",Color("b8d7ee"))
			badge.add_theme_constant_override("outline_size",5)
	await get_tree().process_frame
	_note("ROUTE %s | Godot %s | %s | %s | viewport=%s | 60 Hz"%[route,Engine.get_version_info().string,
		RenderingServer.get_video_adapter_name(),RenderingServer.get_current_rendering_method(),str(get_viewport().get_visible_rect().size)])
	if session.provider.requests!=0 or session.provider.enabled:
		_finish(false)
		return
	seed(1)
	await _still("title",1.6)
	if record_run:
		main.front.header.get_node("Settings").pressed.emit()
		await _still("settings",1.9)
		main.front.options.find_child("Return",true,false).pressed.emit()
	main.front.cards.get_node("CharCard_tank").pressed.emit()
	await _still("character",1.8)
	main.front.start.pressed.emit()
	started = Time.get_ticks_msec()
	game.boss_killed.connect(_boss)
	while game.game_state=="fight" and abort=="":
		await _wave()
		pilot.release()
		if abort!="": break
		if game.game_state=="shop":
			await get_tree().process_frame
			await get_tree().process_frame
			if wm.magic==null and game.enemies.is_empty() and main.get_node("GameObjects").get_child_count()==1:
				cleanup += 1
			else:
				abort = "uncleared arena"
				break
			if early and game.wave==2:
				await _still("market",2.2)
				break
			if not await _shop():
				abort = "audience "+session.phase+" "+session.notice
				break
		elif game.game_state!="win": abort = "defeat"
	pilot.release()
	await get_tree().process_frame
	if screenshot: await _frame("result")
	if not open_prayer:
		_note("WEB links=%d arrivals=%d slow_units=%d applied=%.1f"%[web_links,web_trips,crossings,web_damage])
	var success: bool = web_seed and web_links>=3 and web_trips>=2 and web_damage>0 and game.game_state=="win" and visits==19 and cleanup==19 and bosses==[5,10,15,20] and pilot.purchases>0 and casts>0
	if early:
		var proof: bool = answered_offer and combat_evidence if open_prayer else web_seed and web_links>=3 and web_trips>=2 and web_damage>0
		success = game.game_state=="shop" and game.wave==2 and visits==1 and cleanup==2 \
			and (not live or session.provider.capabilities().verified) and casts>0 and proof
	_finish(success and abort=="" and errors==0)

func _read_prayer() -> bool:
	# Only this opt-in headless test reads two lines. No input on the command
	# line, in environment variables, files, screenshots or diagnostic output.
	print("Enter one fictional game prayer (up to 400 characters), then one optional change (up to 240, blank for none).")
	custom_wish = OS.read_string_from_stdin(1700).strip_edges()
	custom_change = OS.read_string_from_stdin(1700).strip_edges()
	return custom_wish!="" and custom_wish.length()<=session.FIRST and custom_change.length()<=session.REPLY

func _finish(ok: bool) -> void:
	custom_wish = ""
	custom_change = ""
	var elapsed := Time.get_ticks_msec()-started if started else 0
	_note("END %s | %s visits=%d cleanup=%d bosses=%s purchases=%d casts=%d physics_errors=%d peak_MB=%.1f elapsed_ms=%d audience_ms=%d reason=%s"%[
		route,"PASS" if ok else "INCOMPLETE",visits,cleanup,str(bosses),pilot.purchases,casts,errors,peak_memory/1048576.0,elapsed,wait_ms,abort])
	if live:
		if open_prayer and answered_offer:
			_note("REVIEW Technical result only. Check the intended behavior, artwork, and any omissions independently.")
		var nominal: float = (session.totals.input_tokens*0.10+session.totals.output_tokens*0.50)/1000000.0
		_note("LIVE requests=%d limit=%d model=%s proxy=%s input_tokens=%d output_tokens=%d metered_requests=%d missing_usage=%d known_list_usd=%.7f phase=%s status=%s cause=%s"%[
			session.provider.requests,request_cap,session.provider.observed_model,str(session.provider.used_proxy),
			session.totals.input_tokens,session.totals.output_tokens,session.metered_requests,
			session.provider.requests-session.metered_requests,nominal,session.phase,session.notice,session.cause])
	else:
		_note("OFFLINE synthetic_decisions=%d replies=%d peak_bytes=%d api_requests=0 spend_usd=0"%[
			session.provider.requests,replies,session.provider.largest_echo])
	if report!=null: report.close()
	get_tree().quit(0 if ok else 1)

func _constraints(facts: Dictionary) -> void:
	if open_prayer: _note("CHECKED "+JSON.stringify(facts))

func _reading(facts: Dictionary) -> void:
	if open_prayer: _note("WISH "+JSON.stringify(facts))

func _actions(facts: Dictionary) -> void:
	if open_prayer: _note("RESOLVED "+JSON.stringify(facts))

func _decision(operation: String, outcome: String) -> void:
	# Operation is validated against the sent tool list. Outcome comes only
	# from closed codes. Never print the prayer, arguments or provider body.
	var line := "DECISION %s turn=%d round=%d/%d total=%d op=%s result=%s"%[
		route,session.turn,session.decisions,session.turn_limit,session.provider.requests,operation,outcome]
	if live:
		line += " http=%d tx=%d rx=%d in=%d out=%d"%[session.provider.last_http,session.provider.sent_bytes,
			session.provider.received_bytes,session.totals.input_tokens,session.totals.output_tokens]
	_note(line)

func _pause_for(seconds: float) -> void:
	if record_run: await get_tree().create_timer(seconds).timeout

func _still(label: String, seconds := 0.0) -> void:
	if not record_run or not screenshot: return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.save_png(DIR+label+".png")!=OK: errors += 1
	if seconds>0: await _pause_for(seconds)

func _boss(_kind: String) -> void:
	bosses.append(game.wave)
	_note("BOSS wave=%d tick=%d kills=%d"%[game.wave,wm.age,game.player_stats.total_kills])

func _frame(name_id: String) -> void:
	if not screenshot: return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.save_jpg(DIR+name_id+".jpg",0.94)!=OK: errors += 1

func _wave() -> void:
	var wave: int = game.wave
	pilot.mixed = open_prayer and wave==2
	var runtime = wm.magic
	# Defeat resets the book synchronously, before the observer sees the
	# final tick. Keep the design that *entered* this wave for comparison.
	var plan: Dictionary = game.book.design.duplicate(true) if runtime!=null and open_prayer and wave==2 else {}
	if plan.has("actions") or plan.has("reading"):
		runtime.monitor = preload("res://scripts/spells/ActionWitness.gd").new()
	if runtime!=null and runtime.spell.id!=promise:
		abort = "wrong binding"
		return
	var log_wave := recorder!=null and wave==2 and runtime!=null
	if log_wave:
		if wm.age!=0 or runtime.tick!=-1:
			abort = "missed combat start"
			return
		if recorder.destination!="":
			var api = session.provider
			if not recorder.start(route,api.observed_model if live else "OFFLINE",api.requests if live else 0,
					live and api.capabilities().verified,game.book.run_seed,runtime.spell):
				abort = "unverified record"
				return
	if badge!=null: badge.show()
	var samples := []
	var events := {}
	var spawned := {}
	var slots := {}
	var render := []
	var max_units := 0
	var max_objects := 0
	var first_boss := 0
	var next := 140 if wave==2 else 0
	var logged := -1
	var st := Time.get_ticks_msec()
	frame_times.clear()
	last_draw = 0
	while game.game_state=="fight":
		if wm.age>14400:
			abort = "wave stalled"
			break
		if wm.age%5==0: pilot.move(main,game)
		if open_prayer and runtime!=null and runtime.spell.choice.get("mode")=="manual" and \
				runtime.manual!=1+runtime.stats.casts%2:
			pilot.press(main,KEY_E)
		if runtime!=null and runtime.spell.trigger=="invoke" and runtime.tick+1>=runtime.ready_at and wm.age>=next and (wave!=2 or pilot.sturdy<164 or pilot.closest_dist<84):
			pilot.cast(main)
			next = wm.age+30
		await get_tree().physics_frame
		if wm.age==logged: continue
		logged = wm.age
		if wm.age>0: samples.append(wm.last_step_usec)
		if is_instance_valid(wm.spell_view): render.append(wm.spell_view.last_usec)
		peak_memory = maxi(peak_memory,OS.get_static_memory_usage())
		max_units = maxi(max_units,game.enemies.size())
		max_objects = maxi(max_objects,main.get_node("GameObjects").get_child_count())
		if runtime!=null:
			if log_wave: recorder.sample(runtime)
			if runtime.fault!="":
				abort = runtime.fault
				errors += 1
				break
			if wave==2:
				web_damage = runtime.stats.damage
				crossings = runtime.stats.slow
				web_links = maxi(web_links,runtime.stats.peak_links)
				for event in runtime.events:
					if open_prayer:
						if event.kind=="spawn": spawned[event.type] = spawned.get(event.type,0)+1
						elif event.kind=="cast" and event.has("slot"): slots[event.slot] = slots.get(event.slot,0)+1
						elif event.kind in OBSERVED: events[event.kind] = events.get(event.kind,0)+1
					if event.kind=="arrival":
						web_trips += 1
						if record_run and web_trips in [1,7,13,19]:
							_still("signal-"+str(web_trips))
		if wave%5==0 and first_boss==0 and not get_tree().get_nodes_in_group("bosses").is_empty():
			first_boss = wm.age
			_note("SPAWN wave=%d boss_at=%d"%[wave,first_boss])
		if record_run and screenshot and game.game_state=="fight":
			if wm.age in [260,520,750,900,1020,1140,1180,1275]:
				_still("arena-%d-%d"%[wave,wm.age])
		elif screenshot and game.game_state=="fight" and wave in [1,2,5,10,15,19,20]:
			var capture: bool = wave in [2,19] and wm.age>=600 and wm.age<=841 and wm.age%6==0
			if first_boss>0 and wm.age-first_boss<=180 and wm.age%9==0: capture = true
			if capture or wm.age in [360,750,1200]: _frame("w%02d-%05d"%[wave,wm.age])
	if log_wave and recorder.destination!="":
		if recorder.save(runtime):
			_note("CAPTURE id=%s mechanics=%s sampled_ticks=%d"%[promise,runtime.spell.mechanics,recorder.last+1])
		else: abort = "record unavailable"
	var summary: Dictionary = runtime.stats if runtime!=null else {}
	if open_prayer and wave==2 and not summary.is_empty():
		combat_evidence = summary.damage>0 or summary.blocked>0 or summary.slow>0 or summary.control>0 or summary.displacement>0 or summary.healing>0
		if summary.has("travel"):
			combat_evidence = combat_evidence or summary.travel>0 or summary.swaps>0 or summary.retrieved>0
			_note("EVIDENCE owner_travel_px=%.1f swaps=%d materials_retrieved=%d"%[summary.travel,summary.swaps,summary.retrieved])
		_note(("EVIDENCE casts=%d active=%d links=%d hits=%d damage=%.1f slow=%.1f displacement=%.1f control=%d blocked=%.1f healing=%.1f"+
			" owner_travel_px=%.1f swaps=%d materials_retrieved=%d")%[
			summary.casts,summary.peak_live,summary.peak_links,summary.hits,summary.damage,summary.slow,
			summary.displacement,summary.control,summary.blocked,summary.healing,
			summary.get("travel",0.0),summary.get("swaps",0),summary.get("retrieved",0)])
		_note("EVIDENCE spawned_by_type=%s events=%s"%[JSON.stringify(spawned),JSON.stringify(events)])
		var unobserved := Evidence.unobserved(runtime.spell.effective,{"seen":spawned,"evidence":runtime.evidence})
		_note("EVIDENCE branches=%s paid_or_observed=%s unconfirmed=%s"%[
			JSON.stringify(slots),JSON.stringify(runtime.evidence.keys()),JSON.stringify(unobserved)])
		var trace: Dictionary = runtime.monitor.result() if runtime.monitor else {}
		_note("EVIDENCE graph_coverage="+JSON.stringify(Evidence.coverage(runtime.spell.effective,spawned,trace)))
		if plan.has("reading") and runtime.monitor:
			var checked := preload("res://scripts/spells/WishMeasure.gd").assess(plan.reading,trace,plan.get("assigned",[]))
			_note("EVIDENCE wish_payoffs="+JSON.stringify(checked))
			for update in ["relation","addition","regroup"]:
				if not plan.has(update): continue
				var revised := preload("res://scripts/spells/WishMeasure.gd").assess(plan[update].tests,trace,plan.get("assigned",[]))
				_note("EVIDENCE "+update+"_payoffs="+JSON.stringify(revised))
		if plan.has("actions") and runtime.monitor:
			var observed: Dictionary = trace
			var measured := preload("res://scripts/spells/ActionProof.gd").assess(plan.actions,observed)
			_note("EVIDENCE causal_payoffs=%s guards=%s reversed=%s"%[JSON.stringify(measured),
				JSON.stringify(observed.gates),JSON.stringify(observed.reversed)])
		if not plan.get("signature",[]).is_empty():
			var unproven := Evidence.Bindings.missing(runtime.spell.effective,plan,{"seen":spawned,"evidence":runtime.evidence})
			_note("EVIDENCE requested_signature=%s unverified_in_wave=%s"%[JSON.stringify(plan.signature),JSON.stringify(unproven)])
		if not plan.get("interactions",[]).is_empty():
			var gaps := Goals.missing(runtime.spell.effective,plan,{"seen":spawned,"evidence":runtime.evidence})
			_note("EVIDENCE requested_interactions=%s unverified_in_wave=%s"%[JSON.stringify(plan.interactions),JSON.stringify(gaps)])
		if not combat_evidence: _note("EVIDENCE no measured combat payoff in this wave. Review the card and launch.")
	casts += int(summary.get("casts",0))
	samples.sort()
	render.sort()
	if screenshot and not frame_times.is_empty():
		frame_times.sort()
		_note("PRESENT %02d frames=%d p95_us=%d p99_us=%d max_us=%d"%[wave,frame_times.size(),
			percentile(frame_times,0.95),percentile(frame_times,0.99),frame_times.back()])
	_note("WAVE %02d ticks=%d ms=%d hp=%.1f kills=%d balance=%d guns=%d enemies=%d nodes=%d casts=%d spell_hp=%.1f active=%d links=%d queue=%d p95_us=%d p99_us=%d max_us=%d view95_us=%d"%[
		wave,wm.age,Time.get_ticks_msec()-st,game.player_stats.hp,game.player_stats.total_kills,game.player_stats.materials,
		game.player_weapons.size(),max_units,max_objects,summary.get("casts",0),summary.get("damage",0.0),summary.get("peak_live",0),
		summary.get("peak_links",0),summary.get("peak_queue",0),percentile(samples,0.95),percentile(samples,0.99),
		percentile(samples,1.0),percentile(render,0.95)])

static func percentile(samples: Array, part: float) -> int:
	return 0 if samples.is_empty() else samples[maxi(0,ceili(part*samples.size())-1)]

func _send(text: String) -> bool:
	panel.editor.grab_focus()
	if record_run:
		for i in range(0,text.length(),2):
			panel.editor.insert_text_at_caret(text.substr(i,2))
			await _pause_for(0.07)
		await _pause_for(0.8)
	else:
		panel.editor.text = text
		panel.editor.text_changed.emit()
	var answered := []
	while true:
		if panel.send_btn.disabled or not panel.send_btn.is_visible_in_tree() or session.provider.remaining(1)==0: return false
		panel.send_btn.pressed.emit()
		await get_tree().process_frame
		var deadline := Time.get_ticks_msec()+245000
		while panel.waiting() and Time.get_ticks_msec()<deadline:
			if DisplayServer.get_name()=="headless": OS.delay_msec(4)
			await get_tree().process_frame
		_note("TURN %s phase=%s decisions=%d repairs=%d status=%s cause=%s"%[
			route,session.phase,session.decisions,session.repairs,session.notice,session.cause])
		if session.phase=="offered": return true
		if session.phase!="clarify" or replies>=QUESTION_LIMIT or session.axis in answered or session.provider.remaining(1)==0:
			return false
		replies += 1
		answered.append(session.axis)
		await _still("prayer",2.7)
		var count: int = session.provider.requests
		if not _click("Suggest") or panel.editor.text.is_empty() or count!=session.provider.requests: return false
		await _still("reply",2.1)
	return false

func _click(name_id: String) -> bool:
	var b := panel.audience.find_child(name_id,true,false) as Button
	if b==null or b.disabled or not b.is_visible_in_tree(): return false
	b.pressed.emit()
	return true

func _web_order(spell: Dictionary) -> String:
	var links := []
	for i in spell.effective.bodies.size():
		var b: Dictionary = spell.effective.bodies[i]
		if b.kind=="link" and b.degree>=3: links.append(i+1)
	for rule in spell.effective.rules:
		if rule.select.get("body",0) in links and rule.actions.any(func(a):return a.kind=="travel"):
			return rule.select.get("order","")
	return ""

func _try_offer() -> bool:
	var offer: String = session.current_offer().id
	var count: int = session.provider.requests
	if not _click("TrySpell") or main.shop.trial==null: return false
	var test = main.shop.trial.runtime
	pilot.press(main,KEY_Q)
	for i in 224:
		await get_tree().physics_frame
		if i==105: await _still("trial")
		if i==164: await _still("trial-signal")
	if test.fault!="" or test.stats.casts!=1 or test.stats.peak_links<1: return false
	_note("PRACTICE offline casts=%d peak_links=%d requests=%d"%[test.stats.casts,test.stats.peak_links,session.provider.requests-count])
	pilot.press(main,KEY_ESCAPE)
	await get_tree().process_frame
	return main.shop.trial==null and test.stopped and not game.book.settled and session.current_offer().id==offer and session.provider.requests==count

func _negotiate() -> bool:
	if session.provider.requests!=0 or session.provider.enabled or panel.connect_btn.disabled: return false
	await _still("greeting",2.0)
	panel.connect_btn.pressed.emit()
	if open_prayer: return await _negotiate_open()
	if not live:
		session.provider.script_calls = Samples.spinner()
		session.provider.script_calls.insert(1,["ask",{"axis":"timing"}])
	var prayer := WISH
	if record_run: prayer = "can i get a little spider that runs around me and makes a web? it should slow stuff down then go boom from the oldest thread to the next one"
	if not await _send(prayer): return false
	var original: Dictionary = session.current_offer().spell.data
	if live and not session.provider.capabilities().verified: return false
	if not live and (not session.provider.handled or not session.provider.valid_request or replies!=1): return false
	await _still("offer",4.1)
	if _web_order(original)!="first" or original.style.fit!="direct": return false
	if not live and not await _try_offer(): return false
	if not live:
		var change := {"proposal":2,"changes":[{"part":2,"change":{"kind":"pulse_start","value":"newest"}}]}
		session.provider.script_calls = [["refine",change],["offer",Samples.offer(4)]]
	if session.provider.remaining(2)<2: return false
	if not await _send("wait can the newest thread blow up first instead?" if record_run else COUNTER): return false
	var altered: Dictionary = session.current_offer().spell.data
	web_seed = _web_order(altered)=="last" and altered.mechanics!=original.mechanics and altered.style.fit=="direct"
	if not web_seed or session.offers.size()!=2: return false
	_note("COUNTER source=first revised=last power=%d -> %d"%[original.bounds.power,altered.bounds.power])
	await get_tree().process_frame
	await _frame("counter")
	await _still("counter",3.9)
	return _click("Bind")

func _negotiate_open() -> bool:
	# No checking player words or expecting a particular kind of weapon.
	# This tests transport→verified card→equip→cast. A human must judge fit.
	if not live:
		# Exercise the same priced action route as a new prayer. This
		# offline fixture never runs on a connected turn.
		# Defer the UI test class until Godot has installed its autoloads.
		session.provider.script_calls = load("res://tests/Weaving.gd").example()
	if not await _send(custom_wish): return false
	if live and not session.provider.capabilities().verified: return false
	if not live and not session.provider.handled: return false
	var first: Dictionary = session.current_offer().spell.data
	_evidence(first)
	if custom_change!="":
		if session.provider.remaining(3)<3: return false
		if not live:
			var reading = load("res://tests/WishFlow.gd")
			var clauses := [reading.clause("creation","fly","any","automatic","smaller"),reading.clause("foe","slow","any","on_hit","any",7,10)]
			session.provider.script_calls = [["read_wish",reading.packet_for(reading.read(clauses))],
				["adjust_cast",{"proposal":2,"trigger":"auto","cadence":"adaptive"}],reading.offer(["met","met"],4)]
		if not await _send(custom_change): return false
		var altered: Dictionary = session.current_offer().spell.data
		if session.offers.size()!=2 or altered.id==first.id: return false
		_evidence(altered)
		_note("CHANGE mechanics=%s appearance=%s"%[str(first.mechanics!=altered.mechanics),str(first.art!=altered.art)])
	answered_offer = true
	return _click("Bind")

func _evidence(spell: Dictionary) -> void:
	# Game-authored facts from the immutable card only, never provider text.
	var trial: Dictionary = session.current_offer().report
	var warning := Lines.caution(trial,true)
	if trial.has("comparison"):
		var assessment := {"self":trial.comparison,"tested":trial.wish_check}
		if trial.has("original_check"):
			assessment.original = trial.original_check
			for key in ["added_effect","revised_link","revised_group","revised_anchor"]:
				if trial.has(key): assessment[key] = trial[key]
		_note("COMPARISON "+JSON.stringify(assessment))
	var fit: String = "conditional" if warning!="" and spell.style.fit=="direct" else spell.style.fit
	_note("CARD fit=%s trigger=%s cooldown=%d parts=%d rules=%d power=%d/%d"%[
		fit,spell.trigger,spell.cooldown,spell.effective.bodies.size(),spell.effective.rules.size(),
		spell.bounds.power,spell.bounds.budget])
	_note("CARD "+Lines.summary(spell))
	_note("CARD "+Lines.brief(spell))
	for fact in Lines.timeline(spell): _note("RULE "+fact)
	if warning!="": _note("CARD "+warning)
	_note("TRIAL samples=%d seen_types=%d/%d events=%s"%[trial.samples,trial.seen.size(),
		spell.effective.bodies.size(),JSON.stringify(trial.cues)])
	for i in spell.art.size():
		var drawing: Dictionary = spell.art[i]
		var shapes := PackedStringArray()
		for p in drawing.parts:
			shapes.append(p.role+"-"+p.shape+("*2" if p.mirror!="none" else ""))
		_note("FIGURE %d %s %s %s"%[i+1,drawing.palette,drawing.motion," ".join(shapes)])
	if spell.style.fit!="direct": _note("CARD "+Lines.omission(spell))

func _replace() -> bool:
	# No speculative live calls. This visit exists only on the offline route.
	var old: String = game.book.identity()
	session.provider.plan(F.carrier())
	if not await _send("A moving familiar that captures one foe and leaves a poisonous mist."): return false
	if not _click("Bind"): return false
	if not _click("NeverMind") or game.book.identity()!=old: return false
	if not _click("Bind"): return false
	await get_tree().process_frame
	if not _click("Replace"): return false
	return game.book.identity()!=old

func _shop() -> bool:
	if badge!=null: badge.hide()
	visits += 1
	var before := Time.get_ticks_msec()
	if visits>=2: pilot.shop_for_wave(main.shop,game)
	main.shop.tab_prayer_btn.pressed.emit()
	if visits==1:
		if not await _negotiate(): return false
	elif not live and visits==4:
		if not await _replace(): return false
	elif visits in [2,5,10,15,18]:
		panel.pass_btn.pressed.emit()
	while session.phase in ["upgrading","choosing"]:
		var deadline := Time.get_ticks_msec()+60000
		while session.phase=="upgrading" and Time.get_ticks_msec()<deadline:
			if DisplayServer.get_name()=="headless": OS.delay_msec(6)
			await get_tree().process_frame
		if session.phase!="choosing" or game.book.choices.size()!=3: return false
		var pick := 0
		var was: int = game.book.equipped.data.bounds.power
		for i in 3:
			if game.book.choices[i].change.field=="damage":
				pick = i
				break
		var selected: Dictionary = game.book.choices[pick]
		if visits in [1,4]:
			await get_tree().process_frame
			await _frame("upgrade-"+str(visits))
			await _still("upgrades",3.9)
		var left: int = game.book.pending()
		if not _click("Choose"+str(pick)) or game.book.pending()!=left-1: return false
		if (session.phase=="settled")!=(left==1): return false
		_note("UPGRADE visit=%d field=%s before=%d after=%d"%[visits,selected.change.field,was,game.book.equipped.data.bounds.power])
		if visits==1 and not open_prayer and selected.change.id<0: return false
	if not live and visits==5:
		session.enable(false)
		_note("DISCONNECTED retaining the equipped spell")
	promise = game.book.identity()
	if promise=="": return false
	if record_run:
		await _still("equipped",2.8)
		main.shop.cancel_btn.pressed.emit()
		await _still("weapons",2.1)
		main.shop.tab_body_btn.pressed.emit()
		await _still("training",1.8)
		main.shop.tab_item_btn.pressed.emit()
		await _still("relics",1.8)
	# Continue starts the simulation synchronously. Return directly into
	# _wave so even a long first render frame cannot hide any physics ticks.
	main.shop.continue_btn.pressed.emit()
	wait_ms += Time.get_ticks_msec()-before
	return game.game_state=="fight" and game.wave==visits+1 and not game.book.open
