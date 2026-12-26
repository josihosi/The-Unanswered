extends RefCounted
## Contrast independent readings of the same deliberately ambiguous action.
## Each acceptance runs the normal compiler, cost checker and trial simulator.
const V := preload("res://tests/ActionFlow.gd")
const R := preload("res://tests/WishFlow.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Balancer := preload("res://scripts/spells/SpellBalancer.gd")
var meter := Balancer.new()
var t

static func contrasts() -> Dictionary:
	var mobile := V.act("familiar","orbit_hero",["scare_away"])
	var center := V.act("area","stay_here",["slow"])
	var source := V.act("familiar","orbit_hero",["knock_away"])
	var child := V.act("area","stay_here",["knock_away"],"nothing",{"toward":"only_struck_enemy"})
	var ray := V.act("projectile","fly",["slow"],"nothing",{"traits":["pierce"]})
	var end := V.act("area","place_at_target",["hurt"])
	var sharpen := V.act("sweep","natural",["slow"],"nothing",{"traits":["grow_after_hit"]})
	var branches := V.act("projectile","orbit_hero",["slow"],"nothing",{"copies":2})
	var delayed := {"only_when":"every_third_cast"}
	var variants := V.sketch(V.act("projectile","seek",["slow"]),[
		V.after("when_parent_appears",V.act("familiar","orbit_hero",[],"protect",delayed)),
		V.after("also_on_cast",V.act("projectile","fly",["knock_away"])),
		V.after("when_parent_appears",V.act("familiar","seek",["ignite"],"nothing",delayed))],
		{"cast_parts":"random_per_cast"})
	return {
		"variants":[variants,[R.clause("offspring","appear","any","every_third_cast","random")],[2]],
		"actor":[V.sketch(mobile),[R.clause("foe","flee","created_object")],[1]],
		"player":[V.sketch(mobile),[R.clause("foe","flee","hero")],[1]],
		"repel":[V.sketch(V.act("sweep","natural",["knock_away"])),[R.clause("foe","be_pushed","hero")],[1]],
		"radial":[V.sketch(V.act("area","place_ahead",["push_away_from_me"])),[R.clause("foe","be_pushed","created_object")],[1]],
		"fixed":[V.sketch(center),[R.clause("creation","stay","arena_middle")],[1]],
		"visit":[V.sketch(center.merged({"hero":"heal"},true)),[R.clause("player","heal","created_object","inside")],[1]],
		"behind":[V.sketch(center),[R.clause("foe","slow","only_behind_player")],[1]],
		"front":[V.sketch(center),[R.clause("foe","slow","only_in_front")],[1]],
		"turn":[V.sketch(source,[V.after("first_touch",child)]),[R.clause("creation","circle","nearest_foe","any","full_circle"),
			R.clause("offspring","burst","original_victim","after_full_turn")],[1,2]],
		"ordered":[V.sketch(source,[V.after("first_touch",child)]),[R.clause("creation","circle","nearest_foe"),
			R.clause("offspring","burst","original_victim","after_previous")],[1,2]],
		"transfer":[V.sketch(ray,[V.after("on_timeout",end)]),[R.clause("creation","pass_on","new_victim"),
			R.clause("offspring","burst","any","after_handoffs")],[1,2]],
		"reset":[V.sketch(sharpen),[R.clause("creation","grow","any","hit_streak_until_miss")],[1]],
		"running":[V.sketch(branches),[R.clause("creation","grow","hero","while_running"),R.clause("creation","shrink","hero","while_still")],[1,1]],
		"stopped":[V.sketch(branches),[R.clause("creation","grow","hero","while_still"),R.clause("creation","shrink","hero","while_running")],[1,1]],
		"injury":[V.sketch(V.act("familiar","orbit_hero",[],"protect",{"only_when":"injured"})),
			[R.clause("creation","appear","hero","in_danger","three")],[1]],
		"triple":[V.sketch(V.act("familiar","follow_behind",[],"protect")),[R.clause("creation","guard","hero","in_danger","three")],[1]],
		"size":[V.sketch(V.act("familiar","seek",["hurt"])),[R.clause("creation","appear","any","automatic","bigger")],[1]]}

func _test(key: String,data: Array) -> void:
	var wish := R.read(data[1])
	var input: Dictionary = data[0].merged({"bind_parts":data[2]})
	var original := C.fingerprint([wish,input])
	var priced := D.interpreted(Compiler.blank(),{},0,"sketch_action",input,{},wish)
	t.check(priced.ok and C.fingerprint([wish,input])==original,key+" pure linked price "+str(priced.feedback.get("code","")))
	if not priced.ok: return
	var profile: String = "lasting" if "lasting" in priced.plan.profiles else priced.plan.profiles.front()
	var action := D.edit(priced.draft,priced.plan,1,"compose_action",V.selection(profile,input.then.size()),{})
	t.check(action.ok,key+" composed "+str(action.feedback.get("code","")))
	if not action.ok: return
	var result := meter.evaluate(action.review)
	if not result.ok:
		t.check(false,key+" no trial "+str(result.get("code","")))
		return
	var status := M.assess(wish,result.witness,priced.plan.assigned)
	var check := D.Proof.assess(action.plan.actions,result.witness)
	t.check(D.Evidence.payoff(result) and status.unconfirmed.is_empty() and check.unverified.is_empty(),key+" observations "+str(status)+" "+str(check)+" "+str(result.witness.gates))
	if not status.unconfirmed.is_empty(): print("GAP ",key," ",result.witness.episodes.slice(0,1)," ",priced.feedback.resolved)
	else: print("OBSERVED ",key," ",JSON.stringify(status)," ",result.samples)
	if key=="variants":
		var repeated: Dictionary = result.witness.duplicate(true)
		repeated.episodes = repeated.episodes.filter(func(e):return not e.any(func(r):return "branch_2" in r[2]))
		t.check(M.assess(wish,repeated,[2]).unconfirmed==[1],"one random branch cannot prove periodic variety")
	if key=="injury": t.check(result.witness.gates.get("1.injured")==3,"test the injured guard with and without missing HP")
	if key=="triple":
		t.check(action.review.data.bounds.barrier==12,"three real shields share a finite pool")
		t.check(priced.plan.actions.first.only_when=="foe_near","default danger responds to a nearby threat")
		for gate in ["injured","half_hp"]:
			var specified := input.duplicate(true)
			specified.first.only_when = gate
			specified.erase("bind_parts")
			var changed := D.Relations.new().propose(specified,wish,[1])
			t.check(changed.args.first.only_when==gate,"preserve the chosen threshold "+gate)
		var double_guard := V.sketch(V.act("area","stay_here"),[V.after("when_enemy_closes",input.first)])
		var linked := D.Relations.new().propose(double_guard,wish,[2])
		t.check(linked.args.then[0].action.only_when=="always","a proximity event needs no second condition")
	if key in ["behind","front","actor","player","running","stopped"]:
		var other: String = {"behind":"front","front":"behind","actor":"player","player":"actor","running":"stopped","stopped":"running"}[key]
		var negative := M.assess(R.read(contrasts()[other][1]),result.witness)
		t.check(not negative.unconfirmed.is_empty(),key+" opposite interpretation rejected")

func _smaller() -> void:
	var passive := V.act("familiar","follow_behind")
	var hero := V.act("area","wear_on_hero",[],"heal",{"copies":3})
	var swarm := V.act("familiar","orbit_hero",[],"protect",{"copies":3})
	var collectors := V.act("area","wear_on_hero",[],"collect_loot",{"copies":3})
	var payload := V.act("projectile","fly",["slow"])
	var anchored := V.act("area","leave_until_recovered")
	var health := V.act("area","stay_here",[],"heal")
	var probes := [V.sketch(passive),V.sketch(hero),V.sketch(swarm),V.sketch(collectors),
		V.sketch(payload,[V.after("three_times_along_path",anchored),V.after("on_pickup",health)])]
	for idea in probes:
		var fail := D.edit(Compiler.blank(),{},0,"sketch_action",idea,{})
		t.check(not fail.ok,"overrun or idle actor rejected before a smaller suggestion")
		if fail.ok: continue
		var repair := D.adjustment(Compiler.blank(),{},0,5,idea,fail.feedback,{})
		t.check(not repair.is_empty(),"priced counteroffer "+str(fail.feedback))
		if repair.is_empty(): continue
		var a: Dictionary = repair.staged
		var build := D.edit(a.draft,a.plan,1,"compose_action",V.selection(a.plan.profiles.back(),idea.then.size()),{})
		t.check(build.ok,"full approval of smaller choice")
		if not build.ok: continue
		var proof := meter.evaluate(build.review)
		t.check(D.Evidence.payoff(proof),"concrete payoff for "+repair.public_info.reason+" "+str(proof.get("code","")))
		print("ADJUSTED ",repair.public_info.reason," ",repair.public_info.changes)
	var impossible := V.sketch(payload,[V.after("on_return",V.act("projectile","fly",["hurt"]))],{"avoid":["damage"]})
	var fallback := D.adjustment(Compiler.blank(),{"avoid":["damage"]},0,3,impossible,{"code":"NO_RETURN","assigned":[1,2]},{},true)
	t.check(not fallback.is_empty() and fallback.public_info.reason=="SINGLE_ACTION" and fallback.staged.plan.assigned==[1,0] and
		fallback.staged.plan.avoid==["damage"] and fallback.staged.plan.actions.first.foes==["slow"],"honest smaller action retains the safe request, records missing part and exclusions")

func run(runner):
	t = runner
	var inputs := contrasts()
	for key in inputs: _test(key,inputs[key])
	_smaller()
	return true
