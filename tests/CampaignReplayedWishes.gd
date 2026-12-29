extends Node
## Controlled typed examples of fictional arena magic, not the user's missing
## provider transcript. Native compiled graph, paid events and real preview.
const W:=preload("res://tests/Weaving.gd")
const Weave:=preload("res://scripts/prayer/Weave.gd")
const R:=preload("res://tests/WishFlow.gd")
const V:=preload("res://tests/CompositionSamples.gd")
const C:=preload("res://scripts/spells/SpellCompiler.gd")
const Auto:=preload("res://scripts/prayer/CampaignAutomatic.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Runtime:=preload("res://scripts/spells/SpellRuntime.gd")
const World:=preload("res://scripts/spells/Battlefield.gd")
const View:=preload("res://scripts/spells/SpellView.gd")
const Trial:=preload("res://scripts/prayer/SpellTrial.gd")
const Lines:=preload("res://scripts/prayer/DeityLines.gd")
const Group:=preload("res://scripts/spells/MultiPrayerRuntime.gd")
const Grid:=preload("res://scripts/spells/SpatialIndex.gd")
const F:=preload("res://tests/Fixtures.gd")
const Scripted:=preload("res://tests/ScriptedTransport.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()

func _candidate(score:Dictionary,source:String,art:Dictionary)->Dictionary:
	var first:=Weave.start(score,source,C.blank(),{},0,{})
	if not first.ok:return first
	var paint:=art.duplicate(true)
	paint.profile="far" if "far" in first.plan.profiles else first.plan.profiles[0]
	return Weave.illustrate(paint,first.plan,first.draft,1,{})

func _run()->void:
	GameManager.fidelity_mode=true
	GameManager.run_offline_practice=false
	var book=GameManager.book
	book.reset(1,18027);book.enable_loadout(false);book.enter(1)
	var raw:=W.idea(W.part("living_helper","chase_nearest_enemy"),[W.after("three_along_path",W.part("shot","fan_out",["poison"]))],{"start":"automatic"})
	var paint:=W.art(2)
	paint.first_actor_art=V.sketch("auto","lobes","walk","linen",[V.detail("head","ellipse","front","still"),V.detail("limb","capsule","feet_pair","stride")]).figure.merged({"emphasis":"free"})
	# Intentionally icy child art and storm illustration setting: the
	# explicit poison action must still pay venom, not electric damage.
	paint.later_actors_art=[{"kind":"accent","shape":"lobes","palette":"ice"}]
	paint.element="storm"
	var normalized:=Auto.normalize(raw)
	check(raw.then[0].actor_after.travel=="fan_out" and normalized.args.then[0].actor_after.travel=="straight_at_enemy" and normalized.omissions==["target"],"campaign canonicalization repairs only singleton fan, original untouched")
	for direction in ["right","left","ahead_of_me","behind_me","along_parent_path"]:
		check(Auto.normalize({"actor":"shot","travel":direction,"copies":1}).args.travel==direction,"explicit "+direction+" preserved")
	check(Auto.normalize({"actor":"shot","travel":"fan_out","copies":3}).args.travel=="fan_out","real multi-shot fan unchanged")
	check(Auto.normalize({"actor":"projectile","motion":"fly","toward":"all_sides","copies":1}).args.toward=="nearest","equivalent normal expert singleton preserves genuine nearest target")
	check(Auto.normalize({"actor":"living_helper","travel":"fan_out","copies":1}).args.travel=="fan_out","non-shot radial form unchanged")
	var baseline:=_candidate(raw,"sheep that shoots poison gas",paint)
	check(baseline.ok,"legal unchanged legacy singleton candidate")
	if not baseline.ok:_done();return
	var old_report:=Balance.new().evaluate(baseline.review)
	check(old_report.samples==12 and old_report.id==baseline.review.data.mechanics,"unchanged legacy model graph still passes its actual twelve-layout proof")
	for side in [-1,1]:
		var observation:=_replay(baseline.review,side,false)
		check(observation.births>=3 and observation.right==observation.births,"reproduced legacy singleton right-only direction for side %d"%side)
	var session:=preload("res://scripts/prayer/PrayerSession.gd").new()
	var adapter:=Scripted.new()
	adapter.script_calls=[["weave",raw],["illustrate",paint],R.offer(["met","met"])]
	add_child(session);session.configure(adapter);session.enter(book,1,"en");session.enable(true)
	check(session.submit("sheep that shoots poison gas"),"actual normal connected-style session submitted offline fixture")
	await Scripted.until(get_tree(),session,["composing","checking"],90)
	check(session.showing_offer(),"actual normalized native session produces checked offer")
	if not session.showing_offer():
		print("NOTICE ",session.notice," ",adapter.last_feedback.get("code","")," requests=",adapter.requests)
		session.queue_free();await get_tree().process_frame;_done();return
	var offer:=session.current_offer()
	var spec=offer.spell
	check(offer.report.samples==12 and offer.report.id==spec.data.mechanics and spec.data.mechanics!=baseline.review.data.mechanics,"normalized mechanics get independent native proof")
	check("target" in spec.data.style.omissions and adapter.requests==3 and adapter.valid_request,"actual three typed operations, disclosed target correction")
	check(session.bind(false) and book.has_attack(),"native checked automatic attacking prayer binds free")
	var line:=Lines.compact_delivery(spec.data)
	check("From familiar" in line and "3 bursts" in line and "nearest foe" in line,"actual offer identifies familiar origin, repeat cadence and nearest direction")
	check("right" in Lines.compact_delivery(baseline.review.data),"unchanged legacy literal direction is accurately described")
	for side in [-1,1]:
		var observation:=_replay(spec,side,true)
		check(observation.births>=3 and observation.nearest==observation.births and observation.parent==observation.births and observation.away==observation.births and observation.right<observation.births,"stationary hero, moving parent emits actual child toward enemy from its own position side %d"%side)
		check(observation.venom>0 and observation.shock==0 and observation.hp_loss>0 and observation.fault=="","actual venom periodic HP payments, no electric payoff side %d"%side)
		check("impact_venom" in observation.audio and not "impact_storm" in observation.audio,"actual venom payments request distinct poison impact, never electrical")
		check(observation.visual>0 and observation.parent_marks==0,"mechanical venom cue only on real poison carrier side %d"%side)
		print("REPLAY side=",side," ",observation)
		var room:=Trial.new()
		add_child(room);room.start(spec,18027,200.0,true);room.set_physics_process(false)
		room.world.foes.clear();room.world.add(1,room.world.caster+Vector2(side*200,-50),1000.0)
		room.advance_tick(Vector2.ZERO,Vector2(-side*160,0))
		check(room.world.aim.x*side>0.8 and room.world.focus.distance_to(room.world.foes[1].pos)<0.1,"normal Try preview uses same actual nearest despite opposite cursor side %d"%side)
		room.stop();room.queue_free();await get_tree().process_frame
	# Explicit legacy practice still consumes its real supplied aim.
	var saved=GameManager.fidelity_mode
	GameManager.fidelity_mode=false
	var old_trial:=Trial.new()
	add_child(old_trial);old_trial.start(baseline.review,18027,200.0,true);old_trial.set_physics_process(false)
	old_trial.world.foes.clear();old_trial.world.add(1,old_trial.world.caster+Vector2.LEFT*200,1000.0)
	old_trial.advance_tick(Vector2.ZERO,Vector2.RIGHT*160)
	check(old_trial.world.aim==Vector2.RIGHT and old_trial.view._body_elements.is_empty(),"legacy practice aim and old art presentation unchanged")
	old_trial.stop();old_trial.queue_free();await get_tree().process_frame
	GameManager.fidelity_mode=saved
	session.queue_free();await get_tree().process_frame
	# Capability check: a stylized fictional magical emitter with a real
	# finite five-birth cadence and original non-arrow frame geometry.
	var volley:=W.idea(W.part("living_helper","follow_behind_hero"),[W.after("five_along_path",W.part("shot","straight_at_enemy",["damage"]))],{"start":"automatic"})
	var visual:=W.art(2)
	visual.first_actor_art=V.sketch("auto","rectangle","still","copper",[V.detail("shaft","open_bars","front","extend"),V.detail("grip","capsule","bottom","still")]).figure.merged({"emphasis":"free"})
	visual.later_actors_art=[{"kind":"accent","shape":"capsule","palette":"gold"}]
	visual.element="storm"
	var device:=_candidate(volley,"a magical rapid volley device",visual)
	check(device.ok,"legal fictional multi-shot emitter candidate with non-arrow drawing")
	if device.ok:
		var proof:=Balance.new().evaluate(device.review)
		check(proof.samples==12 and proof.damage>0,"multi-shot candidate passes independent native proof")
		for side in [-1,1]:
			var result:=_replay(device.review,side,false)
			check(result.first_ticks==[15,30,45,60,75] and result.nearest==result.births and result.parent==result.births and result.hp_loss>0,"five separate timed actual births from emitter side %d"%side)
			check("impact_storm" in result.audio and not "impact_venom" in result.audio,"actual storm payments request distinct electrical impact, never poison")
			check(result.shock>0 and result.visual==0,"real storm effect does not receive venom cue")
		print("VOLLEY real first shape=",device.review.data.art[0].parts[0].shape," proof=",proof.damage)
		check(device.review.data.art[0].parts[0].shape=="rectangle","actual compiled non-arrow first contour")
		check("5 bursts" in Lines.compact_delivery(device.review.data),"actual offer describes five real emission bursts, not an inferred sprite")
	# A deliberately mixed, independently compiled diagnostic packet must
	# keep both real element identities rather than paint all effects green.
	var mixed:Dictionary=spec.data.source.duplicate(true)
	mixed.cast.cooldown=360
	mixed.payloads.append(F.packet([F.damage(1)],{"element":"storm"}))
	for rule in mixed.rules:
		if rule.source==2 and rule.event=="contact":rule.actions.append(F.apply(mixed.payloads.size()))
	var combined:=C.compile(mixed)
	check(combined.has("spell"),"actual mixed storm/venom diagnostic graph independently compiles")
	if combined.has("spell"):
		var elements:=View.contact_elements(combined.spell.data.effective,2)
		check("venom" in elements and "storm" in elements and elements.size()>1,"mixed physical payload preserves both actual element identities")
		var result:=_replay(combined.spell,-1,false)
		check("impact_storm" in result.audio and "impact_venom" in result.audio,"actual mixed packet retains both sound families")
		check(result.venom>0 and result.shock>0 and result.visual>0 and result.pure_visual==0,"actual mixed carrier shows supplemental venom without suppressing storm")
	for side in [-1,1]:
		await _live_familiar(spec,offer.report,side)
	# Opposing eligible enemies: the hero's nearest is not the displaced
	# familiar's nearest. Use generic legal following-parent graph, not a
	# particular player's wished spell or a fabricated hit receipt.
	var opposed:=W.idea(W.part("living_helper","follow_behind_hero"),[W.after("three_along_path",W.part("shot","straight_at_enemy",["poison"]))],{"start":"automatic"})
	var opposing_candidate:=_candidate(opposed,"a following familiar that emits poison",paint)
	check(opposing_candidate.ok,"opposed-nearest familiar graph independently compiles")
	if opposing_candidate.ok:
		var opposing_proof:=Balance.new().evaluate(opposing_candidate.review)
		check(opposing_proof.samples==12 and opposing_proof.id==opposing_candidate.review.data.mechanics,"opposed-nearest proof is actual compiled graph")
		await _live_familiar(opposing_candidate.review,opposing_proof,-1,true)
	_done()

# Use actual MultiPrayerBridge, enrolled Enemy scene, paid take_hit and
# coordinator tick authority; fixed stationary arena fixture, not user data.
func _live_familiar(spell,proof:Dictionary,side:int,opposed:bool=false)->void:
	GameManager.fidelity_mode=true
	GameManager.selected_offline_practice=false
	GameManager.reset()
	GameManager.begin_fight()
	var fx=preload("res://scripts/campaign/CombatEffects.gd").new()
	add_child(fx);fx.begin(GameManager.run_id,GameManager.wave_id)
	var objects:=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	var player=preload("res://scripts/Player.gd").new()
	for n in [Sprite2D.new(),CollisionShape2D.new(),Node2D.new(),Camera2D.new()]:
		n.name=["Sprite","Collision","RangeIndicator","Camera2D"][player.get_child_count()]
		player.add_child(n)
	objects.add_child(player)
	player.global_position=Vector2(640,390)
	player.point_at_world(player.global_position+Vector2(-side*120,0))
	var enemy=preload("res://scenes/Enemy.tscn").instantiate()
	objects.add_child(enemy)
	enemy.global_position=player.global_position+(Vector2(-140,0) if opposed else Vector2(side*200,-50))
	enemy.setup(1000,0,0,1,1);enemy.enroll()
	var rival
	if opposed:
		rival=preload("res://scenes/Enemy.tscn").instantiate()
		objects.add_child(rival)
		rival.global_position=player.global_position+Vector2(65,0)
		rival.setup(1000,0,0,1,1);rival.enroll()
	var book=GameManager.book
	book.enter(1)
	var receipt:Dictionary=book.issue(spell,1,proof)
	check(not receipt.is_empty() and book.bind_slot(receipt.id,1,false,GameManager.player_stats),"actual normal bridge proof binds real slot side %d"%side)
	if book.all_spells().is_empty():objects.queue_free();await get_tree().process_frame;return
	book.close()
	var group:=Group.new(book.all_spells(),player,GameManager.wave_id)
	var rt=group.runtimes[0]
	var emitted:=0
	var from_parent:=0
	var toward:=0
	var paid:=0
	var rival_paid:=0
	var opposed_picks:=0
	var venom_seen:=false
	var other_family:=false
	for tick in 200:
		GameManager.active_tick+=1
		var before:Vector2=player.global_position
		group.before_movement();group.move_player()
		GameManager.grid.clear()
		GameManager.grid.insert(enemy.serial,enemy.global_position,enemy.global_position,16)
		if opposed:GameManager.grid.insert(rival.serial,rival.global_position,rival.global_position,16)
		var contacts:Array=[]
		group.stage(before,contacts);contacts.sort_custom(Grid.order)
		for item in contacts:group.resolve(item)
		group.finish()
		if fx.marks.any(func(row):return row.kind=="hit" and row.family=="venom" and row.key==enemy.serial):venom_seen=true
		if fx.marks.any(func(row):return row.kind=="hit" and row.family=="storm"):other_family=true
		fx._process(1.0/60.0)
		for event in rt.events:
			if event.kind=="spawn" and event.type==2:
				emitted+=1
				if rt.bodies.has(event.parent) and rt.bodies[event.parent].type==1 and rt.bodies[event.parent].pos.distance_to(event.pos)<12 and event.pos.distance_to(player.global_position)>20:from_parent+=1
				if event.dir.dot(event.pos.direction_to(enemy.global_position))>0.97:toward+=1
				if opposed and enemy.targetable() and rival.targetable() and player.global_position.distance_to(rival.global_position)<player.global_position.distance_to(enemy.global_position) and event.pos.distance_to(enemy.global_position)<event.pos.distance_to(rival.global_position):
					opposed_picks+=1
			if event.kind=="payment" and event.periodic and rt.d.payloads[event.payload-1].element=="venom" and event.amount>0:
				if event.target==enemy.serial:paid+=1
				elif opposed and event.target==rival.serial:rival_paid+=1
		GameManager.arena_facts.clear()
	check(emitted>=3 and emitted==from_parent and emitted==toward and player.global_position==Vector2(640,390),"actual bridge stationary hero and moving familiar launches correctly side %d"%side)
	check(paid>0 and enemy.hp<1000 and rt.fault=="" and GameManager.player_weapons.is_empty(),"actual Enemy HP loss from poison child, no ordinary weapon side %d"%side)
	check(venom_seen and not other_family,"actual native poison payments produce world vapor glyph, never storm glyph")
	print("LIVE side=",side," births=",emitted," parent=",from_parent," nearest=",toward," poison=",paid," hp=",enemy.hp)
	if opposed:
		check(opposed_picks==emitted and emitted>=3,"both actual eligible enemies prove opposed hero-nearest and familiar-nearest positions on every launch")
		check(paid>0 and rival_paid==0 and enemy.hp<1000 and rival.hp==1000,"actual paid target handle and HP loss belong to familiar-nearest only")
		print("OPPOSED births=",emitted," contrasting=",opposed_picks," familiar_target=",enemy.serial," hero_target=",rival.serial," familiar_hp=",enemy.hp," hero_nearest_hp=",rival.hp," paid=",paid," rival_paid=",rival_paid)
	group.stop();objects.queue_free();fx.queue_free();await get_tree().process_frame

func _replay(spell,side:int,show_venom:bool)->Dictionary:
	AudioBus.fixture_reset()
	var world:=World.new()
	world.add(1,world.caster+Vector2(side*200,-50),1000.0)
	var rt:=Runtime.new(spell,world)
	var view:=View.new()
	add_child(view);view.setup(rt,true)
	var result:Dictionary={"births":0,"right":0,"nearest":0,"parent":0,"away":0,"venom":0,"shock":0,"visual":0,"pure_visual":0,"parent_marks":0,"first_ticks":[],"hp_loss":0.0,"fault":""}
	for i in 200:
		rt.step()
		view.consume()
		for event in rt.events:
			if event.kind=="spawn" and event.type==2:
				result.births+=1
				if event.dir.is_equal_approx(Vector2.RIGHT):result.right+=1
				var target:Vector2=world.foes[1].pos
				if event.dir.dot(event.pos.direction_to(target))>0.97:result.nearest+=1
				if rt.bodies.has(event.parent) and rt.bodies[event.parent].type==1 and rt.bodies[event.parent].pos.distance_to(event.pos)<12:result.parent+=1
				if event.pos.distance_to(world.caster)>20:result.away+=1
				if result.first_ticks.size()<5:result.first_ticks.append(event.tick)
			if event.kind=="payment" and event.periodic and rt.d.payloads[event.payload-1].element=="venom" and event.amount>0:result.venom+=1
			if event.kind=="shock":result.shock+=1
		for body in rt.bodies.values():
			var frame:Dictionary=view.frame_for(body)
			if body.type==2 and frame.get("venom",false) and (not show_venom or frame.venom_only):result.visual+=1
			if body.type==2 and frame.get("venom_only",false):result.pure_visual+=1
			if body.type==1 and frame.get("venom",false):result.parent_marks+=1
		result.hp_loss=1000.0-world.foes[1].hp
		result.fault=rt.fault
	result.audio=AudioBus._fixture_events.map(func(e):return e.id)
	view.hide()
	view.queue_free()
	return result

func _done()->void:
	print("RESULT replayed campaign wishes checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
