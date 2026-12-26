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
