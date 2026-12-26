extends RefCounted
## Isolate authoring versus execution. These are legal synthetic operator
## inputs, never a substitute for player prayers or independent live trials.
const V := preload("res://tests/ActionFlow.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Balancer := preload("res://scripts/spells/SpellBalancer.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

func vectors() -> Dictionary:
	var hit := V.act("projectile","seek",["hurt"])
	var slow := V.act("area","stay_here",["slow"])
	var safe := V.act("area","wear_on_hero",[],"protect")
	var hold := V.act("familiar","seek",["carry_enemy"])
	var gates := V.act("projectile","fly",["hurt"],"nothing",{"only_when":"moving"})
	return {
		"release":V.sketch(hold,[V.after("on_release",slow)]),
		"attract":V.sketch(V.act("area","stay_here",["pull_here"],"nothing",{"toward":"two_enemies_together"})),
		"contacts":V.sketch(V.act("area","wear_on_hero",["ignite","slow"])),
		"approach":V.sketch(hit,[V.after("each_paid_hit",V.act("projectile","seek",["slow"],"nothing",{"toward":"only_struck_enemy"}))]),
		"grapple":V.sketch(V.act("projectile","fly"),[V.after("first_touch",V.act("area","wear_on_hero",[],"pull_me_to_hit_enemy"))]),
		"secondary":V.sketch(V.act("familiar","follow_behind"),[V.after("after_half_second",hit)]),
		"switch":V.sketch(gates,[V.after("also_on_cast",slow.merged({"only_when":"still"},true))]),
		"pair":V.sketch(V.act("closing_pair","natural",["knock_away"])),
		"attach":V.sketch(V.act("familiar","follow_behind"),[V.after("when_parent_appears",V.act("projectile","orbit_parent",["slow"],"nothing",{"copies":2}))]),
		"landing":V.sketch(V.act("projectile","arc_to_target"),[V.after("on_landing",slow)]),
		"reward":V.sketch(V.act("area","wear_on_hero"),[V.after("nearby_death",V.act("area","wear_on_hero",[],"heal"))],{"avoid":["damage"]}),
		"radius":V.sketch(V.act("area","wear_on_hero",["knock_away"],"protect",{"traits":["grow_when_blocking"]})),
		"stop":V.sketch(V.act("projectile","fly_pause_return",["hurt"])),
		"enlarge":V.sketch(V.act("projectile","fly",["hurt"],"nothing",{"traits":["grow_as_it_flies","pierce"]})),
		"orbit":V.sketch(V.act("projectile","widen_when_running",["slow"],"nothing",{"copies":2})),
		"reverse":V.sketch(V.act("projectile","fly",["hurt"],"move_opposite",{"toward":"against_movement"})),
		"manual":V.sketch(hit,[V.after("also_on_cast",safe)],{"cast_parts":"switch_A_B"}),
		"same_event":V.sketch(hit,[V.after("each_paid_hit",slow),V.after("each_paid_hit",safe,"first")]),
		"delay":V.sketch(V.act("projectile","seek",["slow"],"nothing",{"traits":["delay_one_second"]})),
		"moving_drops":V.sketch(V.act("projectile","fly"),[V.after("three_times_along_path",slow)]),
		"second_touch":V.sketch(V.act("area","wear_on_hero",["hurt"]),[V.after("second_hit",slow)]),
		"signal":V.sketch(V.act("area","wear_on_hero"),[V.after("when_three_close",hit.merged({"toward":"closing_enemy"},true))]),
		"distinct_poses":V.sketch(V.act("area","wear_on_hero",["fling_randomly"])),
		"axis":V.sketch(V.act("area","wear_on_hero",["push_away_from_me"])),
		"backshot":V.sketch(V.act("projectile","fly",["hurt"],"nothing",{"toward":"against_movement","copies":3})),
		"steer":V.sketch(V.act("area","wear_on_hero",[],"steer_with_input")),
		"handoff":V.sketch(V.act("projectile","pass_between_foes",["slow"]),[V.after("last_hit",slow)]),
		"interval":V.sketch(hit,[V.after("when_parent_appears",safe.merged({"only_when":"every_third_cast"},true))]),
		"decay":V.sketch(V.act("area","wear_on_hero",[],"repair_shield_with_loot")),
		"shadow":V.sketch(V.act("area","stay_here",[],"hide")),
		"ring":V.sketch(V.act("expanding_ring","wear_on_hero",["ignite"])),
		"aim":V.sketch(V.act("projectile","drop_from_above",["hurt"],"nothing",{"toward":"largest_in_size"}))}

func run(t):
	var meter := Balancer.new()
	var inputs := vectors()
	for key in inputs:
		var idea: Dictionary = inputs[key]
		var preview := D.edit(Compiler.blank(),{},0,"sketch_action",idea,{})
		if not preview.ok:
			t.check(false,key+" no options "+str(preview.feedback))
			continue
		var profile: String = "lasting" if "lasting" in preview.plan.profiles else preview.plan.profiles.back()
		var execution := D.edit(preview.draft,preview.plan,1,"compose_action",V.selection(profile,idea.then.size()),{})
		if not execution.ok:
			t.check(false,key+" execution "+str(execution.feedback))
			continue
		var result := meter.evaluate(execution.review)
		if not result.ok:
			t.check(false,key+" failed combat "+str(result.get("code","")))
			continue
		var check := D.Proof.assess(execution.plan.actions,result.witness)
		t.check(D.Evidence.payoff(result) and check.unverified.is_empty(),key+" preflight "+str(check)+" "+str(result.witness.gates))
		if not check.unverified.is_empty(): print("DEBUG_ACTION ",key," ",result.witness.episodes.slice(0,2))
		else: print("PROBED ",key," ",profile," trials=",result.samples," forms=",check.verified_parts)
	return true
