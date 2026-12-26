extends "res://tests/Audience.gd"
## Verify the same player-facing controls that deliver accepted model decisions.
## Synthetic test conversations are excluded from release builds.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const E := preload("res://tests/Edits.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const C := preload("res://scripts/spells/SpellContract.gd")

func _restriction() -> bool:
	await _new_visit(0)
	var first := V.sketch()
	first.essentials = ["slow"]
	first.avoid = ["damage"]
	speaker.script_calls = [["sketch",first],["ask",{"axis":"target"}]]
	await _submit("A moving circle that slows enemies. Never hurt them.")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.axis=="target","first sketch saves an explicit exclusion")
	var harmful := V.piece("field","follow_owner",V.touch(1,["damage"]),{"aim":"radial"})
	var slow := V.piece("field","follow_owner",V.touch(1,["slow"]),{"aim":"radial"})
	speaker.script_calls = [["compose",V.behavior(harmful)],["sketch",V.sketch("invoke","crescent")],
		["compose",V.behavior(harmful,[],[],2)],["compose",V.behavior(slow,[],[],2)],["offer",V.offer(3)]]
	await _submit("Around me")
	if not await _await_offer("repair after redraw"): return false
	t.check(speaker.context.requirements=={"avoid":["damage"],"essentials":["slow"]} and
		speaker.rejected.map(func(r):return r.code)==["FORBIDDEN_EFFECT","FORBIDDEN_EFFECT"],
		"same exclusion enforced before and after new art")
	t.check(s.current_offer().report.damage==0 and s.current_offer().report.slow>0,
		"the accepted offer includes measured slowing with no damage")
	surface.find_child("Bind",true,false).pressed.emit()
	if not book.settled: return false
	surface.find_child("Skip",true,false).pressed.emit()
	var a := A.new(t)
	a.wm.set_physics_process(false)
	shop.continue_btn.pressed.emit()
	if game.game_state!="fight": return false
	a.rt = a.wm.magic
	a.wm.deadlines.clear()
	game.player_weapons.clear()
	main.player._sync_stats()
	var foe = a.unit(1,Vector2(45,0))
	for tick in 8: await a.step()
	t.check(a.ticks("slow").size()>0 and foe.slow_factor<1 and foe.hp==100 and a.rt.stats.damage==0,
		"the actual keyboard cast slows an arena enemy and preserves all HP")
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	await _key(KEY_F4)
	prayer.modes.reshape.pressed.emit()
	speaker.script_calls = [["sketch",V.sketch()],["compose",V.behavior(harmful,[],[],1)],["ask",{"axis":"appearance"}]]
	await _submit("Change its shape")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.offers.is_empty() and speaker.rejected.back().code=="FORBIDDEN_EFFECT" and
		speaker.context.requirements.avoid==["damage"],"reshaping keeps constraints on the bound design")
	prayer.modes.new.pressed.emit()
	speaker.script_calls = V.frost()
	speaker.script_calls[1][1].drawing = 2
	speaker.script_calls[2][1].proposal = 3
	await _submit("A new ice dart")
	if not await _await_offer("explicit new wish"): return false
	t.check(not speaker.context.has("requirements") and speaker.context.latest=="" and
		s.current_offer().report.damage>0,"new resets the exclusion and old text")
	return true

func _negotiation() -> bool:
	await _new_visit(0)
	var start := "A hovering crystal that drives intruders into another world"
	var reply := "Keep the crystal and slow them"
	speaker.script_calls = [["decline",{"reason":"unsupported"}]]
	await _submit(start)
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.axis=="trade" and Lines.question("trade") in _labels(),
		"the deity invites a bounded alternative for a benign limitation")
	speaker.script_calls = [["ask",{"axis":"trade"}]]+V.frost()
	await _submit(reply)
	if not await _await_offer("trade on a smaller effect"): return false
	t.check(speaker.context.wish==start and speaker.context.latest==reply and speaker.context.answered_axes==["trade"] and
		speaker.rejected.back().code=="ANSWERED_AXIS","trade carries the wish and the answer exactly once")
	var ask: Array = D.tools(["ask"],[],0,1,["target","trade"])[0].parameters.properties.axis.enum
	t.check(not ask.has("trade") and not ask.has("target") and ask.has("timing") and
		C.schema("ask").properties.axis.enum.has("trade"),"wire advertises only open questions without mutating the contract")
	await _new_visit(0)
	speaker.script_calls = [["ask",{"axis":"target"}]]
	await _submit("A bow")
	await Scripted.until(t,s,Session.WAIT)
	speaker.script_calls = []
	for i in C.MAX_DECISIONS: speaker.script_calls.append(["ask",{"axis":"target","extra":i}])
	await _submit("Nearest")
	await Scripted.until(t,s,Session.WAIT)
	t.check(speaker.requests==C.MAX_DECISIONS and s.phase=="failed" and s.turn_limit==C.MAX_DECISIONS-1 and
		not s.submit("Retry") and s.notice=="ALLOWANCE" and speaker.requests==C.MAX_DECISIONS,
		"all clarifications share one cap, including distinct failures")
	await _new_visit(0)
	speaker.script_calls = [["ask",{"axis":"target"}]]
	await _submit("A bow")
	await Scripted.until(t,s,Session.WAIT)
	speaker.script_calls = []
	for i in C.MAX_DECISIONS: speaker.script_calls.append(["ask",{"axis":"target"}])
	await _submit("Nearest")
	await Scripted.until(t,s,Session.WAIT)
	t.check(speaker.requests==3 and s.calls_left()==17 and s.notice=="NO_PROGRESS" and s.cause=="REPEATED_REJECTION" and
		"17 calls left" in prayer.status.text,"an identical invalid choice stops with 17 calls unspent "+str([speaker.requests,s.notice,prayer.status.text]))
	await _new_visit(0)
	speaker.script_calls = [["decline",{"reason":"scope"}]]
	await _submit("Out of scope example")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.initial=="" and s.latest=="" and s._last_input=="" and s._resume.is_empty() and
		not str(prayer._messages).contains("Out of scope"),"discard refused content from transcript and next request")
	speaker.script_calls = [["ask",{"axis":"target"}]]
	await _submit("New idea")
	await Scripted.until(t,s,Session.WAIT)
	t.check(speaker.context.wish=="New idea" and not str(speaker.context).contains("Out of scope"),
		"nothing carries over from a scope refusal")
	return true

func _repair() -> bool:
	await _new_visit(0)
	var calls := V.frost()
	calls[0][1].essentials = ["homing","slow"]
	calls[2][1].omissions = ["scale"]
	speaker.script_calls = calls
	await _submit("A giant chasing dart that slows")
	if not await _await_offer("two limitations"): return false
	var style: Dictionary = s.current_offer().spell.data.style
	t.check(style.omissions.has("motion") and style.omissions.has("scale"),"inferred and explicit omissions coexist")
	speaker.script_calls = [E.adjust(2,[E.set_field(1,"palette","amber")]),["offer",V.offer(4)]]
	await _submit("Make it gold")
	if not await _await_offer("cosmetic repair"): return false
	t.check(s.current_offer().spell.data.style.omissions==style.omissions,"cosmetic edit retains unresolved omissions")
	speaker.script_calls = [E.adjust(4,[E.set_field(1,"path","homing")]),["offer",V.offer(6)]]
	await _submit("Make it chase after all")
	if not await _await_offer("motion repair"): return false
	var old = s.current_offer().spell
	t.check(old.data.style.omissions==["scale"] and s.current_offer().report.missing.is_empty(),
		"repair removes exactly the recovered motion omission")
	speaker.script_calls = [E.adjust(6,[E.set_field(1,"aim","strongest")]),["offer",V.offer(8)]]
	await _submit("Aim for the strongest instead")
	if not await _await_offer("new launch target"): return false
	for language in ["ru","en"]:
		Ui.language = language
		var text := Lines.differences(s.current_offer().spell.data,old,false)
		t.check(text.contains(Lines.term("nearest")) and text.contains(Lines.term("strongest")),
			"counteroffer names both actual targeting policies in "+language)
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
	if not await _restriction() or not await _negotiation() or not await _repair(): return false
	shop.continue_btn.pressed.emit()
	await _frame()
	return game.game_state=="fight"
