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
	return {"first_word":1,"last_word":0,"actor":actor,"travel":travel,"effects":effects,
		"only_when":"always","copies":1,"traits":[]}.merged(opts,true)

static func after(when: String, what: Dictionary, parent := "previous") -> Dictionary:
	return {"parent":parent,"when":when,"actor_after":what}

static func idea(first: Dictionary, then := [], opts := {}) -> Dictionary:
	return {"start":"press_to_cast","first":first,"then":then,"group":"together","avoid":[],"missing":[],"core":"diamond"}.merged(opts,true)

static func art(count: int, profile := "far", drawing := 1) -> Dictionary:
	var image: Dictionary = V.sketch({}).figure
	image.erase("silhouette")
	image.emphasis = "free"
	var paint := V.selection(profile,count-1,drawing)
	paint.erase("flourishes")
	paint.signals = []
	for i in count: paint.signals.append({"pattern":"none","when":"effect","anchor":"actor"})
	return paint.merged({"appearance":image})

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
	if not await _checked(): return false
	if not await _preserve(): return false
	if not await _recover(): return false
	if not await _expert(): return false
	return await _fight()

static func correction(index: int, replacement: Dictionary, drawing := 1, when := "parent_hits", parent := "previous") -> Array:
	replacement = replacement.duplicate(true)
	replacement.erase("first_word")
	replacement.erase("last_word")
	return ["change_part",{"drawing":drawing,"part":index,"replacement":replacement,"when":when,"parent":parent}]

func _protocol() -> void:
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
	t.check(not first.ok and first.feedback.code=="NO_PARENT","no free attacks")
	var opposite := W.start(idea(part("shot","circle_hero_clockwise",["damage"],{"traits":["counterclockwise"]})),source,Compiler.blank(),{},0,{})
	t.check(not opposite.ok and opposite.feedback.code=="WINDING","do not quietly invert direction")
	var illegal := W.start(idea(part("living_helper","stay_here",["damage"]),[after("parent_hits",part("shot","straight_at_enemy",["carry_parent_attack"]))]),source,Compiler.blank(),{},0,{})
	t.check(not illegal.ok and illegal.feedback.code=="EMITTER","an emitter with its attack removed cannot trigger on payment")
	t.check(W.C.fingerprint(initial)==prior and state.reading.facts.is_read_only() and state.reading.facts.essential.front().request.is_read_only(),"caller unchanged and accepted reading immutable")
	var raw := Wire.request({"context":{},"history":[],"word_count":6,"design":true},["weave","expert","decline"])
	t.check(raw.tools.map(func(tool):return tool.name)==["weave","expert","decline"] and raw.tools.front().parameters["$defs"].part.properties.travel.enum==W.PATH.keys(),"single call chooses actor, frame and payoff under strict schema")
	var no := W.D.Evidence.AVOID
	var limited := W.schema("weave",{"avoid":no},true)
	var variants: Dictionary = limited["$defs"].part.properties
	var replacement := W.schema("change_part",{"avoid":no,"parts":2,"handle":1},true)
	var allowed: Array = variants.effects.items.enum
	for e in ["damage","electric_hit","temporarily_recruit","poison","set_alight","drain_on_return","heal_hero","heal_hero_if_inside","dash","evade","swap_hero_with_foe","carry_then_release","throw_randomly"]:
		t.check(e not in allowed and e in raw.tools.front().parameters["$defs"].part.properties.effects.items.enum,"direct exclusion "+e)
	t.check("living_helper" not in variants.actor.enum and "automatic" not in limited.properties.start.enum and
		"random_one_each_cast" not in limited.properties.group.enum and "half_chance_per_hit" not in limited.properties.then.items.properties.when.enum,
		"exclude actors and activation rules on the same visit")
	t.check(allowed==replacement.properties.replacement.properties.effects.items.enum and "push_along_path" in allowed and
		"absorb_hits" in allowed and "copy_parent_attack" in allowed,"same filtered grammar with non-damage and delegation intact")
	var actual: Dictionary = W.A.step_schema().properties
	for k in W.GATES: t.check(k in actual.only_when.enum,"gate exposed "+k)
	for k in W.CAUSE.values(): t.check(k in W.A.WHEN and (k=="on_block" or k in W.D.Proof.SOURCES),"event accounted for "+k)
	for k in W.IMPACT.values(): t.check(k in W.A.CONTACTS,"effect accounted for "+k)
	for k in W.BENEFIT.values(): t.check(k in W.A.HERO,"hero benefit accounted for "+k)
	for k in W.PATH.values():
		t.check(k[0] in actual.motion.enum and (k.size()<2 or k[1] in actual.toward.enum) and (k.size()<3 or k[2] in W.A.TRAITS),"every path lowers to legal typed fields "+str(k))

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

func _recover() -> bool:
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
	var mistaken := idea(part("shot","straight_at_enemy",["copy_parent_attack"]),[],{"avoid":exp})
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
