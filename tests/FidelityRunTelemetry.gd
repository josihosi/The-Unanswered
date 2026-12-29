extends Node
## A reproducible controller, not a balance oracle or a human playtest.
## --fidelity-test --map=cloister --role=warden --seed=18027
## Optional --starter=moonring|thorn_wisp --gifts=swift|ward --through=5
## Checkpoints end only after a genuinely cleared trial and are not wins.
## Use an isolated user directory. No model requests, state injection, forced kills
## or timer manipulation. Additional prayers use explicit authored receipts.
const Starter := preload("res://scripts/spells/StarterPrayer.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Adapter := preload("res://scripts/prayer/ModelAdapter.gd")
const MOVES := ["move_left","move_right","move_up","move_down"]
const WATCHDOG_MSEC := 1800000 # bookkeeping watchdog, not a game timer
const MAX_WAVE_TICKS := 21600 # 6 minutes at the unmodified 60 Hz simulation.
var main
var started := 0
var map_id := "cloister"
var role_id := "warden"
var difficulty := "normal"
var run_seed := 18027
var authored := []
var next_authored := 0
var wave_record := {}
var seen := {}
var _realm_activity:={}
var previous_choices := 0
var total_choices := 0
var total_options := 0
var altar_count := 0
var valve_count := 0
var last_secret := false
var last_capture := 0
var purchase_count := 0
var slot_casts := []
var slot_damage := []
var slot_control := []
var slot_slow := []
var slot_displacement := []
var slot_blocked := []
var wave_kills := 0
var wave_start_wallet := 0
var wave_start_hp := 0.0
var interlude_ticks := 0
var shop_ticks := 0
var controller_ticks := 0
var result := ""
var starter_only := false
var normal_proof_fixture:=false
const SPIKE_FIELDS:=["outer","sweep","legs","targets","pulse","contacts","relay","trips","burn_ticks","intercept","wall_legs","burst","acquire"]
var starter_id := "sunshard"
var gift_style := "none"
var prioritize_gift:=false
var daring_policy:=false
var daring_last_state:="available"
var daring_start_hp:=0.0
var daring_start_wallet:=0
var through_trial := 20
var offline_additions:=false
var companion_id:=""
var companion_first:=false
var attack_limit:=2
var offline_attacks:=1
var authored_spend:=0
var companion_spend:=0
var resonance_sample:={}
var gift_spend := 0
var gift_pages := {}
var peak_slots := 0
var binding_spend := 0
var body_spend := 0
var _step_samples: Array[int]=[]
var _last_hp:=0.0
var _hp_loss:=0.0
var _hp_gain:=0.0

func _ready() -> void:
	_run.call_deferred()

func _emit(event:String, data:Dictionary) -> void:
	print("FIDELITY_RUN ",JSON.stringify({"event":event,"map":map_id,"role":role_id,"seed":run_seed,"difficulty":difficulty}.merged(data,true)))

func _arg(name:String, fallback:String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+name+"="): return a.get_slice("=",1)
	return fallback

func _stop_movement() -> void:
	for a in MOVES: Input.action_release(a)

func _move(dir:Vector2) -> void:
	_stop_movement()
	if dir.x < -0.22: Input.action_press("move_left")
	if dir.x > 0.22: Input.action_press("move_right")
	if dir.y < -0.22: Input.action_press("move_up")
	if dir.y > 0.22: Input.action_press("move_down")

func _interact() -> void:
	# Production interaction dispatch (same method the E action invokes).
	main.director.interact()

func _fixture_prayers() -> void:
	# Distinct, conservative variants of the production-authored starter.
	# Every variant must compile AND pass measured Book.issue authority.
	var first:=Starter.compile()
	if not first.has("spell"): return
	# All auto-directed, so each slot works without a hidden action injection.
	var variants := [
		["Dusklance",90,18,8,480,"ice"],
		["Kindled comet",120,24,10,420,"gold"],
		["Silver needle",48,8,4,700,"ice"],
		["Moonstone",150,30,11,330,"gold"],
		["Pale spark",60,10,6,520,"ice"],
	]
	var balance:=Balance.new()
	for v in variants:
		var s:Dictionary=first.spell.data.source.duplicate(true)
		s.cast.cooldown=v[1]
		s.payloads[0].effects[0].amount=v[2]
		s.bodies[0].shape.radius=v[3]
		s.bodies[0].path.speed=v[4]
		s.drawings[0].palette=v[5]
		var compiled:=Compiler.compile(s)
		if not compiled.has("spell"):
			_emit("authored_compile_rejected",{"name":v[0]})
			continue
		var report:=balance.evaluate(compiled.spell)
		authored.append({"name":v[0],"spell":compiled.spell,"report":report})
	_emit("authored_fixture_inventory",{"candidates":authored.size(),"source":"offline authored; production compiler and measured proof"})

func _run() -> void:
	started=Time.get_ticks_msec()
	map_id=_arg("map",map_id)
	role_id=_arg("role",role_id)
	difficulty=_arg("difficulty",difficulty)
	run_seed=int(_arg("seed",str(run_seed)))
	normal_proof_fixture="--normal-proof-fixture" in OS.get_cmdline_user_args()
	starter_only="--starter-only" in OS.get_cmdline_user_args() or normal_proof_fixture
	starter_id=_arg("starter",starter_id)
	gift_style=_arg("gifts",gift_style)
	prioritize_gift="--prioritize-gift" in OS.get_cmdline_user_args()
	daring_policy="--daring-vigil" in OS.get_cmdline_user_args()
	offline_additions="--offline-additions" in OS.get_cmdline_user_args()
	companion_id=_arg("companion",companion_id)
	companion_first="--companion-first" in OS.get_cmdline_user_args()
	attack_limit=clampi(int(_arg("attack-limit",str(attack_limit))),1,3)
	through_trial=clampi(int(_arg("through",str(through_trial))),1,20)
	if starter_id not in Starter.IDS or gift_style not in ["none","swift","ward"] or companion_id not in ["","rain_bead","knell"]:
		await _finish("fixture_error_loadout_policy",1)
		return
	seed(run_seed)
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	if not GameManager.fidelity_mode or main.director==null:
		await _finish("fixture_error_fidelity_flag_missing",1)
		return
	if not GameManager.map_unlocked(map_id):
		await _finish("fixture_error_map_locked",1)
		return
	if main.front.campaign_page=="home":main.title_screen.find_child("BeginCampaign" if normal_proof_fixture else "OfflinePractice",true,false).pressed.emit()
	var map_button=main.title_screen.find_child("MapCard_"+map_id,true,false)
	var role_button=main.title_screen.find_child("CharCard_"+role_id,true,false)
	if map_button==null or role_button==null or map_button.disabled or role_button.disabled:
		await _finish("fixture_error_invalid_map_or_role",1)
		return
	# Replace the adapter before any prayer, with an inert disabled adapter.
	main.shop.prayer.session.configure(Adapter.new())
	if not starter_only: _fixture_prayers()
	map_button.pressed.emit()
	if GameManager.selected_map!=map_id:
		await _finish("fixture_error_title_selection",1)
		return
	var mode_button:Button=main.title_screen.find_child("HardMode" if difficulty=="hard" else "NormalMode",true,false)
	if difficulty not in ["normal","hard"] or not is_instance_valid(mode_button) or mode_button.disabled:
		await _finish("fixture_error_difficulty_locked",1)
		return
	mode_button.pressed.emit()
	if GameManager.selected_difficulty!=difficulty:
		await _finish("fixture_error_difficulty_selection",1)
		return
	if not main.front.choose_pilgrim.is_visible_in_tree():
		await _finish("fixture_error_realm_page",1)
		return
	main.front.choose_pilgrim.pressed.emit()
	if not role_button.is_visible_in_tree() or not main.front.start.is_visible_in_tree():
		await _finish("fixture_error_pilgrim_page",1)
		return
	role_button.pressed.emit()
	if GameManager.selected_character!=role_id:
		await _finish("fixture_error_pilgrim_selection",1)
		return
	seed(run_seed)
	main.title_screen.get_node("Panel/VBox/StartBtn").pressed.emit()
	if GameManager.run_difficulty!=difficulty:
		await _finish("fixture_error_difficulty_not_committed",1)
		return
	_emit("begin",{"native_seed":GameManager.run_seed,"layout":main.director.map.get("layout_id","canonical"),"provider":"disabled, actual normal authority with fixture proof" if normal_proof_fixture else "disabled offline","starter_only":starter_only,"starter":starter_id,"gift_policy":gift_style,"prioritize_gift":prioritize_gift,"daring_policy":daring_policy,"offline_additions":offline_additions,"companion":companion_id,"companion_first":companion_first,"attack_limit":attack_limit,"through_trial":through_trial,"max_hp":GameManager.player_stats.max_hp})
	while true:
		await get_tree().physics_frame
		controller_ticks+=1
		var state:String=GameManager.game_state
		if not wave_record.is_empty() and state!="fight":
			_end_wave(state)
			if state=="interlude" and GameManager.wave>=through_trial and through_trial<20:
				await _finish("checkpoint_"+str(through_trial),0)
				return
		if state in ["gameover","win"]:
			await _finish(state,0)
			return
		if Time.get_ticks_msec()-started>WATCHDOG_MSEC:
			if not wave_record.is_empty(): _end_wave("wall_watchdog")
			await _finish("wall_watchdog",2)
			return
		match state:
			"interlude":
				interlude_ticks+=1
				_walk_altar()
				if interlude_ticks>2400:
					await _finish("interlude_watchdog",2)
					return
			"shop":
				interlude_ticks=0
				_stop_movement()
				shop_ticks+=1
				# Decisions on render frames, and give the real native proof
				# worker clock time to resolve every earned blessing.
				if shop_ticks%4==0: _shop()
				if shop_ticks>9000:
					await _finish("shop_watchdog",2)
					return
			"fight":
				shop_ticks=0
				if wave_record.is_empty(): _begin_wave()
				if main.combat_blessing.blocks_input():
					_stop_movement()
					if controller_ticks%4==0:_combat_choice()
					OS.delay_msec(2)
					continue
				_observe_wave()
				if main.wave_manager.age>MAX_WAVE_TICKS:
					_end_wave("wave_watchdog")
					await _finish("wave_watchdog",2)
					return
				if controller_ticks%8==0: _fight_move()
			_:
				await _finish("unexpected_state_"+state,2)
				return

func _walk_altar() -> void:
	var target:Vector2=main.director.CENTER+(main.director.next_gate() if normal_proof_fixture and GameManager.book.has_attack() else main.director.altar)
	var p:Vector2=main.player.global_position
	if p.distance_to(target)<62:
		_stop_movement()
		if main.director.interact() and GameManager.game_state=="shop":
			altar_count+=1
			_emit("altar_arrival",{"after_wave":GameManager.wave,"wallet":GameManager.player_stats.materials,"walk_ticks":interlude_ticks})
	else: _move(p.direction_to(target))

func _combat_choice()->void:
	var book=GameManager.book
	if not main.combat_blessing.visible or book.choices.size()!=3:return
	var best:=0
	var score:float=-INF
	for i in book.choices.size():
		var field:String=book.choices[i].change.field
		var weight:float=1.0
		if field=="max_hp" and GameManager.player_stats.hp<GameManager.player_stats.max_hp*0.55:weight=10
		elif field=="armor":weight=7
		elif field in ["damage","amount","cooldown","attack_speed_pct","speed"]:weight=6
		if normal_proof_fixture and field in SPIKE_FIELDS:weight=12
		if weight>score:
			best=i
			score=weight
	var button=main.combat_blessing.find_child("CombatChoose"+str(best),true,false)
	if not is_instance_valid(button) or button.disabled:return
	var before:int=book.pending()
	var card:Dictionary=book.choices[best]
	var offered:Array=book.choices.map(func(c):return {"field":c.change.field,"id":c.change.id,"before":c.get("before",0),"after":c.get("after",0),"delta":c.get("delta",0)})
	var earned_tick:int=main.wave_manager.age
	button.pressed.emit()
	if book.pending()==before-1:
		total_choices+=1
		total_options+=3
		_emit("blessing",{"during_wave":GameManager.wave,"earned_tick":earned_tick,"level":GameManager.player_stats.level,"choice_index":best,"options":3,"cards":offered,"change":card.change,"remaining":book.pending()})

func _shop() -> void:
	var session=main.shop.prayer.session
	var book=GameManager.book
	if not book.has_attack():
		if normal_proof_fixture:
			var verified:=Starter.admitted(starter_id)
			if not verified.has("spell"):return
			var offer:Dictionary=book.issue(verified.spell,1,verified.report)
			if not offer.is_empty() and book.bind_slot(offer.id,1,false,GameManager.player_stats):
				_emit("starter",{"wave":GameManager.wave,"slots":book.all_spells().size(),"starter":starter_id,"source":"controlled normal fixture, actual compiler and twelve-layout receipt, no provider"})
				session._upgrades()
			return
		var buttons:={"sunshard":"AuthoredSunshard","moonring":"AuthoredMoonring","thorn_wisp":"AuthoredThornWisp"}
		var starter=main.shop.find_child(buttons[starter_id],true,false)
		if is_instance_valid(starter) and not starter.disabled:
			starter.pressed.emit()
			if book.has_attack():_emit("starter",{"wave":GameManager.wave,"slots":book.all_spells().size(),"starter":starter_id,"source":"native UI authored starter"})
		return
	if session.phase=="choosing":
		if book.choices.size()!=3: return
		var best:=0
		var score:float=-INF
		for i in book.choices.size():
			var field:String=book.choices[i].change.field
			var weight:float=1.0
			if field=="max_hp" and GameManager.player_stats.hp<GameManager.player_stats.max_hp*0.55: weight=10
			elif field=="armor": weight=7
			elif field in ["damage","amount","cooldown","attack_speed_pct","speed"]: weight=6
			if weight>score:
				best=i
				score=weight
		var btn=main.shop.find_child("Choose"+str(best),true,false)
		if is_instance_valid(btn) and not btn.disabled:
			var before:int=book.pending()
			var card:Dictionary=book.choices[best]
			btn.pressed.emit()
			if book.pending()==before-1:
				total_choices+=1
				total_options+=3
				_emit("blessing",{"after_wave":GameManager.wave,"choice_index":best,"options":3,"change":card.change,"remaining":book.pending()})
		return
	if session.phase=="upgrading":
		OS.delay_msec(2)
		return
	if not book.settled and book.pending()>0:
		session.keep()
		return
	if book.pending()>0: return
	if normal_proof_fixture:
		if not main.shop.continue_btn.disabled:main.shop.continue_btn.pressed.emit()
		return
	if offline_additions and _offline_purchase():return
	if next_authored<authored.size() and not book.needs_replacement() and GameManager.player_stats.materials>=book.binding_price():
		if book.settled and not session.another_prayer(): return
		var candidate:Dictionary=authored[next_authored]
		next_authored+=1
		var cost:int=book.binding_price()
		var wallet:int=GameManager.player_stats.materials
		var edit:=100+next_authored
		var offer:Dictionary=book.issue(candidate.spell,edit,candidate.report)
		if not offer.is_empty() and book.bind_slot(offer.id,edit,false,GameManager.player_stats):
			binding_spend+=cost
			_emit("authored_binding",{"after_wave":GameManager.wave,"name":candidate.name,"price":cost,"wallet_before":wallet,"wallet_after":GameManager.player_stats.materials,"slots":book.all_spells().size(),"source":"offline production-authority receipt; not model or UI offer replay"})
			session._upgrades()
		else:
			_emit("authored_binding_rejected",{"after_wave":GameManager.wave,"name":candidate.name,"price":cost})
			session.keep()
		return
	if not book.settled:
		session.keep()
		return
	# Optional distinct deliberately labelled build policies. Native gift
	# authority and UI pay the actual wallet; no planted offerings.
	if gift_style!="none":
		_choose_gift()
	# Spend only real earnings through the same transaction used by purchase buttons.
	# At most one defensive investment per visit, prioritizing health when wounded.
	if purchase_count<altar_count and GameManager.wave>0 and (not prioritize_gift or gift_style=="none" or not GameManager.campaign_gift_choice().is_empty()):
		purchase_count=altar_count
		var preferred: String="max_hp" if GameManager.player_stats.hp<GameManager.player_stats.max_hp*0.8 else "armor"
		for def in GameManager.BODY_UPGRADES:
			if def.id!=preferred: continue
			var cost:int=main.shop._price(def)
			var reserve:int=book.binding_price() if not starter_only and not book.needs_replacement() else 0
			if GameManager.player_stats.materials>=cost+reserve and GameManager.get_body_upgrade_level(preferred)<def.max_level:
				var previous:int=GameManager.player_stats.materials
				main.shop._transaction("train",def,-1,main.shop._generation)
				if previous>GameManager.player_stats.materials:
					body_spend+=previous-GameManager.player_stats.materials
					_emit("body_purchase",{"after_wave":GameManager.wave,"id":preferred,"price":previous-GameManager.player_stats.materials})
			break
	if not main.shop.continue_btn.disabled:
		main.shop.continue_btn.pressed.emit()

func _offline_purchase()->bool:
	var book=GameManager.book
	var session=main.shop.prayer.session
	if book.needs_replacement() or book.pending()>0:return false
	var candidates:Array=[]
	if offline_attacks<attack_limit:
		var attack_order:Array=["sunshard","moonring","thorn_wisp"] if gift_style=="swift" else ["moonring","sunshard","thorn_wisp"]
		for id in attack_order:
			if id in book.authored_remaining():
				candidates.append({"id":id,"price":book.authored_price(),"utility":false})
				break
	if companion_id!="" and companion_id in book.companion_remaining():
		var choice:Dictionary={"id":companion_id,"price":book.COMPANION_PRICE,"utility":true}
		if companion_first:candidates.push_front(choice)
		else:candidates.append(choice)
	if candidates.is_empty():return false
	var choice:Dictionary=candidates.front()
	var wallet:int=GameManager.player_stats.materials
	if wallet<choice.price:return false
	# Competing gift policy: buy the chapter gift before a third attack, if affordable.
	if offline_attacks>=2 and not choice.utility and gift_style!="none" and book.settled and GameManager.campaign_gift_choice().is_empty():
		_choose_gift()
		wallet=GameManager.player_stats.materials
		if wallet<choice.price:return false
	if book.settled:
		var another=main.shop.find_child("AnotherPrayer",true,false)
		if is_instance_valid(another) and not another.disabled:
			another.pressed.emit()
			return true
		return false
	if session.phase!="ready" or session.mode!="new":return false
	var names:Dictionary={"sunshard":"AuthoredSunshard","moonring":"AuthoredMoonring","thorn_wisp":"AuthoredThornWisp","rain_bead":"AuthoredRainBead","knell":"AuthoredKnell"}
	var button=main.shop.find_child(names[choice.id],true,false)
	if not is_instance_valid(button) or button.disabled:return false
	var count:int=book.all_spells().size()
	button.pressed.emit()
	if book.all_spells().size()==count+1 and wallet-int(GameManager.player_stats.materials)==choice.price:
		if choice.utility:companion_spend+=choice.price
		else:
			offline_attacks+=1
			authored_spend+=choice.price
		_emit("offline_purchase",{"after_wave":GameManager.wave,"id":choice.id,"utility":choice.utility,"price":choice.price,"wallet_before":wallet,"wallet_after":GameManager.player_stats.materials,"slots":book.all_spells().size(),"next_custom_cost":book.binding_price(),"source":"production native UI"})
		return true
	_emit("offline_purchase_rejected",{"id":choice.id,"after_wave":GameManager.wave,"price":choice.price})
	return false

func _choose_gift() -> void:
	var chapter:int=GameManager.campaign_gift_chapter()
	var offers:Array=GameManager.campaign_gift_offers()
	if not gift_pages.has(chapter):
		gift_pages[chapter]=true
		_emit("gift_offers",{"after_wave":GameManager.wave,"chapter":chapter+1,"offered":offers.map(func(g):return {"id":g.id,"price":g.cost}),"wallet":GameManager.player_stats.materials,"policy":gift_style})
	if not GameManager.campaign_gift_choice().is_empty():return
	var order:Array=["wind_sandals","moth_silk","alms_seal","mercy_lantern","amber_heart","pilgrim_balm","eclipse_bell","iron_rosary"] if gift_style=="swift" else ["eclipse_bell","iron_rosary","amber_heart","pilgrim_balm","mercy_lantern","moth_silk","alms_seal","wind_sandals"]
	for id in order:
		if not GameManager.campaign_gift_block_reason(id).is_empty():continue
		if prioritize_gift and id=="pilgrim_balm" and GameManager.player_stats.max_hp-GameManager.player_stats.hp<22:continue
		var gift:Dictionary=GameManager.RunGifts.definition(id)
		var reserve:int=GameManager.book.binding_price() if not starter_only and not GameManager.book.needs_replacement() else 0
		if GameManager.player_stats.materials<gift.cost+reserve:continue
		main.shop._switch_tab("item")
		var button:Button=main.shop.find_child("GiftPurchase_"+id,true,false)
		if not is_instance_valid(button) or button.disabled:break
		var wallet:int=GameManager.player_stats.materials
		button.pressed.emit()
		if GameManager.campaign_gift_choice()==id:
			gift_spend+=wallet-GameManager.player_stats.materials
			_emit("gift_purchase",{"after_wave":GameManager.wave,"chapter":chapter+1,"id":id,"price":gift.cost,"wallet_before":wallet,"wallet_after":GameManager.player_stats.materials,"owned":GameManager.campaign_gifts_owned.duplicate(),"policy":gift_style})
		main.shop._switch_tab("pray")
		break

func _begin_wave() -> void:
	var n:int=GameManager.book.all_spells().size()
	peak_slots=maxi(peak_slots,n)
	seen.clear()
	_realm_activity.clear()
	resonance_sample.clear()
	slot_casts.resize(n)
	slot_damage.resize(n)
	slot_control.resize(n)
	slot_slow.resize(n)
	slot_displacement.resize(n)
	slot_blocked.resize(n)
	slot_casts.fill(0)
	slot_damage.fill(0)
	slot_control.fill(0)
	slot_slow.fill(0)
	slot_displacement.fill(0)
	slot_blocked.fill(0)
	wave_kills=int(GameManager.player_stats.total_kills)
	wave_start_hp=float(GameManager.player_stats.hp)
	_last_hp=wave_start_hp
	_hp_loss=0.0
	_hp_gain=0.0
	_step_samples.clear()
	wave_start_wallet=int(GameManager.player_stats.materials)
	wave_record={"wave":GameManager.wave,"elapsed":0.0,"enemy_births":{},"max_simultaneous":0,"min_hp":wave_start_hp,"slots":n,"overtime":false,"shrine_start":main.director.captured.size(),"secret_start":main.director.secret_claimed,"choices_so_far":total_choices}
	_emit("wave_start",{"wave":GameManager.wave,"time_budget":GameManager.get_wave_duration(),"hp":wave_start_hp,"wallet":wave_start_wallet,"slots":n,"phase":GameManager.Campaign.phase(GameManager.wave),"chapter":GameManager.Campaign.Pacing.chapter(GameManager.wave)+1})

func _observe_wave() -> void:
	var d=main.director
	var stats:Dictionary=GameManager.player_stats
	wave_record.elapsed=float(main.wave_manager.age)/60.0
	wave_record.min_hp=minf(wave_record.min_hp,stats.hp)
	var change:float=float(stats.hp)-_last_hp
	_hp_loss+=maxf(0.0,-change)
	_hp_gain+=maxf(0.0,change)
	_last_hp=float(stats.hp)
	_step_samples.append(int(main.wave_manager.last_step_usec))
	wave_record.max_simultaneous=maxi(wave_record.max_simultaneous,GameManager.enemies.size())
	wave_record.overtime=main.wave_manager.overtime
	if main.wave_manager.clearing and not wave_record.has("clear_started"):
		var pop:Vector2i=main.wave_manager.clear_population()
		wave_record.clear_started=wave_record.elapsed
		wave_record.clear_foes=pop.y
		wave_record.kills_before_clear=GameManager.campaign_ordinary_kills
		_emit("clear_phase",{"wave":GameManager.wave,"elapsed":wave_record.elapsed,"ordinary_defeats":GameManager.campaign_ordinary_kills,"remaining_originals":pop.y})
	if main.wave_manager.age>0 and main.wave_manager.age%600==0:
		var guardians: Array=[]
		for guardian in GameManager.enemies.values():
			if is_instance_valid(guardian) and guardian.is_boss:
				guardians.append({"hp":guardian.hp,"max_hp":guardian.max_hp,"ability":guardian.boss_ability})
		_emit("wave_heartbeat",{"wave":GameManager.wave,"elapsed":wave_record.elapsed,"hp":stats.hp,"armor":stats.armor,"crowd":GameManager.enemies.size(),"guardians":guardians,"overtime":main.wave_manager.overtime})
	for enemy in GameManager.enemies.values():
		if not is_instance_valid(enemy):continue
		if enemy.realm_ai!=null:
			var ai=enemy.realm_ai
			_realm_activity[enemy.serial]={"kind":enemy.realm_kind,"windups":ai.windups,"attempts":ai.attempts,"hits":ai.hits,"interruptions":ai.interruptions}
		if seen.has(enemy.serial): continue
		seen[enemy.serial]=true
		var kind:String=("boss_"+enemy.boss_ability) if enemy.is_boss else ("guardian_echo" if enemy.guardian_summoned else (enemy.realm_kind if enemy.realm_kind!="" else enemy.silhouette))
		wave_record.enemy_births[kind]=int(wave_record.enemy_births.get(kind,0))+1
	if d.captured.size()>last_capture:
		_emit("shrine_captured",{"wave":GameManager.wave,"captured":d.captured.duplicate(),"hp":stats.hp,"wallet":stats.materials})
		last_capture=d.captured.size()
	if d.secret_claimed and not last_secret:
		_emit("secret_claimed",{"wave":GameManager.wave,"hp":stats.hp,"wallet":stats.materials})
		last_secret=true
	if d.daring.state!=daring_last_state:
		daring_last_state=d.daring.state
		if daring_last_state in ["completed","failed"]:
			_emit("daring_result",{"wave":GameManager.wave,"state":daring_last_state,"reason":d.daring.reason,"sweeps_safe":d.daring.sweeps_safe,"ticks":d.daring.elapsed(GameManager.active_tick),"hp_start":daring_start_hp,"hp_now":stats.hp,"wallet_start":daring_start_wallet,"wallet_now":stats.materials,"earned":GameManager.campaign_vigil_completed})
	var magic=main.wave_manager.magic
	if magic!=null:
		if magic.resonance!=null:resonance_sample=magic.resonance.stats.duplicate()
		for i in magic.runtimes.size():
			slot_casts[i]=magic.runtimes[i].stats.casts
			slot_damage[i]=magic.runtimes[i].stats.damage
			slot_control[i]=magic.runtimes[i].stats.get("control",0)
			slot_slow[i]=magic.runtimes[i].stats.get("slow",0)
			slot_displacement[i]=magic.runtimes[i].stats.get("displacement",0)
			slot_blocked[i]=magic.runtimes[i].stats.get("blocked",0)

func _end_wave(state:String) -> void:
	_stop_movement()
	var stats:Dictionary=GameManager.player_stats
	wave_record.elapsed=float(main.wave_manager.age)/60.0
	wave_record["outcome"]=state
	if wave_record.has("clear_started"):wave_record.clear_seconds=maxf(0.0,wave_record.elapsed-wave_record.clear_started)
	wave_record["kills"]=int(stats.total_kills)-wave_kills
	wave_record["hp_start"]=wave_start_hp
	wave_record["hp_end"]=stats.hp
	var tail:float=float(stats.hp)-_last_hp
	_hp_loss+=maxf(0.0,-tail)
	_hp_gain+=maxf(0.0,tail)
	wave_record["hp_loss_observed"]=_hp_loss
	wave_record["hp_gain_observed"]=_hp_gain
	wave_record["armor"]=stats.armor
	if not _step_samples.is_empty():
		_step_samples.sort()
		wave_record["combat_step_p95_us"]=_step_samples[mini(_step_samples.size()-1,floori(_step_samples.size()*0.95))]
		wave_record["combat_step_max_us"]=_step_samples.back()
	wave_record["max_hp"]=stats.max_hp
	wave_record["wallet_start"]=wave_start_wallet
	wave_record["wallet_end"]=stats.materials
	wave_record["xp"]=stats.xp
	wave_record["level"]=stats.level
	wave_record["pending_choices"]=GameManager.book.pending()
	wave_record["slot_casts_sampled_before_stop"]=slot_casts.duplicate()
	wave_record["slot_damage_sampled_before_stop"]=slot_damage.duplicate()
	wave_record["slot_control_sampled_before_stop"]=slot_control.duplicate()
	wave_record["slot_slow_sampled_before_stop"]=slot_slow.duplicate()
	wave_record["slot_displacement_sampled_before_stop"]=slot_displacement.duplicate()
	wave_record["slot_blocked_sampled_before_stop"]=slot_blocked.duplicate()
	wave_record["resonance_sampled_before_stop"]=resonance_sample.duplicate()
	wave_record["run_discoveries"]=GameManager.resonance_counts.duplicate()
	wave_record["daring_state"]=main.director.daring.state
	wave_record["daring_earned"]=GameManager.campaign_vigil_completed
	wave_record["owned_gifts"]=GameManager.campaign_gifts_owned.duplicate()
	wave_record["shrines_end"]=main.director.captured.size()
	wave_record["secret_end"]=main.director.secret_claimed
	wave_record["valve_chapters"]=main.director.valve_chapters.duplicate()
	wave_record["surge_warnings"]=main.wave_manager.surge_warnings
	wave_record["surge_releases"]=main.wave_manager.surge_releases.duplicate(true)
	wave_record["surge_births"]=main.wave_manager.surge_birth_count
	var activity:={}
	for observed in _realm_activity.values():
		var totals:Dictionary=activity.get(observed.kind,{"windups":0,"attempts":0,"hits":0,"interruptions":0})
		for k in totals:totals[k]+=observed[k]
		activity[observed.kind]=totals
	wave_record["realm_ability_samples"]=activity
	_emit("wave_end",wave_record)
	wave_record={}

func _danger(p:Vector2) -> Vector2:
	var push:=Vector2.ZERO
	for e in GameManager.enemies.values():
		if not is_instance_valid(e) or not e.targetable(): continue
		var offset:Vector2=p-e.global_position
		var distance:=maxf(10.0,offset.length())
		if distance<175:
			push+=offset.normalized()*pow(1.0-distance/175.0,2.0)*(3.0 if e.is_boss else 1.0)
	for bullet in get_tree().get_nodes_in_group("enemy_bullets"):
		var delta:Vector2=p-bullet.global_position
		if delta.length()<80: push+=delta.normalized()*0.8
	return push

func _fight_move() -> void:
	# Existing manual invocation action, not an injected spell cast. Keep
	# the manual starter selected, wait for the real cooldown and live target.
	if main.wave_manager.magic!=null:
		var magic=main.wave_manager.magic
		var manual_slot:=-1
		for i in magic.runtimes.size():
			if magic.runtimes[i].spell.trigger=="invoke" and magic.runtimes[i].tick>=magic.runtimes[i].ready_at:
				manual_slot=i
				break
		if manual_slot>=0:
			var nearest:float=350.0
			var target=null
			for enemy in GameManager.enemies.values():
				if not is_instance_valid(enemy) or not enemy.targetable():continue
				var distance:float=main.player.global_position.distance_to(enemy.global_position)
				if distance<nearest:
					nearest=distance
					target=enemy
			if target!=null:
				magic.select_slot(manual_slot)
				main.player.point_at_world(target.global_position)
				var event:=InputEventAction.new()
				event.action="cast_spell"
				event.pressed=true
				Input.parse_input_event(event)
				var release:=event.duplicate() as InputEventAction
				release.pressed=false
				Input.parse_input_event(release)
	var d=main.director
	var stats:Dictionary=GameManager.player_stats
	var p:Vector2=main.player.global_position
	var danger:=_danger(p)
	if main.wave_manager.clearing:
		var foe:Vector2=main.wave_manager.clear_target_position()
		if foe.is_finite():
			_move((p.direction_to(foe)+danger*0.25).normalized())
			return
		if main.wave_manager.clear_ready_at>=0:
			var nearest:Vector2=Vector2.INF
			var distance:=INF
			for drop in get_tree().get_nodes_in_group("drops"):
				var d2:float=p.distance_squared_to(drop.global_position)
				if d2<distance:nearest=drop.global_position;distance=d2
			_move(p.direction_to(nearest) if nearest.is_finite() else Vector2.ZERO)
			return
	if daring_policy and map_id=="cloister" and GameManager.wave%5==3 and d.daring.state in ["available","active"]:
		if _daring_move(d,p,danger):return
	var target:Vector2=d.CENTER+Vector2(350,0).rotated(float(main.wave_manager.age)/120.0)
	var goal: String="patrol"
	if d.secret_revealed and not d.secret_claimed:
		target=d.CENTER+d.map.secret
		goal="secret"
	# Approach the valve from off the lane when a timed window is reachable.
	# Having credited this chapter, prioritize real shrines and combat instead.
	elif map_id=="foundry" and not d.secret_revealed and d.chapter() not in d.valve_chapters and d.valve_ready():
		var approach:Vector2=d.CENTER+d.map.valve+Vector2(68,0)
		var travel:float=p.distance_to(approach)/maxf(1.0,stats.speed)
		var cycle:float=fmod(d.clock,9.0)
		var wait:float=maxf(0.0,4.8-cycle)
		if (cycle<4.8 and wait<=travel+1.5) or (cycle>=4.8 and travel+0.25<9.0-cycle):
			target=approach
			goal="valve"
	if goal=="patrol":
		var chapter:=floori(float(maxi(0,GameManager.wave-1))/5.0)
		if chapter not in d.captured_chapters:
			var near_dist:=INF
			for i in d.map.shrines.size():
				if i in d.captured or (map_id=="observatory" and i!=d.beacon): continue
				var loc:Vector2=d.CENTER+d.map.shrines[i]
				if p.distance_to(loc)<near_dist:
					target=loc
					near_dist=p.distance_to(loc)
					goal="shrine"
	if goal=="valve" and d.can_earn_valve_credit() and p.distance_to(d.CENTER+d.map.valve)<=d.INTERACT_RADIUS:
		var before:int=d.valve_chapters.size()
		if d.interact() and d.valve_chapters.size()>before:
			valve_count+=1
			_emit("valve_quenched",{"wave":GameManager.wave,"chapter":d.chapter(),"earned_chapters":d.valve_chapters.duplicate(),"time":d.clock})
	elif goal=="secret" and p.distance_to(target)<60:
		d.interact()
	if goal=="patrol":
		# Opportunistic collection and reasonable boss pursuit; never camp at the
		# arena boundary nor teleport to a drop.
		var nearest:=180.0
		for drop in get_tree().get_nodes_in_group("drops"):
			var dd:float=p.distance_to(drop.global_position)
			if dd<nearest and _danger(drop.global_position).length()<0.45:
				target=drop.global_position
				nearest=dd
		for e in GameManager.enemies.values():
			if is_instance_valid(e) and e.is_boss and p.distance_to(e.global_position)>350:
				target=e.global_position
				break
	var to_target:=p.direction_to(target)
	if goal in ["shrine","valve"] and p.distance_to(target)<25:
		to_target=Vector2.ZERO
	var edge:=Vector2.ZERO
	if p.x<70: edge.x=0.8
	if p.x>1210: edge.x=-0.8
	if p.y< -180: edge.y=0.8
	if p.y>960: edge.y=-0.8
	if map_id=="foundry" and d.suppression<=0 and fmod(d.clock,9.0)>4.8:
		var x:float=p.x-d.CENTER.x
		if absf(absf(x)-235)<65:
			edge.x+=1.2*signf(x-signf(x)*235)
	var avoid_weight:=2.8 if stats.hp<stats.max_hp*0.5 else 1.8
	_move(to_target+danger.limit_length(1.5)*avoid_weight+edge)

func _daring_move(d,p:Vector2,danger:Vector2)->bool:
	# A deliberately visible optional route, not a planted success. The
	# controller approaches a real moonwell and uses actual E dispatch only
	# during a genuine scheduled surge warning. Combat/foes remain untouched.
	if d.daring.state=="available":
		var nearest:=-1
		var gap:=INF
		for i in d.map.shrines.size():
			if not d.shrine_available(i) and i not in d.captured:continue
			var distance:float=p.distance_to(d.CENTER+d.map.shrines[i])
			if distance<gap:gap=distance;nearest=i
		if nearest<0:return false
		if d._vigil_site()>=0 and d.interact() and d.daring.state=="active":
			daring_start_hp=GameManager.player_stats.hp
			daring_start_wallet=GameManager.player_stats.materials
			_emit("daring_armed",{"wave":GameManager.wave,"age":main.wave_manager.age,"shrine":d.daring.shrine_index,"hp":daring_start_hp,"wallet":daring_start_wallet,"source":"actual world interaction and real warning"})
		else:
			var site:Vector2=d.CENTER+d.map.shrines[nearest]
			var direction:Vector2=p.direction_to(site) if gap>18 else Vector2.ZERO
			_move(direction+danger.limit_length(1.0)*0.45)
			return true
	if d.daring.state=="active":
		var side:int=d.daring.safe_side(GameManager.active_tick)
		var site:Vector2=d.daring.site
		var target:Vector2=site+Vector2(float(side)*36.0,0)
		var correction:Vector2=p.direction_to(target) if p.distance_to(target)>10.0 else Vector2.ZERO
		# Prioritize staying in the opt-in circle, so incoming foes can make
		# the choice costly; still move away from real adjacent threats.
		_move(correction+danger.limit_length(0.7)*0.50)
		return true
	return false

func _finish(outcome:String, code:int) -> void:
	_stop_movement()
	var stats:Dictionary=GameManager.player_stats
	_emit("result",{"outcome":outcome,"wave_reached":GameManager.wave,"kills":stats.get("total_kills",0),"hp":stats.get("hp",0),"currency":stats.get("materials",0),"peak_slots":peak_slots,"binding_spend":binding_spend,"authored_spend":authored_spend,"companion_spend":companion_spend,"companion":companion_id,"run_discoveries":GameManager.resonance_counts.duplicate(),"daring_earned":GameManager.campaign_vigil_completed,"daring_state":main.director.daring.state if is_instance_valid(main) and is_instance_valid(main.director) else "none","body_spend":body_spend,"starter_only":starter_only,"starter":starter_id,"gift_policy":gift_style,"prioritize_gift":prioritize_gift,"gift_spend":gift_spend,"owned_gifts":GameManager.campaign_gifts_owned.duplicate(),"max_hp":stats.get("max_hp",0),"blessings_picked":total_choices,"choice_options_seen":total_options,"altar_count":altar_count,"valve_count":valve_count,"shrines":last_capture,"secret_claimed":last_secret,"wall_seconds":float(Time.get_ticks_msec()-started)/1000.0})
	if is_instance_valid(main):
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit(code)
