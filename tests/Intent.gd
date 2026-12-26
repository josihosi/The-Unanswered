extends "res://tests/Audience.gd"
## Separate forms having the right features cannot stand in for the
## requested causal relationship. All conversations here are synthetic.
const Analysis := preload("res://scripts/spells/SpellIntent.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const X := preload("res://tests/Expressions.gd")
const V := preload("res://tests/CompositionSamples.gd")
const U := preload("res://tests/Utility.gd")
const B := preload("res://tests/Choices.gd")
const Tools := preload("res://scripts/prayer/DesignTools.gd")
const A := preload("res://tests/ArenaCase.gd")
const Card := preload("res://scripts/prayer/DeityLines.gd")

static func need(carrier: String, kind: String, result: String) -> Dictionary:
	return {"via":carrier,"when":kind,"outcome":result}

func _targets() -> void:
	var shot := V.piece("projectile","straight",V.touch(1,["slow"]))
	var direct := X.compose(shot)
	var paired := {"interactions":[need("player","cast","fire_projectile"),need("projectile","hit","slow")]}
	var witness := {"seen":{1:true},"evidence":{"-1.slow":true}}
	t.check(Analysis.missing(direct.draft,paired,witness).is_empty(),"paid contact is a hit from a player-launched form")
	t.check(Analysis.missing(direct.draft,paired,{"seen":{1:true},"evidence":{"-1.damage":true}})==[paired.interactions[1]],
		"an unrelated effect never proves the hit")
	var secondary := X.compose(B.pulse(["push"]),[V.child("on_spawn",shot)])
	t.check(secondary.ok and Analysis.missing(secondary.draft,paired)==[paired.interactions[0]],"the parent launches a secondary form")
	var move := {"interactions":[need("player","any","move_player")]}
	for option in [{"kind":"dash","distance":90},{"kind":"exchange","reach":120},{"kind":"backtrack","distance":90}]:
		var yes := X.compose(U.part(option))
		var unrelated := X.compose(V.piece("companion","homing",V.touch(1,["fear"])))
		t.check(yes.ok and Analysis.missing(yes.draft,move).is_empty() and
			Analysis.missing(unrelated.draft,move)==move.interactions,"moving a form is not moving the player "+option.kind)
	var after := {"interactions":[need("projectile","return","heal")]}
	var leech := V.piece("projectile","return",{"kind":"drain","element":"neutral","hits":1})
	var early := V.piece("projectile","return",V.touch(1,["damage"]),{"options":[{"kind":"restore","hp":4}]})
	t.check(Analysis.missing(X.compose(leech).draft,after).is_empty() and
		Analysis.missing(X.compose(early).draft,after)==after.interactions,"immediate recovery cannot prove healing on return")
	var expected := {"interactions":[need("field","approaching","damage"),need("field","retreating","slow")]}
	var dual := X.compose(B.pulse(["damage"],[B.guard("approaching")]),
		[V.child("on_cast",B.pulse(["slow"],[B.guard("retreating")]))])
	t.check(Analysis.missing(dual.draft,expected).is_empty(),"specific creation guard per effect")
	var card := Card.brief(dual.review.data)
	t.check("at once" not in card and "deal damage requires moving toward" in card and
		"slow foes requires moving away" in card,"both independent guards are visible without summing them "+card)
	var same := X.compose(B.pulse(["damage"]),[V.child("on_cast",B.pulse(["slow"]))])
	t.check("2 at once" in Card.brief(same.review.data),"simultaneous unguarded roots retain their actual counts")
	var swapped := {"interactions":[need("field","approaching","slow"),need("field","retreating","damage")]}
	t.check(Analysis.missing(dual.draft,swapped)==swapped.interactions,"same effects on opposite guards are mismatches")
	var design := V.sketch()
	for item in [need("invented","delay","fear"),need("player","script","move_player"),
			need("any","periodic","absolute"),need("any","any","slow").merged({"text":"foreign"})]:
		design.interactions = [item]
		t.check(not Tools.check("sketch",0,design).is_empty(),"closed intent vocabulary "+str(item))
	design.interactions = [need("field","cast","damage"),need("field","periodic","push"),need("field","any","slow")]
	t.check(Tools.check("sketch",0,design).code=="LENGTH","at most two defining interactions")

func _correct() -> bool:
	await _new_visit(4)
	var sk := V.sketch("invoke","crescent","walk","gold")
	sk.interactions = [need("companion","periodic","burn")]
	sk.essentials = ["companion","burn"]
	var leader := V.piece("companion","orbit",V.touch(1,["slow"]),{"aim":"radial","duration":"lasting"})
	var area := V.piece("field","fixed",V.touch(1,["burn"],"ember"),{"aim":"radial","duration":"brief"})
	var unrelated := X.compose(leader,[V.child("on_cast",area)])
	var joined := X.compose(leader,[V.child("drop_three",area)])
	if not unrelated.ok or not joined.ok:
		t.check(false,"independent intent pair "+str([unrelated.feedback,joined.feedback]))
		return false
	t.check(Evidence.difference(unrelated.draft,sk).missing.is_empty() and
		Analysis.missing(unrelated.draft,sk)==sk.interactions and Analysis.missing(joined.draft,sk).is_empty(),
		"flat features coincide while ancestry and timing distinguish the designs")
	t.check(Analysis.missing(joined.draft,sk,{"seen":{1:true,2:true},"evidence":{"-1.slow":true}})==sk.interactions,
		"one paid effect cannot witness another")
	speaker.script_calls = [["sketch",sk],["compose",V.behavior(leader,[V.child("on_cast",area)])],
		["compose",V.behavior(leader,[V.child("drop_three",area)],[],2)],["offer",V.offer(3)]]
	await _submit("Let the little crescent leave burning circles every so often.")
	if not await _await_offer("causal repair"): return false
	var card: Dictionary = s.current_offer()
	t.check(speaker.requests==4 and speaker.handled and s.repairs==0 and card.report.unmatched.is_empty() and
		card.spell.data.style.fit=="direct" and card.report.evidence.has("-2.burn"),
		"one bounded recomposition corrects the missing causal link before binding")
	surface.find_child("Bind",true,false).pressed.emit()
	surface.find_child("Skip",true,false).pressed.emit()
	var a := A.new(t)
	a.wm.set_physics_process(false)
	shop.continue_btn.pressed.emit()
	if game.game_state!="fight": return false
	a.rt = a.wm.magic
	a.wm.deadlines.clear()
	game.player_weapons.clear()
	main.player._sync_stats()
	for i in 6: a.unit(i+1,Vector2.RIGHT.rotated(TAU*i/6.0)*78)
	for j in 160: await a.step()
	var nodes: Array = a.events("spawn").filter(func(e):return e.type==2)
	t.check(nodes.size()==3 and nodes.all(func(e):return e.parent==a.events("spawn")[0].id) and
		nodes[0].pos.distance_to(nodes[1].pos)>45 and a.rt.stats.damage>0 and a.rt.evidence.has("-2.burn"),
		"the accepted spell actually emits three burning fields along the familiar's route")
	a.wm.set_physics_process(true)
	return true

func _limits() -> bool:
	for ceiling in [3,4]:
		await _new_visit(ceiling)
		var idea := V.sketch()
		idea.interactions = [need("player","any","move_player")]
		var shot := V.piece("projectile","homing",V.touch(1,["slow"]))
		var calls := V.steps(idea,V.behavior(shot))
		if ceiling>3: calls.insert(2,["compose",V.behavior(shot,[],[],2)])
		speaker.script_calls = calls
		await _submit("Give me a ride and chill the things chasing me.")
		if not await _await_offer("playable limitation "+str(ceiling)): return false
		var card: Dictionary = s.current_offer()
		t.check(card.spell.data.style.fit=="approximate" and card.report.unmatched==idea.interactions and
			card.report.slow>0 and card.report.travel==0 and speaker.requests==ceiling and
			"moving you" in _labels(),"the game discloses missing player travel even if the offer omits its warning")
		if ceiling>3: t.check(speaker.rejected.back().code=="UNCHANGED","after one unsuccessful correction allow the last checked alternative")
		for lang in ["ru","en"]:
			Ui.language = lang
			var warning := Lines.caution(card.report)
			t.check(warning.contains("перемещение героя" if lang=="ru" else "moving you"),
				"specific authored concession "+lang)
	return true

func _retain() -> bool:
	await _new_visit(8)
	var sketch := V.sketch()
	sketch.interactions = [need("projectile","contact","slow"),need("projectile","return","heal")]
	sketch.essentials = ["homing","return"]
	var useful := V.piece("projectile","homing",V.touch(1,["slow"]))
	var replacement := V.piece("projectile","straight",V.touch(1,["damage"]))
	speaker.script_calls = [["sketch",sketch],["compose",V.behavior(useful)],
		["compose",V.behavior(replacement,[],[],2)],["offer",V.offer(2)]]
	await _submit("Send a little comet to find and chill the nearest foe, then heal me on the way back.")
	if not await _await_offer("retaining verified interactions"): return false
	var card: Dictionary = s.current_offer()
	t.check(speaker.requests==4 and speaker.rejected.back().code=="KEPT_PROPOSAL" and speaker.handled and
		card.report.unmatched==[sketch.interactions.back()] and card.report.missing==["return"] and
		card.report.damage==0.0 and card.report.slow>0 and card.report.healing==0.0 and
		card.spell.data.style.fit=="approximate","a failed correction keeps the last verified interaction and handle")
	var wall := X.compose(B.pulse(["slow"],[B.guard("near_wall")]))
	var path := X.compose(U.part({"kind":"backtrack","distance":90}))
	var world := Analysis.limits(wall.draft,["world_change"])
	var history := Analysis.limits(path.draft,["inventory_change"])
	t.check(world==["near_wall"] and history==["path_only"] and Analysis.limits(wall.draft,[]).is_empty()
		and Analysis.limits(path.draft,["world_change"]).is_empty(),"concessions require an actual substitution")
	for lang in ["ru","en"]:
		Ui.language = lang
		var caution := Lines.caution({"missing":["world_change","inventory_change"],"limits":world+history})
		t.check("96" in caution and caution.contains("время" if lang=="ru" else "won’t rewind"),
			"player-readable, specific limitations "+lang)
	Ui.language = "en"
	return true

func _threats() -> bool:
	var ward := V.piece("field","follow_owner",{"kind":"intercept","shots":2},{"aim":"radial"})
	var pulse := B.pulse(["slow"],[B.guard("boss","hit")])
	var boss := X.compose(pulse)
	var catch := X.compose(ward)
	if not boss.ok or not catch.ok:
		t.check(false,"specialist prerequisites")
		return false
	t.check(Session.wave_limits(boss.draft,2)==["no_boss"] and Session.wave_limits(boss.draft,5).is_empty() and
		Session.wave_limits(catch.draft,5)==["no_shots"] and Session.wave_limits(catch.draft,10).is_empty(),
		"actual roster controls availability, including bosses without shots")
	await _new_visit(6)
	speaker.script_calls = V.steps(V.sketch(),V.behavior(ward))
	await _submit("Catch enemy projectiles for me.")
	if not await _await_offer("specialty warning"): return false
	t.check("no_shots" in s.current_offer().report.limits and "No enemy shots" in _labels() and
		not speaker.context.incoming_enemy_shots and s.current_offer().report.blocked>0,
		"a real practice interception does not imply hostile shots in the next wave")
	return true

func _enact(tester) -> bool:
	var profile := V.sketch()
	profile.interactions = [need("companion","contact","slow"),need("companion","cast","fire_projectile")]
	var bird := V.piece("companion","fixed",V.PASSIVE,{"aim":"radial","options":[{"kind":"placement","offset":60,"spacing":"normal"}]})
	var shot := V.piece("projectile","straight",V.touch(1,["push"]),{"aim":"radial"})
	var request := {"compact":V.steps(profile,V.behavior(bird,[V.child("on_cast",shot,"arc")]))}
	var before := request.duplicate(true)
	var a := A.new(tester)
	if not await a.begin("intent/carrier",request): return false
	var at = a.unit(1,Vector2(60,10))
	for j in 6: await a.step()
	var births := a.events("spawn")
	tester.check(births.size()==2 and births[1].parent==births[0].id and births[1].pos==births[0].pos and
		births[0].pos.distance_to(a.origin)>55 and at.slow_factor<1 and request==before and a.rt.stats.displacement>0,
		"typed obligations materialize both a contact and a physical parent, raw arguments untouched")
	await a.finish()
	var cold := V.piece("companion","homing",V.touch(1,["slow"]))
	for probe in [
			{"avoid":["damage"],"interactions":[need("companion","hit","burn")]},
			{"interactions":[need("companion","any","damage")]},
			{"interactions":[need("field","hit","fear")]}]:
		var no := V.behavior(cold.duplicate(true))
		tester.check(Tools.Bindings.enact(no,probe).is_empty() and no.main==cold,
			"no invention from an exclusion, vague timing, or unrelated form")
	var ambiguous := V.behavior(cold,[V.child("on_cast",cold.duplicate(true))])
	tester.check(Tools.Bindings.enact(ambiguous,{"interactions":[need("companion","contact","push")]}).is_empty(),
		"two candidates require an explicit assignment")
	return true

func _bindings() -> bool:
	var sk := V.sketch()
	for invalid in [[{"rule":"script","part":1}],[{"rule":"return","part":0}],
			[{"rule":"highest_hp","part":true}],[{"rule":"return","part":1,"data":{}}]]:
		sk.signature = invalid
		t.check(not Tools.check("sketch",0,sk).is_empty(),"signature is closed and typed")
	for k in Tools.Bindings.schema().items.properties.rule.enum:
		t.check(Tools.Bindings.HINTS.has(k) and Card._feature(k)!="","signature has public wording "+k)
	var profile := {"part":1,"rule":"grow_in_flight"}
	sk.signature = [profile]
	var shot := V.piece("projectile","straight",V.touch(1,["push"]),{"aim":"radial"})
	var first := Tools.edit(X.Compiler.blank(),{},0,"sketch",sk,{})
	var raw := V.behavior(shot)
	var plan := Tools.edit(first.draft,first.plan,1,"compose",raw,{})
	if not plan.ok:
		t.check(false,"binding failed "+str(plan.feedback))
		return false
	t.check(plan.feedback.bound==[profile] and plan.draft.bodies[0].ramp.on=="distance" and raw.main.options==[],
		"the sketch fixed physical behavior without mutating input")
	var proof := {"seen":{1:true,2:true},"evidence":{"2.distance_gain":true,"1.grow":true}}
	t.check(Tools.Bindings.missing(plan.draft,sk,proof)==[profile],"same label with unrelated provenance does not qualify")
	proof.evidence["1.distance_gain"] = true
	t.check(Tools.Bindings.missing(plan.draft,sk,proof).is_empty(),"flight evidence matched to its own form")
	var moving := Tools.edit(first.draft,first.plan,1,"compose",V.behavior(B.pulse(["slow"])),{})
	t.check(moving.ok and moving.draft.bodies[0].path.kind=="line" and moving.draft.bodies[0].ramp.on=="distance",
		"explicit flight binding makes a disk move")
	var stationary := V.behavior(V.piece("ring","fixed",V.touch(1,["slow"]),{"aim":"radial"}))
	var bad := Tools.edit(first.draft,first.plan,1,"compose",stationary,{})
	t.check(bad.ok and bad.feedback.get("missing_essentials")==["grow_in_flight"] and bad.plan.repair_once and
		not bad.feedback.signature_gaps.is_empty(),"a stationary ring remains a visible mismatch")
	var returning := V.sketch()
	returning.signature = [{"part":1,"rule":"return"}]
	var locked := Tools.edit(X.Compiler.blank(),{},0,"sketch",returning,{})
	var conflict := raw.duplicate(true)
	conflict.main.options = [{"kind":"then","motion":"dwell","age":30}]
	var saved := Tools.edit(locked.draft,locked.plan,1,"compose",conflict,{})
	t.check(saved.ok and saved.feedback.has("binding_conflict") and saved.plan.repair_once and
		saved.feedback.missing_essentials==["return"] and saved.draft.bodies[0].path.kind=="line" and
		saved.plan.behavior.main==conflict.main and not saved.feedback.has("bound"),
		"unbound proposal is checked separately, kept exactly and flagged for correction "+str(saved.feedback.get("code")))
	locked.plan.avoid = ["damage"]
	conflict.main.contact = V.touch(1,["damage"])
	var blocked := Tools.edit(locked.draft,locked.plan,1,"compose",conflict,{})
	t.check(not blocked.ok and blocked.feedback.code=="FORBIDDEN_EFFECT","conflicting binding cannot bypass prohibitions")
	await _new_visit(9)
	sk.interactions = [need("projectile","distance","grow")]
	speaker.script_calls = V.steps(sk,raw)
	speaker.pretty_echo = true
	await _submit("Make the flying disk spread out the farther it goes.")
	if not await _await_offer("binding route"): return false
	var card: Dictionary = s.current_offer()
	t.check(speaker.requests==3 and speaker.handled and card.report.evidence.has("1.distance_gain") and
		card.spell.data.style.fit=="direct" and card.report.missing.is_empty() and card.report.unmatched.is_empty(),
		"three decisions through production checks and actual paid motion")
	await _new_visit(10)
	speaker.script_calls = [["sketch",sk],["compose",stationary],
		["compose",stationary.merged({"drawing":2},true)],["offer",V.offer(2)]]
	await _submit("I want the disk to expand during its flight.")
	if not await _await_offer("retained alternative"): return false
	card = s.current_offer()
	t.check(card.report.missing==["grow_in_flight"] and card.spell.data.style.fit=="approximate" and
		"growth during flight" in _labels(),"the fallback explains the real missing motion")
	return true

func _paired_options() -> void:
	var first := Tools.edit(X.Compiler.blank(),{},0,"sketch",V.sketch(),{})
	var post := V.piece("span","",V.touch(1,["slow"]),{"aim":"radial"})
	post.form = {"kind":"span"}
	var plain := Tools.edit(first.draft,first.plan,1,"compose",V.behavior(post),{})
	post.options = [{"kind":"attach","to":"ground"}]
	var grounded := Tools.edit(first.draft,first.plan,1,"compose",V.behavior(post),{})
	t.check(grounded.ok and plain.ok and grounded.draft==plain.draft,"explicit world frame on an independent span is identical to its default")
	post.options[0].to = "owner"
	var walking := Tools.edit(first.draft,first.plan,1,"compose",V.behavior(post),{})
	t.check(walking.feedback.get("code")=="PAIR_ACTION" and walking.feedback.field=="main.options" and
		"attach" in walking.feedback.hint,"invalid attachment points at the actual option")
	post.options[0].to = "ground"
	post.contact = V.PASSIVE
	var bare := Tools.edit(first.draft,first.plan,1,"compose",V.behavior(post),{})
	t.check(bare.feedback.get("code")=="PAIR_ACTION" and bare.feedback.field=="main.contact","world frame does not invent a line attack")
	var current := V.piece("field","fixed",V.touch(1,["slow"]),{"options":[{"kind":"force","distance":15}]})
	var child := V.piece("projectile","straight",V.touch(1,["damage"]),{"options":[{"kind":"push_direction","basis":"along_aim"}]})
	var args := V.behavior(current,[V.child("on_cast",child)])
	var saved := args.duplicate(true)
	var advice := Tools.modifier_advice(first.draft,first.plan,1,args,{})
	t.check(args==saved and advice.get("inactive",[]).size()==2 and advice.has("price") and advice.price[0]<=advice.price[1],
		"side-effect-free checked advice addresses all unused modifiers")
	child.contact = V.touch(1,["push"])
	var one := Tools.modifier_advice(first.draft,first.plan,1,args,{})
	t.check(one.get("inactive",[])==[{"field":"main.options","remove":["force"]}],"other part's direction is still paid for")
	current.contact = V.touch(1,["pull"])
	t.check(Tools.modifier_advice(first.draft,first.plan,1,args,{}).is_empty(),"actual directional choices remain unchanged")

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	_targets()
	_paired_options()
	if not await _correct() or not await _limits() or not await _retain(): return false
	if not await _bindings() or not await _threats(): return false
	shop.continue_btn.pressed.emit()
	await _frame()
	if game.game_state!="fight": return false
	return await _enact(t)
