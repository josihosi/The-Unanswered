extends "res://tests/Audience.gd"
## Offline typed decisions through the real prayer UI, verifier and arena.
## These tests establish executable relations, never language understanding.
const W := preload("res://scripts/prayer/Weave.gd")
const R := preload("res://tests/WishFlow.gd")
const V := preload("res://tests/ActionFlow.gd")
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Measure := preload("res://scripts/spells/WishMeasure.gd")
const A := preload("res://tests/ArenaCase.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")

static func part(actor: String, travel: String, effects := [], opts := {}) -> Dictionary:
	var part_data := {"first_word":1,"last_word":0,"actor":actor,"travel":travel,"enemy_effects":[],"support":"none",
		"only_when":"always","copies":1,"traits":[]}.merged(opts,true)
	for effect in effects:
		if effect in W.BENEFIT: part_data.support = effect
		elif effect in W.INHERIT: part_data.parent_attack = effect
		else: part_data.enemy_effects.append(effect)
	return part_data

static func after(when: String, what: Dictionary, parent := "previous") -> Dictionary:
	return {"parent":parent,"when":when,"actor_after":what.merged({"parent_attack":"none"})}

static func idea(first: Dictionary, then := [], opts := {}) -> Dictionary:
	return {"start":"press_to_cast","first":first,"then":then,"group":"together","avoid":[],"missing":[]}.merged(opts,true)

static func art(count: int, profile := "far", drawing := 1) -> Dictionary:
	var image: Dictionary = V.sketch({}).figure
	image.silhouette = "diamond"
	image.emphasis = "free"
	var paint := V.selection(profile,count-1,drawing)
	paint.erase("flourishes")
	paint.signals = []
	for i in count: paint.signals.append({"pattern":"none","when":"effect","anchor":"actor"})
	if paint.has("appearances"):
		paint.later_actors_art = paint.appearances
		paint.erase("appearances")
	return paint.merged({"first_actor_art":image})

static func calls(score: Dictionary, profile := "far", judgments := []) -> Array:
	var amount: int = 1+score.then.size()
	var fit := judgments.duplicate()
	if fit.is_empty():
		fit.resize(amount)
		fit.fill("met")
	return [["weave",score],["illustrate",art(amount,profile)],R.offer(fit)]

static func example() -> Array:
	return calls(idea(part("shot","straight_at_enemy",["damage","slow"],{"traits":["smaller"]})))

func _fight() -> bool:
	var arena := A.new(t)
	if not await arena.begin("weave/contact",{"compact":example()}): return false
	arena.rt.monitor = Witness.new()
	var target = arena.unit(1,Vector2.RIGHT*55)
	await arena.finish()
	var observations: Dictionary = arena.rt.monitor.result()
	var tested := Measure.assess(book.design.reading,observations,book.design.assigned)
	t.check(s.provider.handled and s.provider.valid_request and arena.rt.stats.slow>0 and target.hp<100,"bound paid pair on the same enemy")
	t.check(tested.unconfirmed.is_empty(),"measured first hit "+str(tested))
	return true

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	_protocol()
	if not await _links(): return false
	if not await _groups(): return false
	if not await _checked(): return false
	if not await _preserve(): return false
	if not await _addition(): return false
	if not await _anchor_change(): return false
	if not await _priced_edit(): return false
	if not await _recover(): return false
	if not await _growing_site(): return false
	if not await _substitute(): return false
	if not await _expert(): return false
	return await _fight()

static func correction(index: int, replacement: Dictionary, drawing := 1, when := "parent_hits", parent := "previous") -> Array:
	replacement = replacement.duplicate(true).merged({"parent_attack":"none"})
	replacement.erase("first_word")
	replacement.erase("last_word")
	return ["change_part",{"drawing":drawing,"part":index,"replacement":replacement,"when":when,"parent":parent}]

func _trial_feedback() -> void:
	# A substitute can drop a clause between two requirements on the same actor.
	var wish := R.read([R.clause("foe","take_damage"),R.clause("foe","burn"),R.clause("foe","slow")])
	var proof := {"episodes":[[[1,-1,["present","damage"]]]]}
	var check := Measure.assess(wish,proof,[1,0,1])
	var expected := [{"requirement":2,"state":"unassigned","missing":["unassigned"]},{"part":1,"missing":["slow"]}]
	var session := Session.new()
	session._transcript.append({"name":"illustrate","feedback":{"ok":true,"wish_check":check}})
	t.check(session._history()[0].feedback.absent_in_trials==expected,"preserve original requirement position and observed part")
	session._transcript.append({"name":"change_part","feedback":{"ok":false,"code":"UNCHANGED"}})
	t.check(session._history()[0].feedback.absent_in_trials==expected,"rebuilding accepted history preserves the gap")
	t.check(check.unconfirmed==[2,3] and not check.items[1].has("part"),"reporting cannot bind or confirm an omitted requirement")
	session.free()
	var extras := R.read([R.clause("creation","appearance_only"),R.clause("player","gain_energy"),R.clause("foe","burn")])
	var gaps: Array = W.compact("illustrate",{"wish_check":Measure.assess(extras,{},[1,0,2])}).absent_in_trials
	t.check(gaps==[{"requirement":1,"state":"visual","missing":["recognition"]},
		{"requirement":2,"state":"unavailable","missing":["gain_energy"]},
		{"requirement":3,"state":"unseen","missing":["present","fire_tick"]}],"never invent a witnessed actor for an unobserved requirement")

func _protocol() -> void:
	_trial_feedback()
	var initial := idea(part("shot","ahead_of_me",["poison"]))
	var source := "A venom arrow across the floor"
	var state := W.start(initial,source,Compiler.blank(),{},0,{})
	t.check(state.ok and state.reading.facts.essential[0].request.travel=="ahead_of_me" and state.reading.quotes==[source],"one immutable source-cited executable plan")
	var prior := W.C.fingerprint(initial)
	var bad := initial.duplicate(true)
	bad.first.first_word = 4
	bad.first.last_word = 2
	t.check(W.start(bad,source,Compiler.blank(),{},0,{}).feedback.code=="CITATION","reject backwards spans")
	bad.first.last_word = 5
	var partial := W.start(bad,source,Compiler.blank(),{},0,{})
	t.check(partial.ok and partial.reading.uncited==["A venom arrow","floor"],"show uncovered phrases to reviewer without interpreting their words")
	for field in ["run","script","name","id","raw_target"]:
		var untrusted := initial.duplicate(true)
		untrusted.first[field] = "x"
		t.check(not W.start(untrusted,source,Compiler.blank(),{},0,{}).ok,"closed input "+field)
	var first := W.start(idea(part("shot","own_gesture",["carry_parent_attack"])),source,Compiler.blank(),{},0,{})
	t.check(not first.ok and first.feedback.code in ["NO_PARENT","EXTRA"],"no free attacks")
	var opposite := W.start(idea(part("shot","circle_hero_clockwise",["damage"],{"traits":["counterclockwise"]})),source,Compiler.blank(),{},0,{})
	t.check(not opposite.ok and opposite.feedback.code=="WINDING","do not quietly invert direction")
	var illegal := W.start(idea(part("living_helper","stay_here",["damage"]),[after("parent_hits",part("shot","straight_at_enemy",["carry_parent_attack"]))]),source,Compiler.blank(),{},0,{})
	t.check(not illegal.ok and illegal.feedback.code=="EMITTER","an emitter with its attack removed cannot trigger on payment")
	t.check(W.C.fingerprint(initial)==prior and state.reading.facts.is_read_only() and state.reading.facts.essential.front().request.is_read_only(),"caller unchanged and accepted reading immutable")
	var raw := Wire.request({"context":{},"history":[],"word_count":6,"design":true},["weave","expert","decline"])
	var params: Dictionary = raw.tools[0].parameters
	t.check(raw.tools.map(func(tool):return tool.name)==["weave","expert","decline"] and not params.properties.has("core"),"mechanics are selected before art")
	_wire(raw)
	var no := W.D.Evidence.AVOID
	var limited := W.schema("weave",{"avoid":no})
	var launch: Dictionary = params.properties.first.properties
	var first_options: Dictionary = W.schema("weave",{}).properties.first.properties
	var variants: Dictionary = limited.properties.then.items.properties.actor_after.properties
	var replacement := W.schema("change_part",{"avoid":no,"parts":2,"handle":1})
	var allowed: Array = variants.enemy_effects.items.enum+variants.support.enum
	var live: Array = first_options.enemy_effects.items.enum+first_options.support.enum
	for e in ["damage","electric_hit","temporarily_recruit","poison","set_alight","drain_on_return","heal_hero_at_birth","heal_hero_if_inside","heal_nearby_other_helper","guard_helper_nearest_hero","guard_helper_farthest_from_hero","dash","evade","swap_hero_with_foe","carry_then_release","throw_randomly"]:
		t.check(e not in allowed and e in live,"direct exclusion "+e)
	t.check("living_helper" not in variants.actor.enum and "automatic" not in limited.properties.start.enum and
		"random_one_each_cast" not in limited.properties.group.enum and "half_chance_per_hit" not in limited.properties.then.items.properties.when.enum,
		"exclude actors and activation rules on the same visit")
	t.check(variants.enemy_effects==replacement.properties.replacement.properties.enemy_effects and "push_along_path" in allowed and
		"absorb_hits" in allowed and "copy_parent_attack" in variants.parent_attack.enum and not launch.has("parent_attack"),"only children can inherit")
	var actual: Dictionary = W.A.step_schema().properties
	for k in W.GATES: t.check(W.GATES[k] in actual.only_when.enum,"gate exposed "+k)
	for k in W.CAUSE.values(): t.check(k in W.A.WHEN and (k=="on_block" or k in W.D.Proof.SOURCES),"event accounted for "+k)
	for k in W.IMPACT.values(): t.check(k in W.A.CONTACTS,"effect accounted for "+k)
	for k in W.BENEFIT.values(): t.check(k in W.A.HERO,"hero benefit accounted for "+k)
	for k in W.PATH.values():
		t.check(k[0] in actual.motion.enum and (k.size()<2 or k[1] in actual.toward.enum) and (k.size()<3 or k[2] in W.A.TRAITS),"every path lowers to legal typed fields "+str(k))

func _wire(opening: Dictionary) -> void:
	# Inspect the actual function menus. An option in a compiler table is
	# useless if a valid function argument cannot select it.
	var p: Dictionary = opening.tools[0].parameters
	var d: Dictionary = p["$defs"]
	var extra: Dictionary = p.properties.then.items.properties.actor_after.properties
	t.check(p.properties.first.properties.travel=={"$ref":"#/$defs/travel"} and
		extra.travel.anyOf[0]==p.properties.first.properties.travel,"shared first and later choices")
	for path in W.CHILD_PATHS:
		t.check(path not in d.travel.enum and path in extra.travel.anyOf[1].enum,"child-only reference "+path)
	for code in ["rain_at_aim","arc_to_aim","rise_at_aim","straight_away_from_enemy","chase_smallest_enemy","chase_largest_enemy","chase_strongest_enemy","chase_hit_then_return_to_launch","chase_hit_then_return_to_hero","chase_then_timed_return_to_hero","chase_then_timed_return_to_launch"]:
		t.check(code in d.travel.enum,"explicit launch relationship "+code)
	for code in ["heal_hero_if_inside","heal_hero_at_birth","heal_nearby_other_helper","guard_helper_nearest_hero","guard_helper_farthest_from_hero"]:
		t.check(code in d.support.enum and code not in d.enemy_effects.items.enum,"explicit support "+code)
	t.check("stun_on_contact" in d.enemy_effects.items.enum and "alternate_on_successive_casts" in p.properties.group.enum and
		"after_one_whole_orbit" in p.properties.then.items.properties.when.enum,"states, events and separate casts")
	t.check("hero_starts_moving" in p.properties.start.enum and "hero_moving" in d.only_when.enum and
		"hero_stops_moving" in p.properties.start.enum and "hero_still" in d.only_when.enum,"transitions and ongoing states")
	for field in ["actor","travel","support","enemy_effects","only_when","traits"]:
		t.check(not d[field].get("description","").is_empty(),"visible descriptions "+field)
	var snap := {"context":{},"direct":true,"handle":1,"history":[],"term_count":2,"parts":2,"profiles":["far","wide"]}
	for tool in ["illustrate","offer"]:
		var repair := Wire.request(snap,[tool,"change_part","decline"])
		var finish := Wire.request(snap,[tool,"decline"])
		t.check("change_part" in repair.instructions and "change_part" not in finish.instructions,"no instructions for spent choices "+tool)
		if tool=="illustrate":
			var art_fields: Dictionary = finish.tools.front().parameters.properties
			t.check(art_fields.first_actor_art.properties.has("silhouette") and
				art_fields.keys().find("first_actor_art")<art_fields.keys().find("later_actors_art") and
				art_fields.signals.minItems==2,"draw front actor before successor and request two signal slots")
	var invalid := W.start(idea(part("disk","chase_struck_enemy_then_return_to_hero",["damage"])),"Input",Compiler.blank(),{},0,{})
	t.check(not invalid.ok and invalid.feedback.field=="first.travel","refuse a reference that needs a parent at launch")
	var hint: String = invalid.feedback.hint
	t.check("chase_hit_then_return_to_hero" in hint and "chase_hit_then_return_to_launch" in hint,"keep both reachable turns on repair")
	for home in ["hero","launch"]:
		for turn in ["hit","timed"]:
			var travel: String = ("chase_hit_then_return_to_" if turn=="hit" else "chase_then_timed_return_to_")+home
			var state := W.start(idea(part("shot",travel,["damage"])),"Motion",Compiler.blank(),{},0,{})
			t.check(state.ok,"priced path "+travel)
			if not state.ok: continue
			var row: Dictionary = W.compact("weave",state.feedback).actors.front()
			t.check(row.turn==("on_applied_hit" if turn=="hit" else "timed_even_on_miss") and
				row.destination==("moving_hero" if home=="hero" else "fixed_launch_point"),"receipt identifies both endpoint and cause "+travel)

func _links() -> bool:
	var shot := part("shot","chase_nearest_enemy",["damage"],{"traits":["smaller"]})
	var successor := part("shot","chase_nearest_enemy",["carry_parent_attack"],{"traits":["smaller"]})
	var plan := idea(shot,[after("parent_born",successor)],{"start":"automatic"})
	var text := "Let it rest before it takes a new form and hunts a monster."
	var initial := W.start(plan,text,Compiler.blank(),{},0,{})
	var arg := {"drawing":1,"child":2,"source_travel":"stay_here","child_travel":"keep",
		"when":"replace_parent_after_pause","parent_attack":"keep"}
	var link: Dictionary = W.links(initial.plan).front()
	t.check(link.source==1 and link.child==2 and link.when=="parent_born" and link.source_declares==["damage"] and
		link.source_applies==[] and link.child_declares==[] and link.child_applies==["damage"],"show raw donor and effective recipient before paint")
	var call := Wire.request({"context":{"links":[link]},"direct":true,"handle":1,"history":[],"term_count":2,
		"parts":2,"profiles":["far"],"children":[2]},["illustrate","change_part","change_link","decline"])
	var fields: Dictionary = call.tools[2].parameters.properties
	t.check(fields.child.enum==[2] and fields.drawing.enum==[1] and "independent_cast" not in fields.when.enum and
		not fields.has("enemy_effects") and not fields.has("parent"),"only existing linked endpoints, fixed raw effect and parent")
	var independent := plan.duplicate(true)
	independent.then[0] = after("independent_cast",shot)
	var separate := W.start(independent,text,Compiler.blank(),{},0,{})
	t.check(separate.ok and W.links(separate.plan).is_empty(),"no unbound partner for independent casts")
	var guarded := plan.duplicate(true)
	guarded.first.enemy_effects = ["slow"]
	guarded.avoid = [{"effect":"damage","first_word":1,"last_word":2}]
	var protected := W.start(guarded,text,Compiler.blank(),{},0,{})
	var rearmed := W.change_link(arg.merged({"parent_attack":"copy_parent_attack"},true),protected.plan,protected.reading,
		Compiler.blank(),{"avoid":["damage"]},1,{})
	t.check(rearmed.ok and rearmed.plan.avoid==["damage"] and rearmed.feedback.link.source_applies==["slow"] and
		rearmed.feedback.link.child_applies==["slow"],"reprice a copy without changing exclusions or inventing damage")
	var stamp := W.C.fingerprint(initial.plan)
	for bad in [{"drawing":0},{"child":1},{"child":3},{"parent":1},{"when":"independent_cast"},
			{"when":"parent_hits"},{"source_travel":"on_parent"},{"parent_attack":"malformed"}]:
		var denied := W.change_link(arg.merged(bad,true),initial.plan,initial.reading,Compiler.blank(),{},1,{})
		t.check(not denied.ok and W.C.fingerprint(initial.plan)==stamp,"invalid linked edit preserves draft "+str(bad))
	var change := W.change_link(arg,initial.plan,initial.reading,Compiler.blank(),{},1,{})
	t.check(change.ok and change.plan.weave.first.enemy_effects==["damage"] and change.plan.actions.first.foes.is_empty()
		and change.plan.actions.then.front().action.foes==["hurt"] and W.C.fingerprint(initial.plan)==stamp,"edit paths and event without changing the donor")
	if not change.ok: return false
	var pair: Dictionary = change.plan.relation
	t.check(pair.tests.is_read_only() and initial.reading.facts.essential[0].request.travel=="chase_nearest_enemy"
		and pair.tests.essential[0].request.travel=="stay_here","keep previous reading for comparison")
	var s1 := [1,-1,pair.tests.essential[0].observations]
	var s2 := [2,0,pair.tests.essential[1].observations]
	var seen := {"items":[{"state":"seen"},{"state":"seen"}]}
	var trial := {"verified_parts":[1,2]}
	t.check(Measure.linked(pair,seen,trial,{"episodes":[[s1,s2]]}),"joint observations in one chain")
	t.check(not Measure.linked(pair,seen,trial,{"episodes":[[s1],[[1,-1,["present"]],s2]]}) and
		not Measure.linked(pair,seen,trial,{"episodes":[[[1,-1,["present"]],s1,s2]]}),"separate casts or sibling actors cannot prove a link")
	var before := {"items":[{"state":"seen","observed":["travel"]},{"state":"seen","observed":["slow"]},{"state":"seen","observed":["burn"]}]}
	var after_edit := before.duplicate(true)
	after_edit.items[0].observed = ["stationary"]
	after_edit.items[2].observed = ["travel"]
	t.check(Measure.amendment(before,after_edit,[1,2]).clause==3,"no sacrifice of another actor")
	await _new_visit(6)
	var lost := correction(1,part("shot","stay_here"),2)
	speaker.script_calls = [["weave",plan],["illustrate",art(2)],lost,["change_link",arg.merged({"drawing":2},true)],
		["illustrate",art(2,"far",3)],R.offer(["met","met"],4)]
	await _submit(text)
	if not await _await_offer("linked correction after rejected edit"): return false
	var checked: Dictionary = s.current_offer().report
	t.check(speaker.handled and speaker.requests==6 and speaker.valid_request and speaker.largest_echo<65536 and
		speaker.rejected.size()==1 and speaker.rejected[0].code=="IMPACT_SOURCE" and "change_link" in speaker.rejected[0].next_tools,
		"one invalid edit may be repaired inside the original allowance")
	t.check(checked.get("revised_link",[])==[1,2] and checked.wish_check.unconfirmed.is_empty() and
		not checked.original_check.unconfirmed.is_empty(),"verify the revised sequence and retain the original comparison")
	var handoff: Dictionary = speaker.last_feedback.get("one_trial",{}).get("switch",{})
	t.check(handoff.get("born")==48 and handoff.get("retired")==48 and handoff.get("source_displacement_px")==0
		and handoff.get("source_first_hit")=="none","show a real swap without a premature hit "+str(handoff))
	await _new_visit(5)
	var reverse := arg.merged({"when":"replace_parent_on_foe_contact","source_travel":"keep","child_travel":"stay_here"},true)
	speaker.script_calls = [["weave",plan],["change_link",reverse],["illustrate",art(2,"far",2)],R.offer(["met","met"],3)]
	await _submit("Fly first. Switch to a fixed form on contact.")
	if not await _await_offer("reverse linked order before drawing"): return false
	t.check(speaker.handled and speaker.requests==4 and speaker.rejected.is_empty() and
		s.current_offer().report.wish_check.unconfirmed.is_empty(),"tested opposite order before first drawing")
	await _new_visit(6)
	speaker.script_calls = [["weave",plan],["illustrate",art(2)],lost,
		["change_link",arg.merged({"drawing":2,"when":"parent_hits"},true)],R.offer(["reduced","reduced"])]
	await _submit(text)
	if not await _await_offer("two invalid edits"): return false
	t.check(speaker.handled and speaker.requests==5 and speaker.rejected.size()==2 and speaker.rejected.back().code=="EMITTER"
		and speaker.rejected.back().next_tools==["offer","decline"],"second error closes edits with the original tested handle")
	var original_price: int = s.current_offer().quote.power
	for post in [false,true]:
		await _new_visit(6)
		var steps := [["weave",plan]]
		if post: steps.append(["illustrate",art(2)])
		steps.append(["change_link",arg.merged({"drawing":steps.size()},true)])
		steps.append(["illustrate",art(2,"far",99)])
		if not post: steps.append(["illustrate",art(2)])
		steps.append(R.offer(["reduced","reduced"],2 if post else 3))
		speaker.script_calls = steps
		await _submit(text)
		if not await _await_offer("failed redraw "+str(post)): return false
		t.check(speaker.handled and speaker.requests==5 and speaker.rejected.size()==1 and
			speaker.rejected.front().code==("KEPT_PROPOSAL" if post else "KEPT_DRAWING") and
			s.current_offer().quote.power==original_price and not s.current_offer().report.has("revised_link"),
			"restore charged handles and remove abandoned edits after redraw "+str(post))
	return true

func _groups() -> bool:
	var manual := idea(part("shot","straight_at_enemy",["damage"]),[after("independent_cast",part("disk","on_hero",["heal_hero_at_birth"]))],
		{"group":"choose_A_or_B"})
	var selection := W.start(manual,"choice",Compiler.blank(),{},0,{})
	t.check(selection.ok and "persists" in W.compact("weave",selection.feedback).get("mode",""),
		"tell the artist which selector already preserves deliberate player choice")
	manual.then.clear()
	var missing := W.start(manual,"choice",Compiler.blank(),{},0,{})
	var failure: Dictionary = missing.feedback.get("counteroffer",{}).get("original_failure",{})
	t.check(failure.get("code")=="CHOICE_COUNT" and "independent_cast" in failure.get("hint",""),
		"give the actual ordinary launch option, not the compiler spelling")
	var steps := [after("parent_born",part("shot","straight_at_enemy",["damage"])),
		after("parent_born",part("shot","straight_at_enemy",["poison"]))]
	var bundle := idea(part("shot","straight_at_enemy",["slow"]),steps,
		{"avoid":[{"effect":"random","first_word":1,"last_word":0}]})
	var initial := W.start(bundle,"test",Compiler.blank(),{},0,{})
	t.check(initial.ok,"initial grouped pricing "+str(initial.feedback.get("code","OK")))
	if not initial.ok: return false
	var menu := W.group_options(initial.plan)
	t.check(menu=={"cast_starts":[1,2,3],"detach_from_parent":[2,3],"groups":["alternate_on_successive_casts"]},
		"no random, three-way toggle or duplicate selection in the correction menu")
	var arg := {"drawing":1,"group":"alternate_on_successive_casts"}
	var change := W.change_group(arg,initial.plan,initial.reading,Compiler.blank(),{},1,{})
	t.check(change.ok,"regrouped pricing "+str(change.feedback.get("code","OK")))
	if not change.ok: return false
	var duplicate := bundle.duplicate(true)
	duplicate.then[1].actor_after.enemy_effects = ["damage"]
	var earlier := W.start(duplicate,"test",Compiler.blank(),{},0,{})
	t.check(earlier.ok and W.change_group(arg,earlier.plan,earlier.reading,Compiler.blank(),{},1,{}).feedback.get("code")=="SAME_BRANCH",
		"regrouping never counts duplicate effects as different mechanics")
	t.check(change.plan.actions.cast_parts=="cycle_between_casts" and change.plan.actions.then.all(func(s):return s.when=="also_on_cast")
		and initial.plan.actions.then.all(func(s):return s.when=="when_parent_appears") and
		change.plan.regroup.tests.essential.all(func(c):return "sequence_selection" in c.observations and c.parent_part==0),
		"one priced edit changes every launch while preserving the original")
	for bad in [{"drawing":0},{"group":"random_one_each_cast"},{"group":"choose_A_or_B"},{"bonus":true}]:
		t.check(not W.change_group(arg.merged(bad,true),initial.plan,initial.reading,Compiler.blank(),{},1,{}).ok,
			"closed cast correction")
	for attached in [part("trail","along_parent_path",["set_alight"]),part("shot","straight_at_enemy",["copy_parent_attack"])]:
		var pair := W.start(idea(part("shot","straight_at_enemy",["damage"]),[after("parent_born",attached)]),"test",Compiler.blank(),{},0,{})
		t.check(pair.ok and W.group_options(pair.plan).is_empty(),"never separate a donor or attached trail")
	var observed := {"episodes":[[[1,-1]],[[2,-1]],[[3,-1]]]}
	var same := {"episodes":[[[1,-1],[2,-1],[3,-1]]]}
	var verified := {"unverified":[]}
	var check := {"unconfirmed":[]}
	t.check(Measure.regrouped(change.plan.regroup,check,verified,observed) and
		not Measure.regrouped(change.plan.regroup,check,verified,same) and
		not Measure.regrouped(change.plan.regroup,check,{"unverified":[[2,"slow"]]},observed),
		"every alternative must be witnessed separately with its own effects")
	var extra := part("shot","straight_at_enemy",["slow"],{"only_when":"every_second_cast"})
	var periodic := W.start(idea(part("shot","straight_at_enemy",["damage"]),[after("parent_born",extra)]),"test",Compiler.blank(),{},0,{})
	t.check(periodic.ok and W.compact("weave",periodic.feedback).get("periodic",{}).get("parts")==[2]
		and W.group_options(periodic.plan).is_empty(),"explain stacking without silently deleting a periodic condition")
	for late in [false,true]:
		await _new_visit(6)
		var sequence := [["weave",bundle]]
		if late: sequence.append(["illustrate",art(3)])
		sequence.append(["change_group",arg.merged({"drawing":sequence.size()},true)])
		sequence.append(["illustrate",art(3,"far",sequence.size())])
		sequence.append(R.offer(["met","met","met"],sequence.size()))
		speaker.script_calls = sequence
		await _submit("Three different effects in rotation, never at random")
		if not await _await_offer("retest complete cast group"): return false
		var report: Dictionary = s.current_offer().report
		t.check(speaker.handled and speaker.valid_request and speaker.rejected.is_empty() and
			report.get("revised_group",{}).get("mode")==arg.group and report.wish_check.unconfirmed.is_empty()
			and not report.original_check.unconfirmed.is_empty(),"honest comparison before and after regrouping")
		var first: Array = speaker.last_feedback.get("one_trial",{}).get("spawned_parts_by_cast",[])
		t.check(first==[[1],[2],[3],[1]],"four real launches in order, including the wrap "+str(first))
	return true

func _checked() -> bool:
	await _new_visit(W.C.MAX_DECISIONS)
	speaker.script_calls = example()
	var previews := []
	var measured := []
	s.action_preview.connect(func(data):previews.append(data),CONNECT_ONE_SHOT)
	s.constraints_checked.connect(func(data):measured.append(data),CONNECT_ONE_SHOT)
	await _submit("Make a tiny dart zip out and chill the creature it stings")
	if not await _await_offer("direct illustration"): return false
	var checked: Dictionary = s.current_offer().report
	t.check(speaker.handled and speaker.valid_request and speaker.requests==3 and speaker.largest_echo<65536,"one priced action, illustration and final comparison "+str(speaker.shapes))
	t.check(measured.size()==1 and previews.size()==1 and checked.wish_check.unconfirmed.is_empty() and checked.comparison==["met"],"typed observations reach the card "+str(checked.wish_check))
	print("DIRECT ",speaker.shapes," total_request_bytes=",speaker.transmitted)
	await _new_visit(W.C.MAX_DECISIONS)
	var score := idea(part("living_helper","follow_behind_hero",["slow"]),[after("half_second_later",part("shot","chase_nearest_enemy",["copy_parent_attack"]))])
	var plan := W.start(score,"typed",Compiler.blank(),{},0,{})
	t.check(plan.ok and not plan.plan.has("alternative"),"anchored copy priced "+str(plan.feedback.get("code","")))
	if not plan.ok: return false
	speaker.script_calls = calls(score,plan.plan.profiles[0],["met","met"])
	await _submit("Follow me and slow anything you touch. After a pause fire your attack again as a separate homing bolt.")
	if not await _await_offer("shared attack"): return false
	t.check(speaker.handled and s.repairs==0 and speaker.largest_echo<65536 and speaker.shapes.size()==3,"two actors fit even with echoed tools "+str(speaker.shapes))
	print("DIRECT PAIRED ",speaker.shapes," total_request_bytes=",speaker.transmitted)
	return true

func _priced_edit() -> bool:
	var child := after("independent_cast",part("living_helper","follow_behind_hero"))
	for guard in ["guard_helper_nearest_hero","guard_helper_farthest_from_hero"]:
		var giver := part("living_helper","follow_behind_hero",[guard])
		var quote := idea(giver,[child.duplicate(true)])
		var nearest: bool = guard=="guard_helper_nearest_hero"
		if nearest:
			giver.traits = ["destructible"]
			quote.then[0].actor_after.traits = ["destructible"]
			quote.then[0].actor_after.copies = 2
		var stamp := W.C.fingerprint(quote)
		await _new_visit(4)
		speaker.script_calls = [["weave",quote],["accept_adjustment",{"adjustment":1}],
			["illustrate",art(2,"quick")],R.offer(["reduced","reduced"])]
		await _submit("An escort and its charges")
		if not await _await_offer("approved recipient correction"): return false
		var card: Dictionary = s.current_offer()
		var feedback: Dictionary = speaker.rejected[0]
		var edit: Dictionary = feedback.proposed.only_change
		var cause := "SPLIT_DOSE" if nearest else "GUARD_COUNT"
		t.check(speaker.handled and speaker.requests==4 and speaker.valid_request and speaker.rejected.size()==1 and
			feedback.next_tools==["accept_adjustment","weave","decline"] and edit.part==(1 if nearest else 2) and
			feedback.proposed.actors[0].support==guard and W.C.fingerprint(quote)==stamp,
			"specific single correction without changing the submitted actors")
		t.check(card.report.adjusted_by==cause and Lines.change_note(cause)!="" and card.report.blocked>0 and
			card.spell.data.style.fit=="approximate" and "scale" in card.spell.data.style.omissions and
			card.quote.vitality==(24 if nearest else 16) and card.quote.barrier==(4 if nearest else 8) and
			card.report.action_check.unverified.is_empty(),"paid shield, recipients and disclosed cost "+str(card.report.action_check))
	var missing := idea(part("living_helper","stay_here",["guard_helper_nearest_hero"]))
	var denied := W.start(missing,"A",Compiler.blank(),{},0,{})
	t.check(not denied.ok and W.adjustment(missing,"A",Compiler.blank(),{},0,1,{},denied.feedback).is_empty(),
		"no silent addition of a missing recipient")
	await _new_visit(5)
	var short := idea(missing.first,[child])
	speaker.script_calls = [["weave",short],["accept_adjustment",{"adjustment":99}]]+example()
	await _submit("One active shape")
	if not await _await_offer("expired quote"): return false
	t.check(speaker.rejected[1].code=="STALE_ADJUSTMENT" and s.current_offer().quote.barrier==0 and
		not s.current_offer().report.has("adjusted_by"),"an invalid handle cannot commit the proposed helper")
	return true

func _preserve() -> bool:
	await _new_visit(W.C.MAX_DECISIONS)
	var steps := example()
	steps.insert(2,correction(1,part("shot","straight_at_enemy",["damage"]),2))
	steps.insert(3,["illustrate",art(1,"far",3)])
	speaker.script_calls = steps
	await _submit("A tiny dart must hurt and slow on the same hit")
	if not await _await_offer("keep the verified alternative"): return false
	t.check(speaker.handled and speaker.rejected.size()==1 and speaker.rejected[0].code=="KEPT_PROPOSAL" and
		speaker.rejected[0].next_tools==["offer","decline"] and s.current_offer().report.wish_check.unconfirmed.is_empty(),"lost property restores accepted handles "+str(speaker.shapes))
	await _new_visit(W.C.MAX_DECISIONS)
	steps = example()
	steps.insert(1,correction(1,steps[0][1].first))
	speaker.script_calls = steps
	await _submit("One little chilling dart")
	if not await _await_offer("unchanged amendment"): return false
	t.check(speaker.handled and speaker.rejected.size()==1 and speaker.rejected[0].code=="UNCHANGED" and
		speaker.rejected[0].next_tools==["illustrate","decline"],"a duplicate correction closes the correction path")
	return true

func _anchor_change() -> bool:
	# The requested carrier and victim selection survive. The first
	# drawing's pursuit and the new contact motion remain distinguishable.
	for remove in [false,true]:
		await _new_visit(W.C.MAX_DECISIONS)
		var initial := part("living_helper","chase_nearest_enemy",["damage","slow"])
		var changed := part("living_helper","stay_on_enemy",["slow"] if remove else ["damage","slow"])
		speaker.script_calls = [["weave",idea(initial)],["illustrate",art(1,"lasting")],correction(1,changed,2),
			["illustrate",art(1,"lasting",3)],R.offer(["met"],2 if remove else 4)]
		await _submit("A biting companion stays latched on the nearest foe and chills it")
		if not await _await_offer("change of anchor"): return false
		var report: Dictionary = s.current_offer().report
		t.check(speaker.handled and speaker.requests==5 and report.has("revised_anchor")!=remove,"amend motion only while retaining payment")
		if remove:
			t.check(speaker.rejected.size()==1 and speaker.rejected[0].code=="KEPT_PROPOSAL" and
				"homing" in report.wish_check.items[0].observed,"lost effect restores the travelling proposal")
		else:
			if not report.has("revised_anchor"): return false
			var measured: Dictionary = report.wish_check.items[0]
			t.check("homing" in report.original_check.items[0].missing and measured.state=="seen" and
				["nearest_hit","nearest_frame","attached_after_hit","travel","damage","slow"].all(func(k):return k in measured.observed),
				"follow the paid recipient while moving, no credit for a pursuit")
			t.check("motion" in s.current_offer().spell.data.style.omissions and "starts attached" in Lines.caution(report),
				"state the actual motion even if the decision calls it a perfect fit")
	return true

func _addition() -> bool:
	# One effect was missing from the first selection. The trial must
	# now demonstrate both, including the actor and its original motion.
	for support in [true,false]:
		await _new_visit(W.C.MAX_DECISIONS)
		var actor := "living_helper" if support else "shot"
		var travel := "follow_behind_hero" if support else "straight_at_enemy"
		var first := part(actor,travel,[] if support else ["damage"],{"last_word":2})
		var second := part(actor,travel,["heal_hero_if_inside"] if support else ["damage","slow"])
		var plan := idea(first,[],{"start":"automatic"})
		var profile := "lasting" if support else "far"
		speaker.script_calls = [["weave",plan],["illustrate",art(1,profile)],correction(1,second,2),
			["illustrate",art(1,profile,3)],R.offer(["met"],4)]
		await _submit("A companion trailing me restores health nearby" if support else "Flying shard that also chills on impact")
		if not await _await_offer("tested additive edit"): return false
		var report: Dictionary = s.current_offer().report
		var fact := "sanctuary" if support else "slow"
		t.check(speaker.handled and speaker.rejected.is_empty() and speaker.requests==5 and
			report.get("added_effect",{})=={"part":1,"requires":[fact]} and
			report.original_check.unconfirmed.is_empty() and report.wish_check.unconfirmed.is_empty() and
			fact not in report.original_check.items[0].observed and fact in report.wish_check.items[0].observed,
			"old contract plus a new paid observation on its original actor "+str(speaker.rejected))
		if not report.has("added_effect"): return false
		if support:
			var paid: Dictionary = speaker.last_feedback.get("one_trial",{}).get("paid_heal",{})
			t.check(paid.get("source_part")==1 and paid.get("recipient_part")=="hero" and paid.get("hp",0)>0 and
				paid.get("dwell_ticks",0)>=12 and paid.distance_px<=paid.radius_px,"name the patient and the measured dose")
		var changed: Dictionary = report.wish_check.duplicate(true)
		changed.items[0].part=2
		t.check(not Measure.added(report.added_effect,changed,report.action_check) and
			not Measure.added(report.added_effect,report.original_check,report.action_check) and
			not Measure.added(report.added_effect,report.wish_check,{"verified_parts":[]}),
			"a different actor, old observation or unproven action cannot satisfy an addition")
	return true

func _recover() -> bool:
	var passive := W.start(idea(part("living_helper","follow_behind_hero")),"test",Compiler.blank(),{},0,{})
	var error: Dictionary = W.compact("weave",passive.feedback).get("counteroffer",{}).get("original_failure",{})
	t.check(passive.ok and error.get("code")=="UNUSED_BODY" and error.has_all(["field","hint"]),"carry the original failure through substitution "+str(error))
	var exp := [{"effect":"damage","first_word":1,"last_word":0}]
	var chain := idea(part("shot","pause_on_each_foe_then_transfer"),[],{"avoid":exp})
	var result := W.start(chain,"protect this",Compiler.blank(),{},0,{})
	t.check(result.ok and result.plan.has("alternative") and result.reading.facts.exclusions[0].last_word==2 and
		result.plan.actions.first.motion=="pass_between_foes" and result.plan.actions.first.foes==["slow"],"priced, disclosed non-damaging relay alternative "+str(result.feedback.get("code","")))
	if not result.ok: return false
	await _new_visit(W.C.MAX_DECISIONS)
	speaker.script_calls = calls(chain,result.plan.profiles.front(),["reduced"])
	await _submit("No damage, pass it between them")
	if not await _await_offer("bounded substitute"): return false
	var card: Dictionary = s.current_offer()
	t.check(speaker.handled and s.repairs==0 and speaker.requests==3 and card.quote.damage==0 and
		card.spell.data.style.fit=="approximate" and not card.spell.data.style.omissions.is_empty(),"a fully checked offer explicitly preserves the prohibition and names its substitution")
	# A schema-valid mistaken first request may never erase an exclusion
	# when the author revises its shape or tries to add a harmful effect.
	await _new_visit(W.C.MAX_DECISIONS)
	var mistaken := idea(part("shot","circle_hero_clockwise",["slow"],{"traits":["counterclockwise"]}),[],{"avoid":exp})
	var repaired := idea(part("shot","straight_at_enemy",["slow"]))
	var instructions := calls(repaired)
	instructions.push_front(["weave",idea(part("shot","straight_at_enemy",["damage"]))])
	instructions.push_front(["weave",mistaken])
	speaker.script_calls = instructions
	await _submit("No damage, only slow the enemy down")
	if not await _await_offer("immutable bans"): return false
	t.check(speaker.handled and speaker.rejected.size()==2 and speaker.rejected[1].code=="FORBIDDEN_EFFECT" and s.current_offer().quote.damage==0,"rejected drafts retain exclusions without granting an effect")
	# A second identical invalid plan must leave this page. The detailed
	# editor still needs a real reading and complete graph before binding.
	await _new_visit(W.C.MAX_DECISIONS)
	var repeat := idea(part("shot","own_gesture",["carry_parent_attack"]))
	var terms := R.packet_for(R.read([R.clause("foe","slow")]))
	instructions = V.V.spinner()
	instructions[-1][1] = instructions.back()[1].merged({"comparison":["met"]})
	speaker.script_calls = [["weave",repeat],["weave",repeat],["read_wish",terms]]+instructions
	await _submit("I want slow energy across several connections")
	if not await _await_offer("repeated plan"): return false
	t.check(speaker.handled and s.repairs==2 and speaker.rejected.back().next_tools==["read_wish","decline"] and speaker.requests==6,"duplicate rejection routes to a different editor")
	return true

func _growing_site() -> bool:
	var first := part("shot","arc_to_aim",["slow"],{"traits":["smaller"]})
	var follow := part("swing","own_gesture",["slow"],{"traits":["larger","grow_as_it_flies"]})
	var pair := idea(first,[after("lands_on_ground",follow)],{"avoid":[{"first_word":1,"last_word":0,"effect":"damage"}]})
	var trial := W.start(pair,"Growth",Compiler.blank(),{},0,{})
	var info: Dictionary = trial.feedback.get("counteroffer",{})
	t.check(trial.ok and info.get("reason")=="PLANTED_GROWTH" and info.original_failure.code=="STREAK_SINGLE" and trial.plan.assigned==[1,2],"prefer a planted expansion over deleting the landing step "+str(info))
	if info.get("reason")!="PLANTED_GROWTH": return false
	var acts: Dictionary = trial.plan.actions
	t.check(acts.then[0].action.actor=="expanding_ring" and acts.then[0].action.motion=="stay_here" and acts.then[0].action.foes==["slow"] and
		"form_sweep" in trial.reading.facts.essential[1].observations and "distance_gain" in trial.reading.facts.essential[1].observations,"the original requirement and proposed weaker effect stay distinct")
	var unrelated := pair.duplicate(true)
	unrelated.then[0].when = "parent_born"
	var other := W.start(unrelated,"Conditional",Compiler.blank(),{},0,{})
	t.check(other.feedback.get("counteroffer",{}).get("reason")!="PLANTED_GROWTH","no invented landing")
	await _new_visit(W.C.MAX_DECISIONS)
	speaker.script_calls = calls(pair,trial.plan.profiles.front(),["met","met"])
	await _submit("An arcing shot that slows around its landing site with a growing swipe. No damage.")
	if not await _await_offer("planted growth counteroffer"): return false
	var card: Dictionary = s.current_offer()
	t.check(card.report.adjusted_by=="PLANTED_GROWTH" and card.spell.data.style.fit=="approximate" and card.quote.damage==0 and
		card.report.action_check.verified_parts.has(2) and card.report.wish_check.unconfirmed==[2] and
		Lines.change_note("PLANTED_GROWTH") in _labels(),"real landing and payment, unmet weapon shape disclosed "+str(card.report.action_check))
	return true

func _substitute() -> bool:
	# Two conflicting replacements cause one visible survivor. Its id
	# must be 1 when editing, even when it was originally actor 2.
	var seed := part("living_helper","circle_hero_counterclockwise")
	var child := part("living_helper","chase_nearest_enemy",["slow"],{"copies":2,"traits":["smaller"]})
	var bad := after("replace_parent_after_pause",child,"first")
	var ban := [{"effect":"damage","first_word":1,"last_word":2}]
	var chain := idea(seed,[bad,bad.duplicate(true)],{"start":"automatic","avoid":ban})
	var prayer_text := "Without harm, send scouts from a circling guide when its time runs out"
	var priced := W.start(chain,prayer_text,Compiler.blank(),{},0,{})
	t.check(priced.ok and priced.plan.assigned==[0,1,0] and priced.plan.editable.then.is_empty() and
		priced.plan.editable.first.copies==1 and priced.plan.editable.first.travel==child.travel,"one exact survivor with its original obligation")
	if not priced.ok: return false
	var stamp := W.C.fingerprint(priced.plan)
	var locked := {"avoid":priced.plan.avoid}
	for cause in ["expires_alive","parent_touches_foe"]:
		var append := correction(2,part("living_helper","chase_nearest_enemy",["slow"],{"traits":["smaller"]}),1,cause,"first")
		var changed := W.change(append[1],priced.plan,priced.reading,priced.draft,locked,1,{})
		t.check(changed.ok and changed.plan.actions.then.size()==1 and changed.plan.weave.then[0].when==cause and
			changed.plan.assigned==[0,1,0] and "unsupported_action" in changed.feedback.missing and changed.plan.avoid==["damage"],
			"append to displayed survivor, never revive invisible parts "+cause+" "+str(changed.feedback.get("code","")))
	var patch := {"drawing":1,"first":seed.duplicate(),"group":"together","then":[after("expires_alive",child,"first")]}
	for entry in W._part_list(patch):
		entry.erase("first_word")
		entry.erase("last_word")
	var wrong := patch.duplicate(true)
	wrong.then[0].when = "replace_parent_after_pause"
	var harmful := patch.duplicate(true)
	harmful.then[0].actor_after.enemy_effects = ["damage"]
	for edit in [harmful,wrong,patch.merged({"start":"hero_loses_health"}),patch.merged({"avoid":[]}),patch.merged({"drawing":7},true)]:
		var rejected := W.replace_parts(edit,priced.plan,priced.reading,priced.draft,locked,1,{})
		t.check(not rejected.ok and W.C.fingerprint(priced.plan)==stamp,"no hidden re-substitution, exclusion edit or stale handle")
	var repaired := W.replace_parts(patch,priced.plan,priced.reading,priced.draft,locked,1,{})
	t.check(repaired.ok and repaired.plan.assigned==[1,2,0] and not repaired.plan.has("alternative") and
		repaired.plan.actions.first.motion=="orbit_hero" and repaired.plan.actions.then[0].action.copies==2 and
		repaired.plan.avoid==["damage"] and W.C.fingerprint(priced.plan)==stamp,"restore the chain in one transaction "+str(repaired.feedback.get("code","")))
	if not repaired.ok: return false
	var check := W.replace_parts(patch,repaired.plan,priced.reading,repaired.draft,locked,2,{})
	t.check(not check.ok and check.feedback.code=="NO_SUBSTITUTE","ordinary drawings cannot reset their actor list")
	var profiles: Array = repaired.plan.profiles
	await _new_visit(W.C.MAX_DECISIONS)
	speaker.script_calls = [["weave",chain],["replace_parts",wrong],["replace_parts",patch],
		["illustrate",art(2,profiles.front(),2)],R.offer(["met","reduced","missing"],3)]
	await _submit(prayer_text)
	if not await _await_offer("rebuild reduced branch"): return false
	t.check(speaker.handled and speaker.rejected.size()==1 and speaker.rejected[0].code=="REPLACEMENT" and
		speaker.requests==5 and s.current_offer().quote.damage==0 and s.current_offer().spell.data.style.fit=="approximate",
		"bounded retry, immutable prohibitions, disclosed absent requirement and valid handle chain")
	return true

func _expert() -> bool:
	for grammar in ["graph","precision"]:
		await _new_visit(W.C.MAX_DECISIONS)
		var terms := R.packet_for(R.read([R.clause("foe","slow")]))
		var path := V.V.spinner() if grammar=="graph" else Scripted.precision(Scripted.F.mesh())
		path[-1][1] = path.back()[1].merged({"comparison":["met"]})
		speaker.script_calls = [["expert",{"editor":grammar}],["read_wish",terms]]+path
		await _submit("Slow enemies with a network of threads")
		if not await _await_offer("advanced "+grammar): return false
		t.check(speaker.handled and s.repairs==0 and speaker.largest_echo<65536 and speaker.valid_request,"advanced "+grammar+" survives direct entry")
	return true
