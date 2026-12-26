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
	t.check(session.bind(false) and session.skip(),"bind corrected offer")
	t.main.shop.continue_btn.pressed.emit()
	t.main.wave_manager.set_physics_process(false)
	a.rt = t.main.wave_manager.magic
	a.name = "repair/contact"
	a.span = a.rt.spell.bounds.last
	a.unit(5,Vector2.RIGHT*60)
	await a.finish()
	t.check(a.events("slow").size()==1 and a.rt.stats.damage==0,"only contact can produce the disclosed slowing")
	return true

func run(runner) -> bool:
	t = runner
	if not await _bonus(): return false
	return await _active_leaves()
