extends RefCounted

const Session := preload("res://scripts/prayer/PrayerSession.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Book := preload("res://scripts/spells/Grimoire.gd")
const Scripted := preload("res://tests/ScriptedTransport.gd")
const Weaving := preload("res://tests/Weaving.gd")

func run(t: SceneTree) -> bool:
	var observed := {"state":"seen","missing":[]}
	var unobserved := {"state":"unseen","missing":["nearest_hit"]}
	var reversed := {"state":"unseen","missing":["reversed_direction"]}
	var unassigned := {"state":"unassigned","missing":["unassigned"]}
	var unavailable := {"state":"unavailable","missing":["effect"]}
	t.check(Session._comparison_is_uncertain(observed,"not_testable"),
		"observed native clause with uncertain comparison is not a mechanical omission")
	t.check(Session._comparison_is_uncertain(unobserved,"not_testable"),
		"untested native evidence is uncertainty")
	t.check(not Session._comparison_is_uncertain(reversed,"not_testable"),
		"observed reverse-direction mismatch remains a caveat")
	t.check(not Session._comparison_is_uncertain(unassigned,"not_testable") and
		not Session._comparison_is_uncertain(unavailable,"not_testable"),
		"genuinely missing or unavailable mechanics remain caveats")
	t.check(not Session._comparison_is_uncertain(observed,"met"),
		"confirmed comparison stays confirmed")
	t.check(not Session._comparison_is_uncertain(observed,"changed"),
		"explicitly changed comparison is preserved")
	var only_uncertainty := Session._display_omissions([],["victim_only","delay"],[0,1],false)
	t.check(only_uncertainty.is_empty(),"uncertain categories do not populate visible omissions")
	var mixed := Session._display_omissions(["motion"],["victim_only","delay","victim_only"],[0,1],false)
	t.check(mixed==["motion","target"],"declared changes and independently supported matching categories survive")
	var campaign := Session._display_omissions([],["delay","timing","target"],[0],true)
	t.check(campaign==["timing","target"],"campaign restrictions are preserved")
	var spell := {"style":{"fit":"approximate","omissions":["target","timing"]}}
	t.check(Lines.omission(spell,only_uncertainty)=="" and Lines.omission(spell)!="",
		"live banner uses the display projection without rewriting the signed legacy value")
	var tradeoff := {"acted":true,"state":"seen","judgment":"not_testable","missing":[]}
	t.check(Lines.caution({"tradeoffs":[tradeoff]})!="","uncertain comparison stays visible as a warning")
	t.check(Lines.omission({"style":{"fit":"direct","omissions":[]}},[])=="",
		"fully confirmed direct Offer has no omission banner")
	return await _issued_offer(t)

func _issued_offer(t: SceneTree) -> bool:
	var book := Book.new()
	book.reset(17,18028)
	book.enter(1)
	var adapter := Scripted.new()
	adapter.script_calls = Weaving.example()
	adapter.script_calls[2][1].comparison = ["not_testable"]
	var session := Session.new()
	t.root.add_child(session)
	session.configure(adapter)
	session.enter(book,1,"en")
	session.enable(true)
	t.check(session.submit("A small dart that damages and chills the creature it hits."),
		"submit an actual typed Offer fixture through the session")
	await Scripted.until(t,session,["composing","checking"],45)
	t.check(session.showing_offer() and adapter.valid_request and adapter.requests==3,
		"canonical Weave, Illustrate and Offer calls succeed")
	if session.showing_offer():
		var offer := session.current_offer()
		t.check(offer.report.wish_check.items[0].state=="seen" and offer.comparison_uncertain,
			"actual measured effect and uncertain comparison remain separate")
		t.check(not offer.spell.data.style.omissions.is_empty() and offer.display_omissions.is_empty(),
			"legacy receipt retains categories while the Offer projects only real omissions")
		t.check(Lines.omission(offer.spell.data,offer.display_omissions).is_empty() and
			Lines.caution(offer.report)!="","issued Offer renders uncertainty without declaring a loss")
	session.queue_free()
	await t.process_frame
	return true
