extends "res://tests/Audience.gd"
## Closed schema failures and one explicit accepted revision. All transport
## is synthetic. No submitted words are interpreted in the test runner.
const V := preload("res://tests/ActionFlow.gd")
const Samples := preload("res://tests/CompositionSamples.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const C := preload("res://scripts/spells/SpellContract.gd")

func _ideas() -> Dictionary:
	var emitter := V.act("area","wear_on_hero")
	var effect := V.act("area","stay_here",["slow"])
	var flying := V.act("projectile","fly")
	var locked := V.act("projectile","seek",["slow"],"nothing",{"toward":"only_struck_enemy"})
	return {
		"NO_FLIGHT":V.sketch(flying,[V.after("on_landing",effect)],{"avoid":["damage"]}),
		"NO_DAMAGE":V.sketch(emitter,[V.after("on_kill",effect)],{"avoid":["damage"]}),
		"UNUSED_BODY":V.sketch(emitter,[V.after("also_on_cast",effect)]),
		"RECLAIM_SITE":V.sketch(emitter,[V.after("on_pickup",effect)]),
		"PAIR_CENTER":V.sketch(V.act("area","wear_on_hero",["slow"],"nothing",{"toward":"two_enemies_together"})),
		"NO_TRIGGER_FOE":V.sketch(flying,[V.after("on_timeout",locked)]),
		"NEED_HITS":V.sketch(flying,[V.after("each_paid_hit",effect)]),
		"FIXED_GESTURE":V.sketch(V.act("thrust","fly",["slow"])),
		"TURN_CONFLICT":V.sketch(V.act("projectile","seek",["slow"],"nothing",{"toward":"down"})),
		"NO_PARENT":V.sketch(emitter,[V.after("also_on_cast",V.act("projectile","orbit_parent",["slow"]))])
	}

func _pricing() -> void:
	var examples := _ideas()
	for key in examples:
		var original: Dictionary = examples[key]
		var blank := Compiler.blank()
		var before := C.fingerprint([original,blank])
		var first := D.edit(blank,{},0,"sketch_action",original,{})
		t.check(not first.ok and first.feedback.get("code")==key,key+" distinct invalid dependency "+str(first.feedback.get("code")))
		if first.ok: continue
		var choice := D.adjustment(blank,{},0,7,original,first.feedback,{})
		t.check(not choice.is_empty(),key+" suggests a priced change "+str(first.feedback))
		if choice.is_empty(): continue
		var saved: Dictionary = choice.staged
		t.check(C.fingerprint([original,blank])==before and saved.plan.avoid==original.avoid and
			not choice.public_info.changes.is_empty() and choice.public_info.limitation in saved.plan.actions.cannot_do and
			saved.draft.bodies.is_empty() and saved.draft.rules.is_empty(),key+" no premature commit, no hidden replacement")
		for price in saved.plan.profiles:
			var compiled := D.edit(saved.draft,saved.plan,1,"compose_action",V.selection(price,original.then.size()),{})
			t.check(compiled.ok and D.Evidence.difference(compiled.draft,saved.plan).conflicts.is_empty(),key+" complete legal option "+price)
			if not compiled.ok: continue
			var quoted := Compiler.price_preview(compiled.draft)
			t.check(not quoted.has("spell") and quoted.bounds==compiled.review.data.bounds and
				compiled.draft.cast.cooldown==saved.feedback.profiles[price].recharge_ticks,
				"preview is nonplayable and agrees with full independent pricing")
	var bad: Dictionary = examples.NO_FLIGHT.duplicate(true)
	bad.first.foes = ["hurt"]
	t.check(D.adjustment(Compiler.blank(),{},0,7,bad,{"code":"NO_FLIGHT","field":"reactions[0].when"},{}).is_empty(),
		"a repaired arc still cannot violate the damage exclusion")
	bad.erase("avoid")
	t.check(D.adjustment(Compiler.blank(),{},0,7,bad,{"code":"NO_FLIGHT"},{}).is_empty(),"no guesses on malformed inputs")

func _accept() -> bool:
	await _new_visit(4)
	speaker.script_calls = [["sketch_action",_ideas().NO_FLIGHT],["accept_adjustment",{"adjustment":1}],
		["compose_action",V.selection("far",1)],["offer",Samples.offer()]]
	await _submit("Offline change and landing check")
	if not await _await_offer("reviewed correction"): return false
	var offer: Dictionary = s.current_offer()
	t.check(speaker.rejected.size()==1 and speaker.rejected.front().proposed.adjustment==1 and
		speaker.rejected.front().next_tools==["accept_adjustment","sketch_action","decline"] and speaker.handled and
		speaker.requests==4 and not speaker.capabilities().verified,"a single local correction with correlated model decisions")
	t.check(offer.report.adjusted_by=="NO_FLIGHT" and "motion" in offer.spell.data.style.omissions and
		Lines.change_note("NO_FLIGHT") in _labels() and offer.report.action_check.unverified.is_empty(),
		"changed flight visible to the player and land-then-payoff confirmed")
	surface.find_child("Bind",true,false).pressed.emit()
	if not book.settled: return false
	surface.find_child("Skip",true,false).pressed.emit()
	shop.continue_btn.pressed.emit()
	await _frame()
	return game.game_state=="fight"

func _discard() -> bool:
	await _new_visit(6)
	var harm := V.sketch(V.act("area","wear_on_hero",["hurt"]))
	var safe := V.sketch(V.act("area","wear_on_hero",["slow"]))
	speaker.script_calls = [["sketch_action",_ideas().NO_FLIGHT],["accept_adjustment",{"adjustment":9}],
		["sketch_action",harm]]+V.calls(safe)
	await _submit("Offline expiry and safety check")
	if not await _await_offer("replacement sketch"): return false
	var codes: Array = speaker.rejected.map(func(r):return r.code)
	t.check(codes==["NO_FLIGHT","STALE_ADJUSTMENT","FORBIDDEN_EFFECT"] and speaker.handled,
		"stale handle cannot accept or make an exclusion disappear "+str(codes))
	var card: Dictionary = s.current_offer()
	t.check(not card.report.has("adjusted_by") and card.spell.data.effective.bodies.size()==1 and
		not D.Evidence.features(card.spell.data.effective).has("damage"),"new sketch never inherits uncommitted parts")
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
	_pricing()
	if not await _accept(): return false
	return await _discard()
