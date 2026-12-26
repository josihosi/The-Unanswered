extends "res://tests/Audience.gd"
## Scripted decisions at the network boundary. Edit an actual, issued card.
const W := preload("res://tests/Weaving.gd")
const R := preload("res://tests/WishFlow.gd")
const E := preload("res://tests/Edits.gd")

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	for kind in ["addition","regroup","relation","attachment"]:
		if not await _edit(kind): return false
	if not await _exclusion(): return false
	if not await _precision(): return false
	await _orphan()
	return true

func _sequence(kind: String) -> Array:
	var first := W.part("shot","straight_at_enemy",["damage"],{"last_word":2})
	var second := W.part("shot","straight_at_enemy",["slow"])
	var plan := W.idea(first,[],{"start":"automatic"})
	match kind:
		"regroup":
			plan.then = [W.after("parent_born",second),W.after("parent_born",W.part("shot","straight_at_enemy",["poison"]))]
			plan.start = "press_to_cast"
			return [["weave",plan],["change_group",{"drawing":1,"group":"alternate_on_successive_casts"}],
				["illustrate",W.art(3,"far",2)],R.offer(["met","met","met"],3)]
		"relation":
			plan.first = W.part("shot","chase_nearest_enemy",["damage"],{"traits":["smaller"]})
			plan.then = [W.after("parent_born",W.part("shot","chase_nearest_enemy",["carry_parent_attack"],{"traits":["smaller"]}))]
			return [["weave",plan],["change_link",{"drawing":1,"child":2,"source_travel":"stay_here","child_travel":"keep",
				"when":"replace_parent_after_pause","parent_attack":"keep"}],["illustrate",W.art(2,"far",2)],R.offer(["met","met"],3)]
		"attachment":
			plan = W.idea(W.part("living_helper","chase_nearest_enemy",["damage","slow"]))
			return [["weave",plan],["illustrate",W.art(1,"lasting")],W.correction(1,W.part("living_helper","stay_on_enemy",["damage","slow"]),2),
				["illustrate",W.art(1,"lasting",3)],R.offer(["met"],4)]
	return [["weave",plan],["illustrate",W.art(1)],W.correction(1,W.part("shot","straight_at_enemy",["damage","slow"]),2),
		["illustrate",W.art(1,"far",3)],R.offer(["met"],4)]

func _edit(kind: String) -> bool:
	print("EDIT ",kind)
	await _new_visit(20)
	speaker.script_calls = _sequence(kind)
	await _submit("A bright helper with a second action")
	if not await _await_offer("first "+kind): return false
	var old: Dictionary = s.current_offer()
	var original: Dictionary = s._offer_plans[s.selected]
	var handle: int = original.handle
	t.check(original.has("addition" if kind=="attachment" else kind),"precondition "+kind)
	if kind in ["attachment","regroup"]:
		t.check(s.bind(false) and s.skip(),"settle before editing")
		shop.continue_btn.pressed.emit()
		await _frame()
		main._on_wave_ended()
		await _frame()
		surface = prayer.audience
		await _key(KEY_F4)
		prayer._menu.pressed.emit()
		prayer.modes.reshape.pressed.emit()
		t.check(s.mode=="reshape" and book.identity()==old.spell.data.id,"reshape equipped")
	var terms := [R.clause("foe","take_damage")]
	if kind!="regroup": terms.append(R.clause("creation","appearance_only"))
	var comparisons := terms.map(func(_term):return "met")
	speaker.script_calls = [["read_wish",R.packet_for(R.read(terms))],E.adjust(handle,[E.set_field(1,"palette","violet")]),
		R.offer(comparisons,s.revision+1)]
	await _submit("Only recolor it violet")
	if not await _await_offer("followup "+kind): return false
	var revised: Dictionary = s.current_offer()
	var saved: Dictionary = s._offer_plans[s.selected]
	t.check(old.id!=revised.id and old.spell.data.mechanics==revised.spell.data.mechanics and
		revised.spell.data.art[0].palette=="violet","art revision stays mechanical equivalent "+kind)
	t.check(not ["addition","relation","regroup"].any(func(k):return saved.has(k)) and
		saved.assigned.size()==terms.size() and revised.report.wish_check.items.size()==terms.size() and
		not revised.report.has("original_check"),"new clause map replaces temporary correction evidence "+kind)
	t.check(s._ticket.is_empty() and s.decisions==3 and speaker.rejected.is_empty(),"no extra repair or orphan")
	return true

func _orphan() -> void:
	await _new_visit(4)
	s._reading = {"facts":{"essential":[{}]}}
	t.check(not s._consistent_edit({"addition":{"part":1,"tests":s._reading.facts},"actions":{}}),
		"orphaned amendment with no part map is never issued")
	s.phase = "checking"
	s._process(0.0)
	t.check(s.phase=="failed" and s.notice=="STALE" and speaker.requests==0,"orphaned check exits without billing")

func _exclusion() -> bool:
	await _new_visit(0)
	speaker.script_calls = W.calls(W.idea(W.part("shot","straight_at_enemy",["slow"])))
	await _submit("A slowing dart")
	if not await _await_offer("original slow"): return false
	var ban := R.packet_for(R.read([R.clause("foe","slow")],["damage"]))
	speaker.script_calls = [["read_wish",ban],E.adjust(2,[E.set_field(1,"palette","violet")]),R.offer(["met"],4)]
	await _submit("Without damage, now make it violet")
	if not await _await_offer("accept new exclusion"): return false
	t.check(s.current_offer().report.excluded==["damage"] and s._offer_plans[s.selected].avoid==["damage"],
		"the issued design owns its effective exclusions")
	t.check(s.select(0) and s._requirements.avoid.is_empty() and s.select(1) and s._requirements.avoid==["damage"],
		"earlier and latest card own independent constraints")
	var sealed: String = s.current_offer().id
	speaker.delayed = true
	speaker.script_calls = [["read_wish",ban]]
	await _submit("An interrupted change")
	await _key(KEY_ESCAPE)
	speaker.replay()
	speaker.delayed = false
	t.check(s.phase=="offered" and s.current_offer().id==sealed and s._offer_plans[s.selected].avoid==["damage"],
		"cancellation cannot modify the previous design")
	var read := R.packet_for(R.read([R.clause("foe","slow")]))
	var conflict := E.set_field(1,"effects",["slow","damage"])
	var legal := E.set_field(1,"speed","slow")
	speaker.script_calls = [["read_wish",read],E.adjust(4,[legal,conflict]),E.adjust(4,[legal]),R.offer(["met"],6)]
	await _submit("Keep it but slow its travel")
	if not await _await_offer("revise without breaking ban"): return false
	var card: Dictionary = s.current_offer()
	t.check(speaker.rejected.back().code=="FORBIDDEN_EFFECT" and card.quote.damage==0 and card.report.slow>0
		and card.spell.data.effective.bodies[0].path.speed==210,"only harmless speed change reaches the offer")
	t.check(s.bind(false) and s.skip() and book.design.avoid==["damage"],"carry into equipment")
	shop.continue_btn.pressed.emit()
	await _frame()
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	await _key(KEY_F4)
	prayer.modes.reshape.pressed.emit()
	speaker.script_calls = [["read_wish",read],E.adjust(6,[conflict]),E.adjust(6,[E.set_field(1,"palette","jade")]),R.offer(["met"],1)]
	await _submit("Make this green")
	if not await _await_offer("reshape without breaking ban"): return false
	t.check(speaker.rejected.size()==2 and speaker.rejected.back().code=="FORBIDDEN_EFFECT" and
		s.current_offer().quote.damage==0 and s._offer_plans[s.selected].avoid==["damage"],"new visit checks the same ban")
	s.pick_mode("new")
	t.check(s._requirements.is_empty() and s.initial=="" and s.latest=="","only a new wish starts fresh")
	return true

func _precision() -> bool:
	await _new_visit(0)
	for page in ["define_payloads","replace_node","define_bodies","copy_ability","add_rules","set_cast","precision_cast"]:
		var allowed := W.Wire.request({"context":{},"history":[],"avoid":["damage","heal","companion","automatic"]},[page])
		var shape := JSON.stringify(allowed.tools[0].parameters)
		t.check(not shape.contains('"damage"') and not shape.contains('"burn"') and not shape.contains('"heal"') and
			not shape.contains('"actor"') and not shape.contains('"auto"'),"precision restriction "+page)
	var unconstrained := W.Wire.request({"context":{},"history":[]},["define_payloads"])
	t.check(JSON.stringify(unconstrained.tools[0].parameters).contains('"damage"'),"wire cache unchanged")
	var safe := F.packet([{"kind":"slow","amount":30,"duration":60}])
	var d := F.definition([F.SHOT],[safe],[F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])])
	var terms := R.packet_for(R.read([R.clause("foe","slow")],["damage"]))
	var steps := Scripted.precision(d)
	steps[-1][1] = steps[-1][1].merged({"comparison":["met"]})
	speaker.script_calls = [["read_wish",terms],["advanced_tools",{"editor":"precision"}]]+steps
	await _submit("Without damage, slow them")
	if not await _await_offer("precision with restriction"): return false
	var trigger: Dictionary = d.cast.merged({"cooldown":270},true)
	var stricter := R.packet_for(R.read([R.clause("foe","slow")]))
	speaker.script_calls = [["read_wish",stricter],["set_cast",trigger],steps.back()]
	await _submit("Same, a little faster")
	if not await _await_offer("precision counter remains precision"): return false
	t.check(s.current_offer().quote.damage==0 and s.current_offer().report.excluded==["damage"] and
		s.current_offer().spell.data.cooldown==270,"no compact editor injected into a precision edit")
	return true
