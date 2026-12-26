extends "res://tests/Audience.gd"
## Trust boundaries for the small authoring path and the real prayer screen.
const Tools := preload("res://scripts/prayer/DesignTools.gd")
const V := preload("res://tests/CompositionSamples.gd")
const Wire := preload("res://scripts/prayer/LunaWire.gd")
const Layout := preload("res://scripts/spells/SpriteLayout.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

func _boundaries() -> void:
	var parts := V.spinner()
	var before := Compiler.blank()
	var ink: Dictionary = parts[0][1]
	var design: Dictionary = parts[1][1]
	var sk := Tools.edit(before,{},8,"sketch",ink,{})
	t.check(sk.ok and before==Compiler.blank() and sk.feedback.drawing==9 and
		sk.feedback.silhouette.parts==10,"fitted cast and generated handle are atomic")
	t.check(sk.draft.drawings[0].parts[0].parent==0 and sk.draft.drawings[0].parts[0].mirror=="none"
		and sk.draft.drawings[0].parts[0].role=="body","valid host root")
	for field in ["parent","mirror","x","y","z","pivot","socket","travel","swing","code"]:
		var injected := ink.duplicate(true)
		injected.figure.details[0][field] = 0
		t.check(Tools.check("sketch",0,injected).code=="EXTRA","forbid unauthored technical field "+field)
	var start := C.fingerprint(sk.draft)
	var invalid := Tools.edit(sk.draft,sk.plan,9,"compose",design,{})
	t.check(not invalid.ok and invalid.feedback.field=="drawing" and invalid.feedback.choices==[9],
		"stale drawing handle never edits a new sketch")
	var plan := design.merged({"drawing":9},true)
	var wrong := plan.duplicate(true)
	wrong.main.form.angular = 0
	t.check(Tools.check("compose",9,wrong).code=="EXTRA","no invalid angular field reaches runtime")
	for value in [-1,0,4,true,1.0,"1"]:
		wrong = plan.duplicate(true)
		wrong.main.copies = value
		t.check(not Tools.edit(sk.draft,sk.plan,9,"compose",wrong,{}).ok,"bounded integer choices "+str(value))
	wrong = plan.duplicate(true)
	wrong.main.contact = V.touch(1,["damage"])
	wrong.main.contact.recipient = "owner"
	t.check(not Tools.edit(sk.draft,sk.plan,9,"compose",wrong,{}).ok,"the host selects enemy recipients")
	wrong = plan.duplicate(true)
	wrong.reactions[0].when = "on_release"
	t.check(Tools.edit(sk.draft,sk.plan,9,"compose",wrong,{}).feedback.code=="NO_CAPTURE","closed semantic dependency")
	wrong = plan.duplicate(true)
	wrong.reactions[0].part.copies = 3
	wrong.main.copies = 3
	t.check(Tools.edit(sk.draft,sk.plan,9,"compose",wrong,{}).feedback.code=="MULTIPLICITY","reject fanout before unbounded expansion")
	t.check(C.fingerprint(sk.draft)==start and not sk.plan.has("behavior"),"all rejected groups roll back")
	var good := Tools.edit(sk.draft,sk.plan,9,"compose",plan,{})
	t.check(good.ok and good.feedback.proposal==10,"complete compound proposal")
	if not good.ok: return
	var d: Dictionary = good.draft
	t.check(good.review.data.bounds.budget>=good.review.data.bounds.power and d.cast.cooldown%6==0 and
		good.review.data.bounds.last<=480 and d.bodies[0].path.angular>=30,"host derives affordable grid and valid curve")
	t.check(Compiler.compile(d).open.is_empty() and d.rules.any(func(r):return r.select.kind=="subject")
		and d.rules.any(func(r):return r.select.get("body")==0 and r.event=="arrival"),"all effects resolved on correct targets")
	var forced: Dictionary = sk.plan.duplicate(true)
	forced.cadence = "1s"
	var costly := Tools.edit(sk.draft,forced,9,"compose",plan,{})
	t.check(not costly.ok and costly.feedback.code=="OVER_POWER" and costly.feedback.min_cooldown>60,
		"explicit timing is never silently stretched")
	t.check("sketch" in Tools.surface(forced,true,3,costly.feedback.code).names and
		"sketch" not in Tools.surface(forced,true,2,costly.feedback.code).names,
		"rejected timing has a legal recovery only when all three steps can fit")
	var ward := V.behavior(V.piece("field","follow_owner",{"kind":"intercept","shots":1},{"aim":"radial"}),[],[],9)
	var shield := Tools.edit(sk.draft,sk.plan,9,"compose",ward,{})
	t.check(shield.ok and "follows you" in Lines.spell_name(shield.review.data)
		and "intercept" in Lines.brief(shield.review.data),"offer describes a moving interception field")
	var offer := Tools.edit(d,good.plan,10,"offer",V.offer(10),{})
	t.check(offer.ok and offer.spell.data.mechanics==good.review.data.mechanics,"final presentation preserves reviewed mechanics")
	var h := [{"id":"call_a","model":Wire.MODEL,"name":"sketch","feedback":sk.feedback,"args":ink},
		{"id":"call_b","model":Wire.MODEL,"name":"compose","args":plan,"feedback":good.feedback}]
	var terminal := {"id":"call_c","model":Wire.MODEL,"name":"offer","args":V.offer(10)}
	t.check(Wire.used_handles(h,terminal) and not Wire.used_handles(h.slice(1),terminal) and
		not Wire.used_handles(h,terminal.merged({"args":V.offer(9)},true)),"require two ordered host references")
	t.check(not Wire.used_handles(h,terminal.merged({"model":"other"},true)),"single provider identity")
	var visible := Tools.surface(sk.plan,true,11)
	var params: Dictionary = Tools.tools(visible.names,[],9)[0].parameters
	t.check(visible.names==["compose","ask","decline"] and params.properties.drawing.enum==[9]
		and params.has("$defs") and not str(params).contains("angular"),"compact motion schema and live reference enum")
	t.check(Tools.surface(good.plan,true,8).names==["offer","ask","decline"],"only decision needed after complete proposal")
	t.check(Tools.surface({},false,2).names==["ask","decline"],"insufficient allowance cannot begin a half-spell")
	t.check(Tools.surface(good.plan,true,1).names.has("offer"),"allow the last decision to produce an offer")
	t.check("adjust_cast" in Tools.surface(good.plan,true,2,"",true).names,
		"late clarification allows a change before the offer")
	t.check("precision_cast" not in Tools.instructions(["offer"]) and "Preserve" in Tools.instructions(["offer"]),
		"the final decision sees focused instructions")

func _art_controls() -> void:
	var schema := Tools.schema("compose",1,true)
	var options: String = JSON.stringify(schema["$defs"].options)
	t.check(not options.contains('"figure"') and not options.contains('"tint"') and
		schema["$defs"].appearance.anyOf.size()==4,
		"one art decision per reaction and none on a main body")
	var main_body := V.piece("projectile","homing",V.touch(1,["slow"]))
	var burst := V.piece("ring","fixed",V.touch(2,["damage"]),{"aim":"radial"})
	var primary := Tools.edit(Compiler.blank(),{},0,"sketch",V.sketch(),{})
	var reference := ""
	for look in [{"kind":"reuse"},{"kind":"accent","shape":"arc","palette":"inherit"},
			{"kind":"tint","palette":"violet"},{"kind":"figure"}.merged(V.sketch("auto","line","fly","jade").figure)]:
		var behavior := V.behavior(main_body,[V.child("on_touch",burst,look)])
		var result := Tools.edit(primary.draft,primary.plan,1,"compose",behavior,{})
		t.check(result.ok and result.review.data.art.size()==(1 if look.kind=="reuse" else 2),
			"complete secondary drawing "+look.kind)
		if not result.ok: continue
		if reference.is_empty(): reference = result.review.data.mechanics
		t.check(reference==result.review.data.mechanics,"no physics changes from "+look.kind)
		for body in [main_body,burst]:
			for key in ["tint","figure"]:
				body.options.append({"kind":key,"palette":"ice"})
				t.check(Tools.check("compose",1,behavior).code=="KIND","conflicting artwork cannot be encoded as an option")
				body.options.pop_back()
		behavior.reactions[0].appearance.bad = true
		t.check(Tools.check("compose",1,behavior).code=="EXTRA","no unvalidated fields in any appearance")
	var restricted := Tools.schema("compose",1,true,1,["damage","heal","movement","random","companion"])
	var text := JSON.stringify(restricted)
	for id in ["damage","burn","drain","charm","restore","dash","exchange","seeded","companion","capture","vitality"]:
		t.check(not text.contains('"'+id+'"') and JSON.stringify(schema).contains('"'+id+'"'),
			"accepted restrictions remove "+id+" from the wire for this prayer only")
	t.check(text.contains('"slow"') and text.contains('"manual"') and text.contains('"retrieve"'),
		"retains unrelated control, choice and utility")
	var poses := ["blink","flap","rotate","sway","stride"]
	for index in Layout.SHAPES.size():
		var details := []
		for i in 5:
			details.append(V.detail("wing" if i%2 else "limb",Layout.SHAPES[(index+i)%10],
				Layout.PLACES[index%Layout.PLACES.size()],poses[i]))
		var sketch := V.sketch("auto",Layout.SHAPES[index],"fly","jade",details)
		var one := Layout.layout(sketch.figure)
		var other := Layout.layout(sketch.figure)
		t.check(one==other and one.has("drawing") and one.drawing.parts.size()==6 and one.silhouette.clipped==0,
			"deterministically fit five overlapping requests "+str(index))

func _equivalence() -> bool:
	# Same prompt, accepted graph, style and measured spell. Count complete
	# encoded request bytes, not an inferred token count or price.
	var label := "Offline comparison"
	await _new_visit(12)
	speaker.script_calls = V.frost()
	await _submit(label)
	if not await _await_offer("short comparison"): return false
	var card: Dictionary = s.current_offer().spell.data
	var calls: int = speaker.requests
	var wire: int = speaker.transmitted
	await _new_visit(12)
	speaker.script_calls = Scripted.precision(card.source)
	speaker.script_calls.back()[1] = card.style
	await _submit(label)
	if not await _await_offer("precision comparison"): return false
	t.check(s.current_offer().spell.data.id==card.id and speaker.handled,"identical final immutable spell on both interfaces")
	t.check(calls==3 and calls<speaker.requests and wire<speaker.transmitted,"fewer calls and fewer transmitted bytes")
	print("COMPACT identical_spell calls=",calls," bytes=",wire," precision_calls=",speaker.requests,
		" precision_bytes=",speaker.transmitted)
	return true

func _actual_panels() -> bool:
	await _new_visit(12)
	var first := V.frost()
	var wrong: Dictionary = first[1][1].duplicate(true)
	wrong.drawing = 8
	var dangling := V.behavior(V.piece("field","fixed",V.PASSIVE))
	speaker.script_calls = [first[0],["compose",wrong],["compose",dangling],first[1],
		["offer",V.offer(1)],["offer",V.offer(2,["motion"])]]
	await _submit("Offline grouped validation check")
	if not await _await_offer("repair and partial card"): return false
	var o: Dictionary = s.current_offer()
	t.check(speaker.requests==6 and s.repairs==3 and s.revision==3 and speaker.handled and
		speaker.rejected.map(func(f):return f.revision)==[1,1,2],"three errors do not advance revision")
	t.check(o.spell.data.style.fit=="approximate" and Lines.omission(o.spell.data) in _labels()
		and "UNUSED_BODY" not in _labels() and not book.equipped,"explicit omission, no automatic binding")
	speaker.script_calls = [["adjust_cast",{"proposal":2,"trigger":"auto","cadence":"adaptive"}],
		["offer",V.offer(4)]]
	await _submit("Change activation")
	if not await _await_offer("adjust only the trigger"): return false
	var changed: Dictionary = s.current_offer()
	t.check(changed.spell.data.trigger=="auto" and o.spell.data.trigger=="invoke" and
		changed.spell.data.art==o.spell.data.art and changed.spell.data.source.rules==o.spell.data.source.rules,
		"earlier card stays immutable")
	t.check(changed.spell.data.style.omissions==["motion"],"a trigger change preserves prior movement limitations")
	speaker.script_calls = [["decline",{"reason":"unsupported"}]]
	await _submit("Unsupported addition")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.axis=="trade" and s.current_offer().id==changed.id and Lines.question("trade") in _labels(),
		"ordinary chat asks which part to keep and preserves the previous offer")
	var requests: int = speaker.requests
	var review = surface.find_child("PreviousWish",true,false)
	t.check(review!=null and not surface.find_child("Bind",true,false) and not s.bind(false),
		"a trade question does not present a previous answer as the new offer")
	if review==null: return false
	review.pressed.emit()
	await _frame()
	var accept = surface.find_child("Bind",true,false)
	t.check(accept!=null and s.showing_offer() and s.current_offer().id==changed.id and
		speaker.requests==requests and s.previous_wish()=="Offline grouped validation check"
		and s.current_offer().spell.data.trigger=="auto",
		"review restores the prior trigger and request without another decision")
	if accept==null: return false
	accept.pressed.emit()
	if not book.settled: return false
	surface.find_child("Skip",true,false).pressed.emit()
	var old: String = book.identity()
	shop.continue_btn.pressed.emit()
	await _frame()
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	await _key(KEY_F4)
	prayer.modes.reshape.pressed.emit()
	speaker.script_calls = [["adjust_cast",{"proposal":4,"trigger":"invoke","cadence":"2s"}],["offer",V.offer(1)]]
	await _submit("Two seconds")
	if not await _await_offer("reshape bound design"): return false
	t.check(speaker.context.editing.handle==4 and speaker.context.editing.has("behavior") and
		not str(speaker.context.editing).contains("Unsupported") and book.identity()==old and
		s.current_offer().spell.data.cooldown==120,"typed reshape persists, old words do not")
	await _new_visit(3)
	speaker.script_calls = [first[0],["compose",dangling],["decline",{"reason":"unsupported"}]]
	await _submit("No useful contact")
	await Scripted.until(t,s,Session.WAIT)
	await _frame()
	t.check(speaker.requests==3 and s.phase=="declined" and s.offers.is_empty() and not book.equipped and
		Lines.refuse("limited") in _labels() and "offer" not in speaker.last_feedback.next_tools,
		"no card for an invalid graph at the request ceiling")
	await _new_visit(5)
	speaker.script_calls = [first[0], first[1],["ask",{"axis":"trigger"}]]
	await _submit("Offline late clarification")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.revision==2 and s.offers.is_empty(),"clarification after the first combat check")
	speaker.script_calls = [["adjust_cast",{"proposal":2,"trigger":"auto","cadence":"adaptive"}],
		["offer",V.offer(3)]]
	await _submit("Automatic")
	if not await _await_offer("late change without rebuilding"): return false
	t.check(speaker.handled and speaker.requests==5 and s.current_offer().spell.data.trigger=="auto" and
		speaker.last_feedback.simulation.observed_events.has("slow"),"validated decision chain survives a late answer")
	await _new_visit(5)
	var costly := V.spinner()
	var fast: Dictionary = costly[0][1].merged({"cadence":"1s"},true)
	speaker.script_calls = [["sketch",fast],costly[1],costly[0],["compose",V.threads("oldest",2)],["offer",V.offer(3,["timing"])]]
	await _submit("Offline timing recovery")
	if not await _await_offer("recover after an over-budget recharge"): return false
	t.check(speaker.handled and s.repairs==1 and speaker.rejected[0].code=="OVER_POWER" and
		s.current_offer().spell.data.style.omissions==["timing"],"explicitly reprice and disclose a timing change")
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
	_boundaries()
	_art_controls()
	if not await _equivalence(): return false
	var ok := await _actual_panels()
	if game.game_state=="shop": shop.continue_btn.pressed.emit()
	if game.game_state=="fight": main._leave_fight("gameover")
	await _frame()
	return ok
