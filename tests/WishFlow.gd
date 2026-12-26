extends "res://tests/Audience.gd"
## Structured, non-provider decisions. Includes adversarial self-assessments.
const V := preload("res://tests/ActionFlow.gd")
const Reading := preload("res://scripts/spells/WishTerms.gd")
const Measure := preload("res://scripts/spells/WishMeasure.gd")
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const A := preload("res://tests/ArenaCase.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")

static func clause(subject: String, action: String, reference := "any", when := "any", extent := "any", start := 1, end := 0) -> Dictionary:
	return {"first_word":start,"last_word":end,"subject":subject,"action":action,"reference":reference,"when":when,"extent":extent}

static func read(terms: Array, avoid := [], outline := "free") -> Dictionary:
	return {"essential":terms,"avoid":avoid,"outline":outline}

# Fixtures also exercise the real, strict event format on the wire.
static func packet_for(terms: Dictionary) -> Dictionary:
	var packet: Dictionary = terms.duplicate(true)
	packet.avoid = packet.avoid.map(func(k):return {"effect":k,"first_word":1,"last_word":1} if k is String else k)
	for term in packet.essential:
		term.via = term.get("via","any")
		term.event = Reading.EVENTS.find_key(term.subject+"."+term.action)
		term.erase("subject")
		term.erase("action")
	return packet

static func offer(comparison: Array, id := 2) -> Array:
	return ["offer",V.V.offer(id).merged({"comparison":comparison})]

static func flow(terms: Dictionary, idea: Dictionary, judgments: Array, profile := "lasting",assigned := []) -> Array:
	var indexes: Array = assigned if not assigned.is_empty() else terms.essential.map(func(_c):return 1)
	return [["read_wish",packet_for(terms)],["sketch_action",idea.merged({"bind_parts":indexes})],["compose_action",V.selection(profile,idea.then.size())],offer(judgments)]

func _language() -> void:
	var source := "Rise\tup,  then свет becomes quiet!"
	var first := clause("creation","move","up","any","any",1,2)
	var second := clause("offspring","appear","any","after_previous","any",4)
	var terms := read([first,second])
	var original := Reading.accept(packet_for(terms),source)
	t.check(original.get("quotes",[])==["Rise up,","свет becomes quiet!"],"spans preserve player words and punctuation")
	t.check(original.facts.is_read_only() and original.facts.essential[1].is_read_only(),"immutable reading")
	first.first_word = 5
	t.check(Reading.accept(packet_for(terms),source).get("code")=="CITATION" and original.facts.essential[0].first_word==1,"invalid range cannot modify earlier facts")
	first.first_word = 1
	for invalid in [read([]),read([first.merged({"subject":"method"},true)]),terms.merged({"label":"injected"}),read([first.merged({"last_word":9},true)])]:
		t.check(Reading.accept(packet_for(invalid),source).has("code"),"only exact spans and closed terms")
	var packet := {"context":{"indexed_words":Reading.numbered(source)},"design":true,"word_count":6,"history":[]}
	var native := Wire.request(packet,["read_wish","decline"])
	t.check(native.tools.size()==2 and native.tools[0].parameters.properties.essential.items.properties.first_word.maximum==6 and native.tools[0].strict,"indexed reading before design choices")
	t.check(native.tools[0].parameters.properties.essential.items.properties.has("event") and not native.tools[0].parameters.properties.essential.items.properties.has("subject"),"illegal subject and verb products are absent")
	for need in [clause("creation","appear","any","any","random"),clause("foe","poison"),clause("player","evade")]:
		var exclusion: String = "random" if need.extent=="random" else "damage" if need.subject=="foe" else "movement"
		t.check(Reading.accept(packet_for(read([need],[exclusion])),source).get("code")=="OPPOSITE","positive and negative commitments conflict "+exclusion)
	t.check(Reading.accept(packet_for(read([clause("creation","fly","any","after_previous")])),source).get("code")=="NO_PREVIOUS","ordering requires a predecessor")
	var exclusion := {"effect":"damage","first_word":3,"last_word":4}
	var neg := packet_for(read([clause("foe","slow")],[exclusion]))
	var restricted := Reading.accept(neg,"Slow them without damage")
	t.check(restricted.facts.avoid==["damage"] and restricted.facts.exclusions==[exclusion] and restricted.facts.exclusions[0].is_read_only(),"a ban preserves the cited indices")
	for bad in [["damage"],[exclusion,exclusion],[exclusion.merged({"first_word":5},true)],[exclusion.merged({"last_word":2},true)]]:
		t.check(Reading.accept(neg.merged({"avoid":bad},true),"Slow them without damage").has("code"),"reject ungrounded, repeated or invalid prohibitions")
	var helper := clause("creation","appear").merged({"via":"mobile_helper"})
	t.check(Reading.accept(packet_for(read([helper],["companion"])),source).get("code")=="OPPOSITE","a physical helper cannot be excluded and required")
	packet.term_count = 2
	packet.handle = 2
	native = Wire.request(packet,["offer"])
	t.check(native.tools[0].parameters.properties.comparison.minItems==2 and native.tools[0].parameters.properties.comparison.maxItems==2,"one comparison per locked span")
	t.check(not Wire.request({"context":{},"history":[]},["offer"]).tools[0].parameters.properties.has("comparison"),"no schema cache pollution")

func _measure() -> void:
	var former := {"items":[{"state":"unseen","observed":["travel","oversize"]}]}
	var smaller := {"items":[{"state":"seen","observed":["travel","grow"]}]}
	var better := {"items":[{"state":"seen","observed":["travel","oversize","grow"]}]}
	t.check(Measure.amendment(former,smaller).get("property")=="oversize","improving one portion cannot erase measured initial size")
	t.check(Measure.amendment(former,former).get("code")=="NO_GAIN","ties do not consume a working proposal")
	t.check(Measure.amendment(former,better).is_empty(),"a strict improvement can replace its predecessor")
	var flying := read([clause("creation","circle","nearest_foe","any","full_circle").merged({"via":"flying_shot"})])
	var proof := {"episodes":[[[1,-1,["form_projectile","nearest_frame","travel","orbit_arc","full_turn"]]]]}
	t.check(Measure.assess(flying,proof).unconfirmed==[1],"movement in a completed orbit cannot prove the approach")
	proof.episodes[0][0][2].append("approached_orbit")
	t.check(Measure.assess(flying,proof).unconfirmed.is_empty(),"approach and circuit observed on one carrier")
	var hit := clause("foe","slow")
	var recoil := clause("player","be_pushed","any","after_previous")
	var prior := [1,-1,["present","slow","paid"],-1,0,{"slow":7}]
	var delayed := [2,0,["child","recoil"],-1,1,{"recoil":12}]
	var independent := [2,-1,["recoil"],-1,1,{"recoil":13}]
	var early := [2,0,["child","recoil"],-1,2,{"recoil":2}]
	for row in [delayed,independent,early]:
		var result := Measure.assess(read([hit,recoil]),{"episodes":[[prior,row]]})
		t.check(result.unconfirmed.is_empty()==(row==delayed),"later in one actual lineage "+str(result))
	var rear := clause("foe","slow","only_behind_player")
	var evidence := {"episodes":[[[1,-1,["slow","rear_contact","paid"]]]],"gates":{"1.behind":1}}
	t.check(Measure.assess(read([rear]),evidence).unconfirmed==[1],"the permitted side alone proves no exclusion")
	evidence.gates["1.behind"] = 3
	t.check(Measure.assess(read([rear]),evidence).unconfirmed.is_empty(),"both sides tested")
	evidence.episodes.append([[2,-1,["front_contact","paid"]]])
	t.check(Measure.assess(read([rear]),evidence).unconfirmed==[1],"alternate damaging form ahead defeats a rear-only promise")
	var requests := [clause("foe","flee","created_object"),clause("player","be_pulled"),clause("creation","circle","nearest_foe","any","full_circle"),clause("creation","grow","any","hit_streak_until_miss")]
	var wrong := ["fled_hero","inward","orbit_arc","nearest_frame","hit_streak","grow","damage","paid"]
	var verdict := Measure.assess(read(requests),{"episodes":[[[1,-1,wrong]]]})
	t.check(verdict.unconfirmed==[1,2,3,4],"wrong center, wrong subject, incomplete arc and perpetual growth fail regardless of other damage")
	var correct := ["fled_object","grapple","orbit_arc","nearest_frame","full_turn","hit_streak","grow","miss_reset"]
	t.check(Measure.assess(read(requests),{"episodes":[[[1,-1,correct]]]}).unconfirmed==[4],"one miss event alone cannot prove the later swing")
	correct.append("next_swing_reset")
	t.check(Measure.assess(read(requests),{"episodes":[[[1,-1,correct]]]}).unconfirmed.is_empty(),"matching causal measurements")
	var x := clause("creation","burst","any","after_full_turn")
	var ring := [1,-1,["full_turn"]]
	var field := [2,0,["form_area","paid","lap_source"]]
	t.check(Measure.assess(read([x]),{"episodes":[[ring,field]]}).unconfirmed.is_empty(),"caused by the completed turn")
	field[1] = -1
	t.check(Measure.assess(read([x]),{"episodes":[[ring,field]]}).unconfirmed==[1],"a separate burst cannot borrow a completed turn")

func _subjects() -> void:
	var w := Witness.new()
	var row := {"actor":1,"index":0,"parent":-1,"facts":{"right":true},"at":{},"emission":1,"origin":0}
	w._objects[1] = row
	w._casts[1] = [row]
	w.walk = Vector2.RIGHT
	var second := {"id":1,"pos":Vector2(25,0),"origin":Vector2(40,0),"from":Vector2(60,0),"at":Vector2.ZERO}
	w.event("push",second)
	var directions := read([clause("foe","be_pushed","right"),clause("foe","be_pushed","left"),
		clause("foe","be_pushed","along_motion"),clause("foe","be_pushed","against_motion")])
	t.check(Measure.assess(directions,w.result()).unconfirmed==[1,3],
		"the recipient moves left even if the carrier and player move right")
	var axes := read([clause("foe","be_pushed","hero"),clause("foe","be_pushed","created_object")])
	t.check(Measure.assess(axes,w.result()).unconfirmed==[1],"an outward push from an object can move toward the owner")
	row.hero_impulse = true
	w.event("push",second.merged({"pos":Vector2(55,0),"from":Vector2.ZERO},true))
	t.check(Measure.assess(axes,w.result()).unconfirmed==[1],"an occasional good push cannot cancel a reversed push")
	t.check(Measure.assess(directions,w.result()).unconfirmed==[1,2,3,4],"mixed directions never prove a single fixed direction")
	var growth := read([clause("player","grow","any","on_hit"),clause("creation","grow","any","on_hit")])
	t.check(Measure.assess(growth,{"episodes":[[[1,-1,["grow_on_hit"]]]]}).unconfirmed==[1],
		"growth of an actor never counts as growth of the player")
	var ask := read([clause("creation","circle"),clause("offspring","burst","any","after_previous")])
	var pair := [[1,-1,["orbit_arc"],-1,0,{"orbit_arc":10}],[2,0,["form_area","paid","child","hit_source"],-1,1,{"paid":11}]]
	t.check(Measure.assess(ask,{"episodes":[pair]}).unconfirmed==[2],"after a circuit means after completion even without an explicit quantity")
	pair[0][2].append("full_turn")
	pair[1][2].append("lap_source")
	t.check(Measure.assess(ask,{"episodes":[pair]}).unconfirmed.is_empty(),"completed turn is sufficient")
	pair.insert(1,[3,-1,["full_turn"],-1,1,{"full_turn":9}])
	pair[2][1] = 1
	t.check(Measure.assess(ask,{"episodes":[pair]},[1,2]).unconfirmed==[2],"another actor completing its turn is insufficient")

func _advanced() -> bool:
	for grammar in ["graph","precision"]:
		await _new_visit(C.MAX_DECISIONS)
		var terms := packet_for(read([clause("foe","slow")]))
		var calls := V.V.spinner() if grammar=="graph" else Scripted.precision(Scripted.F.mesh())
		calls[-1][1] = calls.back()[1].merged({"comparison":["met"]})
		speaker.script_calls = [["read_wish",terms],["advanced_tools",{"editor":grammar}]]+calls
		await _submit("Slow pursuers with connected threads")
		if not await _await_offer(grammar): return false
		t.check(speaker.handled and speaker.valid_request and speaker.largest_echo<65536,"navigation preserves closed schemas and accepted handle chain "+grammar)
		print("EDITOR ",grammar," max=",speaker.largest_echo," navigation=",speaker.shapes[1][3]," bytes=",speaker.transmitted)
	return true

func _interrupted() -> bool:
	await _new_visit(C.MAX_DECISIONS)
	var clauses := read([clause("foe","slow")])
	speaker.script_calls = flow(clauses,V.sketch(V.act("projectile","seek",["slow"])),["met"])
	speaker.failure_at = 4
	speaker.pretty_echo = true
	await _submit("Chill them")
	if not await Scripted.until(t,s,["composing","checking"]): return false
	t.check(s.phase=="failed" and s.mode=="continue" and s.notice=="DRAFT_SAVED" and not book.settled and s.current_offer().is_empty(),"late malformed response cannot forge an offer")
	if s.notice!="DRAFT_SAVED": return false
	await _frame()
	t.check(speaker.requests==4 and not speaker.handled and "tested draft" in _labels(),"visible notice with no automatic retry or provider credit")
	speaker.script_calls = [offer(["met"])]
	t.check(not s.submit("Reverse direction and remove damage") and speaker.requests==4 and
		not prayer.editor.is_visible_in_tree() and not prayer.send_btn.is_visible_in_tree(),"no paid call can lose a typed amendment")
	surface.find_child("RetryDraft",true,false).pressed.emit()
	if not await _await_offer("resume after failed delivery"): return false
	t.check(speaker.requests==5 and speaker.handled and speaker.valid_request and s.turn_limit==C.MAX_DECISIONS-4 and speaker.shapes.back().back()<25000,"resume checked chain with the remaining budget and compact tools")
	return true

func _graph_interrupted() -> bool:
	await _new_visit(C.MAX_DECISIONS)
	var terms := packet_for(read([clause("foe","slow")]))
	var graph := V.V.frost()
	graph[0][1].essentials = ["grow"]
	graph[0][1].interactions = [{"via":"any","when":"cast","outcome":"create_field"}]
	graph[2] = ["offer",V.V.offer(2,["scale"]).merged({"comparison":["met"]})]
	speaker.script_calls = [["read_wish",terms],["advanced_tools",{"editor":"graph"}]]+graph
	speaker.oversized_at = 5
	await _submit("Make a growing shot that slows them and leaves a patch")

	if not await Scripted.until(t,s,["composing","checking"]): return false
	print("GRAPH lost reply ",s.phase,"/",s.cause,"/",s.notice," previous=",speaker.last_feedback.get("code","OK")," tools=",speaker.last_tools)
	t.check("offer" in speaker.last_tools and "compose" in speaker.last_tools and speaker.last_feedback.get("proposal")==2,
		"a verified graph can be offered directly even with an optional repair")
	t.check(s.phase=="failed" and s.cause=="BODY_LIMIT" and s.notice=="DRAFT_SAVED" and s.current_offer().is_empty() and
		speaker.requests==5 and not speaker.handled and not book.settled,"a lost response cannot grant a verified graph")
	if s.notice!="DRAFT_SAVED": return false
	surface.find_child("RetryDraft",true,false).pressed.emit()
	if not await _await_offer("resume after lost graph reply"): return false
	t.check(speaker.requests==6 and speaker.handled and speaker.valid_request and s.turn_limit==C.MAX_DECISIONS-5 and
		speaker.last_tools==["offer","decline"] and speaker.context.tested_proposal==2 and speaker.context.has("checked") and
		"grow" in speaker.context.outstanding.missing and "grow" in s.current_offer().report.missing and
		s.current_offer().spell.data.style.fit=="approximate","recovery keeps the tested graph, unmet feature, handle and limits")
	await _new_visit(C.MAX_DECISIONS)
	speaker.script_calls = [["read_wish",terms],["advanced_tools",{"editor":"graph"}]]+graph
	speaker.oversized_at = 4
	await _submit("Make a shot that slows them")
	if not await Scripted.until(t,s,["composing","checking"]): return false
	t.check(s.phase=="failed" and s.notice=="BAD_RESPONSE" and s.current_offer().is_empty() and s.mode!="continue",
		"a sketch alone is never recoverable as a measured graph")
	return true

func _retained_offer() -> bool:
	await _new_visit(C.MAX_DECISIONS)
	var clauses := read([clause("foe","slow"),clause("player","gain_energy")])
	var idea := V.sketch(V.act("projectile","seek",["slow"]))
	var turns := flow(clauses,idea,["met","missing"])
	var amendment := {"bind_parts":[1,0],"drawing":2,"replace":{"kind":"first"},"action":idea.first}
	turns.insert(3,["amend_action",amendment])
	speaker.script_calls = turns
	speaker.pretty_echo = true
	await _submit("Slow them and give me some energy")
	if not await _await_offer("offer after identical amendment"): return false
	t.check(speaker.requests==5 and speaker.valid_request and speaker.handled and speaker.rejected.size()==1 and speaker.rejected[0].code=="UNCHANGED","no-op leaves the tested handle reachable")
	t.check(speaker.last_feedback.next_tools==["offer","decline"] and speaker.last_feedback.proposal==2,"no repeated edit or clarification after failed amendment")
	t.check(speaker.largest_echo<60000 and speaker.shapes.back().back()<14000,"safe bounded retries with indented provider echo")
	t.check(s.current_offer().spell.data.style.fit=="approximate" and not book.settled,"terminal review still discloses limitations and requires acceptance")
	var plan := {"actions":{},"behavior":{},"trial":{}}
	var names: Array = V.D.surface(plan,true,15,"",true).names
	t.check("offer" in names and "adjust_cast" in names and "compose" not in names and "sketch" not in names,"clarification on a checked spell stays on the small page")
	t.check("offer" not in V.D.surface(plan,false,15,"UNCHANGED").names,"an unchanged counter request cannot reissue the previous offer")
	return true

func _rebind() -> bool:
	await _new_visit(C.MAX_DECISIONS)
	var facts := read([clause("foe","poison","any","on_contact")])
	var original := V.sketch(V.act("projectile","seek",["slow"]))
	var proposed := flow(facts,original,["met"],"lasting",[0])
	var correction := {"bind_parts":[1],"drawing":2,"replace":{"kind":"first"},"action":original.first}
	proposed[3] = ["amend_action",correction]
	proposed.append(["compose_action",V.selection("lasting",0,3)])
	proposed.append(offer(["met"],4))
	speaker.script_calls = proposed
	await _submit("Poison on contact")
	if not await _await_offer("rebind changes actual action"): return false
	var card: Dictionary = s.current_offer()
	var events: Dictionary = card.report.wish_check
	t.check(speaker.requests==6 and speaker.valid_request and speaker.rejected.is_empty() and events.unconfirmed.is_empty() and
		"venom_tick" in events.items[0].observed and card.spell.data.effective.payloads.any(func(p):return p.element=="venom"),
		"reassignment alone can add an independently observed payment after new pricing "+str(events))
	var empty := Measure.assess(facts,{},[0])
	t.check("append_after" in Reading.correction(facts,empty,1) and "append_after" not in Reading.correction(facts,empty,4),
		"only advise an extra reaction where there is a spare slot")
	var unknown := read([clause("environment","sound")])
	t.check(Reading.correction(unknown,Measure.assess(unknown,{},[0]),1)=="","no futile amendment for unsupported effects")
	return true

func _same_turn() -> bool:
	for partial in [false,true]:
		await _new_visit(C.MAX_DECISIONS)
		var original := V.act("projectile","fly",["slow"],"nothing",{"toward":"nearest","traits":["larger"]})
		var revised := original.merged({"motion":"seek"},true)
		var terms := read([clause("foe","slow")])
		if partial:
			terms = read([clause("creation","grow","any","any","bigger")])
			revised = original.merged({"traits":["grow_as_it_flies"]},true)
		var calls := flow(terms,V.sketch(original),["missing"] if partial else ["met"],"far")
		calls.insert(3,["amend_action",{"drawing":2,"bind_parts":[1],"replace":{"kind":"first"},"action":revised}])
		calls.insert(4,["compose_action",V.selection("far",0,3)])
		speaker.script_calls = calls
		await _submit("A large shot growing even larger" if partial else "A cold shot to slow a pursuer")
		if not await _await_offer("keep the measured action"): return false
		var report: Dictionary = s.current_offer().report
		t.check(speaker.valid_request and speaker.handled and speaker.requests==6 and speaker.rejected.size()==1 and
			speaker.rejected[0].get("reason")==("LOST_OBSERVATION" if partial else "NO_GAIN"),
			"one bounded correction then the working handle "+str(speaker.rejected))
		var measured: Dictionary = report.coverage.shot_radii_px[1]
		t.check(measured.launch==[15.0,15.0] and measured.first_hit==[15.0,15.0],"real radius at launch and first contact retained")
		t.check(report.wish_check.unconfirmed==([1] if partial else []),"partial stays partial when the amendment would trade away earlier proof")
	return true

func _repeated() -> bool:
	await _new_visit(C.MAX_DECISIONS)
	var emitter := V.act("area","wear_on_hero")
	var sparks := V.act("projectile","fly",[],"nothing",{"copies":3,"toward":"all_sides"})
	var plan := V.sketch(emitter,[V.after("also_on_cast",sparks)],{"avoid":["damage"]})
	var words := read([clause("creation","emit"),clause("offspring","fly","parent","any","three")],
		[{"effect":"damage","first_word":6,"last_word":7}])
	var turns := flow(words,plan,["met","reduced"],"wide",[1,2])
	turns.insert(2,turns[1].duplicate(true))
	turns.insert(3,["accept_adjustment",{"adjustment":3}])
	speaker.script_calls = turns
	await _submit("Emit three flying lights with no damage")
	if not await _await_offer("stop an identical rejected sketch"): return false
	t.check(speaker.valid_request and speaker.handled and speaker.rejected.size()==2 and
		speaker.rejected[1].next_tools==["accept_adjustment","decline"],"the same failed sketch cannot be bought a third time")
	t.check(s.current_offer().quote.damage==0 and speaker.requests==6,"an explicit exclusion survives both failures and priced acceptance")
	return true

func _repair() -> bool:
	await _new_visit(C.MAX_DECISIONS)
	var requests := read([clause("foe","slow","any","any","any",1,3),clause("player","gain_energy","any","after_previous","any",4)])
	var concept := V.sketch(V.act("projectile","seek",["slow"]))
	var steps := flow(requests,concept,["met","met"])
	var wrong := {"bind_parts":[1,0],"drawing":2,"replace":{"kind":"first"},"action":V.act("projectile","seek",["ignite"])}
	steps.insert(3,["amend_action",wrong])
	steps.insert(4,["compose_action",V.selection("lasting",0,3)])
	speaker.script_calls = steps
	var locked := []
	var observed := []
	s.wish_read.connect(func(values): locked.append(values),CONNECT_ONE_SHOT)
	s.constraints_checked.connect(func(values): observed.append(values),CONNECT_ONE_SHOT)
	await _submit("Slow a monster then recharge my energy")
	if not await _await_offer("rollback"): return false
	var card: Dictionary = s.current_offer()
	t.check(locked.size()==1 and observed.size()==1 and observed[0].wish.unconfirmed==[2],"reading precedes measured design")
	t.check(speaker.requests==6 and speaker.valid_request and speaker.handled and speaker.rejected.size()==1 and speaker.rejected[0].code=="KEPT_PROPOSAL","a correction that loses the proven action restores the checked chain "+str(speaker.rejected))
	if not card.report.has("wish_check"):
		t.check(false,"missing independent evidence on the visible card")
		return false
	t.check(card.report.wish_check.unconfirmed==[2] and card.report.comparison==["met","met"] and card.spell.data.style.fit=="approximate","false self-certification cannot make an unavailable effect direct")
	t.check("energy pool" in _labels() and not "gain_energy" in _labels(),"concrete game-authored disclosure without internal codes")
	surface.find_child("Bind",true,false).pressed.emit()
	if not book.settled: return false
	t.check(book.design.reading==locked[0] and not str(book.design).contains("recharge my energy"),"saved facts carry no prayer words")
	surface.find_child("Skip",true,false).pressed.emit()
	shop.continue_btn.pressed.emit()
	await _frame()
	return game.game_state=="fight"

func _wave() -> bool:
	var arena := A.new(t)
	var concept := V.sketch(V.act("area","follow_behind",["slow"],"nothing",{"only_when":"behind"}))
	var wish := read([clause("foe","slow","only_behind_player")],["damage"])
	if not await arena.begin("read/recipient",{"compact":flow(wish,concept,["met"])}): return false
	arena.rt.monitor = Witness.new()
	var target = arena.unit(1,Vector2.LEFT*30)
	var ahead = arena.unit(2,Vector2.RIGHT*30)
	await arena.finish()
	var observations: Dictionary = arena.rt.monitor.result()
	t.check(target.hp==100 and ahead.hp==100 and arena.rt.stats.slow>0,"non-damaging control in ordinary wave")
	t.check(observations.gates.get("1.behind")==3 and Measure.assess(wish,observations).unconfirmed.is_empty(),"accepted and denied contacts in actual wave "+str(observations.gates))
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
	_language()
	_measure()
	_subjects()
	if not await _advanced(): return false
	if not await _interrupted(): return false
	if not await _graph_interrupted(): return false
	if not await _retained_offer(): return false
	if not await _rebind(): return false
	if not await _same_turn(): return false
	if not await _repeated(): return false
	if not await _repair(): return false
	return await _wave()
