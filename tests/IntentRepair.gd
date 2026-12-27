extends RefCounted
## Compact synthetic inputs, real compiler, prayer session and combat.
const D := preload("res://scripts/prayer/DesignTools.gd")
const V := preload("res://tests/ActionFlow.gd")
const R := preload("res://tests/WishFlow.gd")
const A := preload("res://tests/ArenaCase.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const Observer := preload("res://scripts/spells/ActionWitness.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
var t

static func _variant(interval: String) -> Dictionary:
	var base := V.act("projectile","seek",["slow"])
	var first := V.act("familiar","orbit_hero",[],"protect",{"only_when":interval})
	var alternate := V.act("familiar","seek",["ignite"])
	return V.sketch(base,[V.after("when_parent_appears",first,"first"),V.after("when_parent_appears",alternate,"first")],{"cast_parts":"random_per_cast"})

func _bonus() -> bool:
	var period := "every_third_cast"
	var raw := _variant(period)
	var wish := R.read([R.clause("offspring","helper","any",period,"random")])
	var draft := V.Compiler.blank()
	var proposed := D.interpreted(draft,{},0,"sketch_action",raw.merged({"bind_parts":[3]}),{},wish)
	t.check(proposed.ok,"compact periodic parts "+str(proposed.feedback))
	if not proposed.ok: return false
	var actions: Dictionary = proposed.plan.actions
	t.check(raw==_variant(period) and actions.then.size()==3 and actions.then[1].action==actions.first and proposed.plan.assigned==[4],"shared launch, mapping follows original child, immutable request")
	var flow := R.flow(wish,raw,["met"],"quick",[3])
	flow[2][1] = V.selection("quick",3)
	flow[2][1].appearances = [{"kind":"accent","shape":"crescent","palette":"jade"},{"kind":"reuse"},{"kind":"accent","shape":"diamond","palette":"scarlet"}]
	var a := A.new(t)
	if not await a.begin("repair/interval",{"compact":flow}): return false
	a.rt.monitor = Observer.new()
	a.unit(1,Vector2.RIGHT*80,20000)
	var bonuses := {}
	var total := 18
	for i in total:
		if i>0: a.press()
		await a.step()
		var root_tick: int = a.rt.tick
		var emitted := a.events("spawn").filter(func(e):return e.tick==root_tick)
		var primary := emitted.filter(func(e):return e.type in [1,3])
		var extra := emitted.filter(func(e):return e.type in [2,4])
		t.check(primary.size()==1 and extra.size()==int((i+1)%3==0),"one main action per cast and only one bonus each third "+str([i,emitted]))
		if extra.size()==1 and primary.size()==1:
			t.check(extra[0].type==primary[0].type+1 and extra[0].parent==primary[0].id,"no cross-branch bonus")
			bonuses[extra[0].type] = true
		for tick in a.rt.spell.cooldown-1: await a.step()
	for i in a.span: await a.step()
	await a.finish(total)
	var sample := M.sample(a.rt.monitor.result())
	t.check(sample.size()==2 and sample[0].part in [1,3] and sample[1].part==sample[0].part+1 and sample[1].from==sample[0].part and sample[1].born==sample[0].born,"the model sees one chronological cast, never a union of alternatives "+str(sample))
	var evidence := M.assess(wish,a.rt.monitor.result(),[4])
	t.check(bonuses.size()==2 and evidence.unconfirmed.is_empty(),"both distinct bonuses observed independently "+str([bonuses,evidence]))
	var changed := _variant(period)
	changed.then[1].action = changed.then[0].action.duplicate(true)
	var same := D.interpreted(draft,{},0,"sketch_action",changed.merged({"bind_parts":[2]}),{},wish)
	t.check(not same.ok and same.feedback.code=="SAME_BRANCH","reject identical bonuses")
	changed = _variant(period)
	changed.then[1].when = "first_touch"
	var ordered := D.Relations.new().propose(changed,wish,[2])
	t.check(ordered.args.then.size()==2 and ordered.args.then[1].when=="first_touch","retain independent trigger")
	return true

func _active_leaves() -> bool:
	var base := V.act("area","wear_on_hero")
	var tips := V.act("projectile","fly",[],"nothing",{"copies":3,"toward":"all_sides"})
	var raw := V.sketch(base,[V.after("also_on_cast",tips)],{"avoid":["damage","heal"]})
	var wish := R.read([R.clause("creation","emit"),R.clause("offspring","fly","parent","any","three")],["damage","heal"])
	var terms := raw.merged({"bind_parts":[1,2]})
	var first := D.interpreted(V.Compiler.blank(),{},0,"sketch_action",terms,{},wish)
	t.check(not first.ok and first.feedback.code=="UNUSED_BODY","passive leaves are not an offer")
	if first.ok: return false
	var alt := D.adjustment(V.Compiler.blank(),{"avoid":wish.avoid},0,2,first.costed,first.feedback,{})
	t.check(not alt.is_empty() and alt.public_info.reason=="ACTIVE_ROLE" and alt.public_info.changes.size()==2,
		"one consent covers dependency AND useful role")
	if alt.is_empty(): return false
	t.check(alt.staged.plan.actions.then[0].action.foes==["slow"] and raw.then[0].action.foes.is_empty(),"non-damaging suggestion, no source mutation")
	var a := A.new(t)
	var flow := R.flow(wish,raw,["met","reduced"],"wide",[1,2])
	flow.insert(2,["accept_adjustment",{"adjustment":2}])
	# This journey deliberately rejects a sketch, so use the session
	# directly (ArenaCase.begin requires zero rejected decisions).
	var session = t.main.shop.prayer.session
	if t.game.game_state=="shop": t.main.shop.continue_btn.pressed.emit()
	if t.game.game_state=="fight": t.main._leave_fight("gameover")
	t.main.start_game()
	t.main._on_wave_ended()
	var transport := A.Scripted.new()
	session.configure(transport)
	session.enable(true)
	transport.script_calls = flow.duplicate(true)
	t.main.shop.tab_prayer_btn.pressed.emit()
	var ok: bool = session.submit("Arena test") and await A.Scripted.until(t.root.get_tree(),session,["composing","checking"])
	t.check(ok and session.phase=="offered" and session.decisions==5 and session.repairs==1 and transport.valid_request,"corrected the two inert parts in one consent "+str([session.phase,session.cause,transport.last_feedback.get("code","")]))
	if session.phase!="offered": return false
	var offer: Dictionary = session.current_offer()
	t.check(offer.report.get("adjusted_by")=="ACTIVE_ROLE" and offer.spell.data.style.fit=="approximate" and offer.quote.damage==0,"the visible tradeoff and no damage survive simulation")
	t.check(session.bind(false) and session.phase=="settled" and not session.skip(),"bind corrected offer")
	t.main.shop.continue_btn.pressed.emit()
	t.main.wave_manager.set_physics_process(false)
	a.rt = t.main.wave_manager.magic
	a.name = "repair/contact"
	a.span = a.rt.spell.bounds.last
	a.unit(5,Vector2.RIGHT*60)
	await a.finish()
	t.check(a.events("slow").size()==1 and a.rt.stats.damage==0,"only contact can produce the disclosed slowing")
	return true

func _gather() -> bool:
	var clause := R.clause("creation","collect","any","on_collect","several")
	clause.via = "mobile_helper"
	var request := R.read([clause])
	var field := V.sketch(V.act("area","leave_until_recovered",[],"collect_loot"))
	var a := A.new(t)
	if not await a.begin("repair/fetch",{"compact":R.flow(request,field,["met"],"far")}): return false
	a.rt.monitor = Observer.new()
	var bag := preload("res://tests/Utility.gd")
	var wallet: int = a.game.player_stats.materials
	var first = bag.drop(a,110)
	var second = bag.drop(a,145)
	var third = bag.drop(a,208)
	var last = bag.drop(a,224)
	for tick in 6: await a.step()
	t.check(a.events("retrieve").is_empty() and a.targets(1)[0].drop_serial==first.serial,"no remote pickup by a physical collector")
	t.check(first.claim(),"player can claim the targeted material first")
	var order := [second.serial,third.serial]
	await a.finish()
	var picked := a.events("retrieve")
	t.check(picked.size()==2 and picked.map(func(e):return e.serial)==order and picked.all(func(e):return e.from.distance_to(e.carrier)<=14),"retarget then physically reach each drop in order "+str(picked))
	t.check(not first.claim() and not second.claim() and a.game.player_stats.materials==wallet+3 and a.game.material_positions.has(last.serial),"one payment per serial, no stolen or extra credit")
	var proof: Dictionary = a.rt.monitor.result()
	t.check(M.assess(request,proof,[1]).unconfirmed.is_empty(),"actual moving collector observed")
	t.check(M.assess(R.read([clause.merged({"via":"ground_field"},true)]),proof,[1]).unconfirmed==[1],"pickup receipt alone cannot prove requested actor")
	var raw := V.build(V.sketch(V.act("area","stay_here",[],"collect_loot")))
	if not raw.ok: return false
	var w := World.new()
	var rt := Runtime.new(raw.review,w)
	rt.monitor = Observer.new()
	w.materials[1] = w.caster+Vector2.RIGHT*96
	w.materials[2] = w.caster+Vector2.RIGHT*128
	for k in 90: rt.step(k==0)
	t.check(w.wallet==2 and M.assess(request,rt.monitor.result(),[1]).unconfirmed==[1],"a collecting field cannot stand in for a mobile helper")
	rt.stop()
	return true

func _approach() -> bool:
	var travel := R.clause("creation","circle","nearest_foe","any","full_circle")
	travel.via = "flying_shot"
	var wish := R.read([travel,R.clause("offspring","burst","original_victim","after_full_turn")])
	var body := V.act("projectile","orbit_foe")
	var burst := V.act("area","stick_to_foe",["slow"],"nothing",{"toward":"only_struck_enemy"})
	var flow := R.flow(wish,V.sketch(body,[V.after("after_full_turn",burst)]),["met","met"],"far",[1,2])
	for lost in [false,true]:
		var a := A.new(t)
		if not await a.begin("repair/orbit-"+str(lost),{"compact":flow}): return false
		a.rt.monitor = Observer.new()
		var near = a.unit(1,Vector2.RIGHT*360)
		var far = a.unit(2,Vector2.RIGHT*452)
		await a.step()
		var shot = a.targets(1).front()
		t.check(shot.pos==a.origin and shot.approach and shot.frame==-near.serial,"the shot begins at the player and keeps the actual nearest identity")
		for tick in 18: await a.step()
		t.check(shot.pos.x>a.origin.x+190 and not a.events("lap").size() and not a.events("hit").size(),"the approach is real movement and contributes no arc")
		if lost: near.take_hit(200)
		for tick in 34: await a.step()
		t.check(a.events("hit").is_empty(),"no premature burst even after approach")
		await a.finish()
		var evidence := M.assess(wish,a.rt.monitor.result(),[1,2])
		if not lost:
			t.check(a.events("orbit").size()==1 and a.events("lap").size()==1 and a.events("lap")[0].tick-a.events("orbit")[0].tick>=65 and a.events("lap")[0].degrees>=360,"full turn after arrival")
			t.check(evidence.unconfirmed.is_empty() and a.events("hit").size()==1 and a.events("hit")[0].target==near.serial and a.events("hit")[0].target!=far.serial,"burst restricted to the living reference "+str(evidence))
		else:
			t.check(a.events("lap").is_empty() and a.events("hit").is_empty() and not evidence.unconfirmed.is_empty(),"no replacement target or circuit after losing the reference")
	return true

func _chain() -> bool:
	var wish := R.read([R.clause("creation","pass_on","new_victim","any","repeated")])
	var flow := R.flow(wish,V.sketch(V.act("projectile","seek",["slow"])),["met"],"quick")
	var a := A.new(t)
	if not await a.begin("repair/three",{"compact":flow}): return false
	a.rt.monitor = Observer.new()
	for i in 3: a.unit(i,Vector2.RIGHT*(32+i*42))
	await a.finish()
	var proof := M.assess(wish,a.rt.monitor.result(),[1])
	t.check(a.events("handoff").size()==2 and a.events("hit").size()==3 and proof.unconfirmed.is_empty(),"repeated transfer uses three distinct living recipients even on the quick profile "+str(proof))
	return true

func _shatter() -> bool:
	var pieces := R.clause("offspring","shatter","any","any","three")
	pieces.via = "flying_shot"
	var magic := R.read([pieces,R.clause("creation","multicolor")],["damage"],"facets")
	var base := V.act("area","stay_here")
	var shards := V.act("projectile","natural",["slow"])
	var input := V.sketch(base,[V.after("when_parent_appears",shards)])
	var flow := R.flow(magic,input,["met","not_testable"],"quick",[2,1])
	flow[2][1].appearances[0] = {"kind":"accent","shape":"diamond","palette":"inherit"}
	var a := A.new(t)
	if not await a.begin("repair/fragment",{"compact":flow}): return false
	a.rt.monitor = Observer.new()
	for i in 3: a.unit(i,Vector2.RIGHT.rotated(i*TAU/3.0)*86)
	await a.finish()
	var result: Dictionary = M.assess(magic,a.rt.monitor.result(),[2,1])
	t.check(a.events("slow").size()==3 and a.rt.stats.damage==0 and a.ticks("spawn")==[0,48,48,48] and a.ticks("retire")[0]==48,"three harmless physical trajectories at expiry "+str(a.ticks("spawn")))
	t.check(result.items[0].state=="seen" and result.items[1].state=="visual","mechanical split separate from color judgment "+str(result))
	for shape in a.rt.spell.art:
		var frames := preload("res://scripts/spells/SpriteCompiler.gd").raster(shape)
		var mask: PackedByteArray = frames.tracks.idle.front().pixels
		t.check(shape.palette=="prism" and mask.has(2) and mask.has(3) and mask.has(4),"separate light pigments on emitted art")
	# A permanent base shooting the same three projectiles does not split.
	var basic := V.build(V.sketch(base,[V.after("when_parent_appears",V.act("projectile","fly",["slow"],"nothing",{"toward":"all_sides","copies":3}))]))
	t.check(basic.ok,"sibling control compiles")
	if not basic.ok: return false
	var w := World.new()
	var rt := Runtime.new(basic.review,w)
	rt.monitor = Observer.new()
	for i in 180: rt.step(i==0)
	t.check(M.assess(magic,rt.monitor.result(),[2,1]).unconfirmed.has(1),"an intact emitter with three shots fails the split requirement")
	rt.stop()
	return true

func _priced_alternative() -> void:
	var initial := V.act("familiar","stay_here",[],"nothing",{"copies":2,"traits":["parallel_row"]})
	var second := V.act("area","stay_here",["fear_this_object"],"nothing",{"toward":"right","traits":["in_front"]})
	var plan := V.sketch(initial,[V.after("when_parent_appears",second)])
	var reading := R.read([R.clause("creation","appear","any","any","two"),R.clause("foe","pursue","created_object")])
	var draft := V.Compiler.blank()
	var old := D.edit(draft,{},0,"sketch_action",plan,{})
	t.check(old.ok,"an affordable but opposite interpretation "+str(old.feedback.get("code","")))
	var parts := plan.merged({"bind_parts":[1,2]})
	var denial := D.interpreted(draft,{},0,"sketch_action",parts,{},reading,2)
	t.check(not denial.ok and denial.feedback.code=="OVER_VEILS" and denial.has("priced_alternative"),"multiple active redirects must be repriced")
	if not denial.has("priced_alternative"): return
	var correction: Dictionary = denial.priced_alternative
	var revised: Dictionary = correction.staged
	t.check(plan.first.copies==2 and revised.plan.actions.first.copies==1 and
		correction.public_info.limitation=="reduced_count" and correction.public_info.changes.size()==2 and
		revised.plan.actions.then[0].action.foes==["chase_this_actor"],"an explicit reduction never reverts to flight or hides its cost")
	var checked := D.edit(revised.draft,revised.plan,1,"compose_action",V.selection("lasting",1),{})
	t.check(checked.ok and checked.review.data.bounds.veils==1,"physical redirect in paid bound")
	if not checked.ok: return
	var w := World.new()
	var rt := Runtime.new(checked.review,w)
	rt.monitor = Observer.new()
	w.add(1,w.caster+Vector2(20,50),100)
	w.add(2,w.caster+Vector2(20,55),100,true)
	for n in 20:
		rt.step(n==0)
		for f in w.foes.values():
			if f.order!="": f.pos += f.direction
	var decision := M.assess(reading,rt.monitor.result(),[1,2])
	t.check(w.foes[1].order=="lure" and w.foes[1].pos.x>w.caster.x+22 and w.foes[2].order=="" and
		decision.unconfirmed==[1] and rt.stats.damage==0,"ordinary pursuit only, reduced count still unconfirmed "+str(decision))
	rt.stop()

func _replacement() -> void:
	var helper := V.act("familiar","follow_behind",[],"protect")
	var other := V.act("familiar","follow_behind",[],"protect",{"traits":["divide_power"]})
	var clauses := [R.clause("creation","vulnerable"),R.clause("creation","change_form","any","if_survives").merged({"via":"mobile_helper"})]
	var wish := R.read(clauses)
	var plan := V.sketch(helper,[V.after("after_half_second",other)],{"bind_parts":[1,2]})
	var first := D.interpreted(V.Compiler.blank(),{},0,"sketch_action",plan,{},wish)
	t.check(first.ok and first.plan.actions.then[0].action.motion=="orbit_hero","new movement for a surviving actor")
	if not first.ok: return
	var cache_keys := {}
	for draw in ["reuse","tint","accent"]:
		var selection := V.selection("quick",1)
		if draw=="reuse": selection.appearances = [{"kind":"reuse"}]
		if draw=="tint": selection.appearances = [{"kind":"tint","palette":"violet"}]
		var result := D.edit(first.draft,first.plan,1,"compose_action",selection,{})
		t.check(result.ok,"survival with "+draw)
		if not result.ok: return
		var rt := Runtime.new(result.review,World.new())
		rt.monitor = Observer.new()
		for n in 100: rt.step(n==0)
		var assessment := M.assess(wish,rt.monitor.result(),[1,2])
		t.check(assessment.unconfirmed==([] if draw=="accent" else [2]),"changing art index or ink alone cannot transform "+draw+" "+str(assessment))
		cache_keys[draw] = preload("res://scripts/spells/SpellBalancer.gd").key(result.review)
		rt.stop()
	t.check(cache_keys.accent!=cache_keys.tint and cache_keys.accent!=cache_keys.reuse,"changed silhouette cannot reuse palette-only proof")

func _step_child() -> void:
	var host := V.act("familiar","wear_on_hero")
	var ripple := V.act("expanding_ring","tighten_when_running",["slow"])
	var raw := V.sketch(host,[V.after("when_enemy_closes",ripple)])
	var wish := R.read([R.clause("creation","wave","any","every_third_step")])
	var normalized := D.Relations.new().propose(raw,wish,[2])
	t.check(normalized.args.trigger=="auto" and normalized.args.first.only_when=="every_third_step" and
		normalized.args.then[0].when=="when_parent_appears" and normalized.args.then[0].action.motion=="stay_here",
		"an incidental alarm cannot gate the authored movement clock")
	wish.essential.append(R.clause("creation","appear","any","in_danger"))
	var with_alarm := D.Relations.new().propose(raw,wish,[2,2])
	t.check(with_alarm.args.then[0].when=="when_enemy_closes","a separate explicit threat condition is retained")

func _target_precondition() -> void:
	var lead := V.act("projectile","fly",["hurt"],"nothing",{"toward":"nearest"})
	var next := V.act("projectile","fly",["slow"],"nothing",{"toward":"nearest"})
	var design := V.build(V.sketch(lead,[V.after("on_kill",next)]))
	t.check(design.ok,"a target-dependent chain can be priced "+str(design.feedback.get("code","")))
	if not design.ok: return
	var graph: Dictionary = design.review.data.effective
	var lines = preload("res://scripts/prayer/DeityLines.gd")
	t.check("480" in lines._reaction(graph),"surface the actual search distance on a target-dependent child")
	for far in [true,false]:
		var w := World.new()
		var rt := Runtime.new(design.review,w)
		w.add(1,w.caster+Vector2.RIGHT*60,1)
		w.add(2,w.caster+Vector2.RIGHT*(600 if far else 160),100)
		rt.monitor = Observer.new()
		var spawn := {}
		var struck := []
		for tick in 96:
			rt.step(tick==0)
			for event in rt.events:
				if event.kind=="spawn": spawn[event.type] = true
				if event.kind=="hit": struck.append(event.target)
		var info := D.Evidence.coverage(graph,spawn,rt.monitor.result())
		t.check(info.forms==2 and info.unseen==([2] if far else []) and info.range_px==480,
			"final child checked independently of the first tested action "+str(info))
		t.check(info.get("missed_search",[])==([2] if far else []) and struck==([1] if far else [1,2]),
			"no remaining target vs a reachable follow-up "+str([info,struck]))
		t.check(rt.fault=="","failed search is a missed opportunity, not a simulation failure")
		rt.stop()

func run(runner) -> bool:
	t = runner
	_target_precondition()
	_step_child()
	_priced_alternative()
	_replacement()
	if not await _shatter(): return false
	if not await _approach(): return false
	if not await _chain(): return false
	if not await _gather(): return false
	if not await _bonus(): return false
	return await _active_leaves()
