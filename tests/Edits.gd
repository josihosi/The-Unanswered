extends "res://tests/Audience.gd"
## Synthetic tool responses only. Player edits go through the ordinary
## editor, submit key, asynchronous paired trials, offer and binding.
const V := preload("res://tests/CompositionSamples.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Contract := preload("res://scripts/spells/SpellContract.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const X := preload("res://tests/Expressions.gd")
const G := preload("res://tests/Guidance.gd")

static func set_field(part: int, key: String, value: Variant) -> Dictionary:
	return {"part":part,"change":{"kind":key,"value":value}}

static func undo(part: int, key: String) -> Dictionary:
	return {"part":part,"change":{"kind":"undo","field":key}}

static func adjust(handle: int, changes: Array) -> Array:
	return ["refine",{"proposal":handle,"changes":changes}]

static func vector() -> Array:
	var pin := V.piece("field","follow_owner",V.touch(1,["slow"]),{"aim":"radial","size":"small"})
	var dart := V.piece("projectile","homing",V.touch(1,["damage"]),{"aim":"movement",
		"options":[G.guide("nearest"),X.cue("acquire","ripples")]})
	return V.steps(V.sketch("invoke","arc","still","jade"),V.behavior(pin,[V.child("after_half_second",dart,"wedge")]))

func _strict() -> void:
	var calls := vector()
	var sk := D.edit(Compiler.blank(),{},0,"sketch",calls[0][1],{})
	var base := D.edit(sk.draft,sk.plan,1,"compose",calls[1][1],{})
	t.check(base.ok and base.plan.handle==2,"baseline for narrow edits")
	var seal := Contract.fingerprint([base.draft,base.plan])
	var narrow: Array = D.surface(base.plan,false,3).names
	t.check("refine" in narrow and "open_composer" in narrow and "compose" not in narrow,"small edit surface")
	t.check("open_composer" not in D.surface(base.plan,false,2).names,"no dead-end expansion on last pair of calls")
	var pages := {}
	for plan in [{}, sk.plan, sk.plan.merged({"cadence":"1s"},true), base.plan, base.plan.merged({"full":true})]:
		for changed in [false,true]:
			for err in ["","OVER_POWER","FORBIDDEN_EFFECT"]:
				for revising in [false,true]:
					var names: Array = D.surface(plan,changed,8,err,revising).names
					if pages.has(str(names)): continue
					var packet := {"tools":D.tools(names,[],12),"instructions":D.instructions(names),"padding":"x".repeat(6000)}
					var size := JSON.stringify(packet,"  ",false).to_utf8_buffer().size()
					t.check(size<59000 and not ("sketch" in names and "compose" in names),
						"room for indented schema echo with overhead "+str(names)+" "+str(size))
					pages[str(names)] = size
	print("COMPACT padded full echo max=",pages.values().max()," pages=",pages.size())
	for protected in [[],["damage","heal"]]:
		var native := D.schema("compose",2,true,4,protected)
		var defs: Dictionary = native["$defs"]
		t.check(defs.contour.enum==D.Layout.SHAPES and defs.pigment.enum==Contract.PALETTES and
			JSON.stringify(native).count("#/$defs/contour")==3 and JSON.stringify(native).count("#/$defs/contact_effect")==3,
			"duplicate typed artwork and combat choices encoded once")
		t.check(("damage" in defs.contact_effect.enum)==protected.is_empty() and
			("burn" in defs.contact_effect.enum)==protected.is_empty() and "slow" in defs.contact_effect.enum,
			"factoring cannot widen a restricted list")
	var limited := D.schema("refine",2,true,2)
	t.check(limited.properties.changes.items.properties.part.enum==[1,2],"only real part IDs are sent")
	for args in [adjust(1,[set_field(1,"size","large")]),adjust(2,[set_field(1,"size","huge")]),
		adjust(2,[set_field(1,"aim","nearest"),set_field(3,"copies",2)]),
		adjust(2,[set_field(1,"size","small")]),adjust(2,[set_field(1,"when","on_defeat")]),
		adjust(2,[set_field(2,"when","on_defeat")]),adjust(2,[set_field(1,"speed","fast"),set_field(1,"speed","slow")]),
		adjust(2,[undo(2,"copies")]),adjust(2,[set_field(2,"guidance",{"order":"nearest","contact":"locked","source":"file"})])]:
		var result := D.edit(base.draft,base.plan,3,args[0],args[1],{})
		t.check(not result.ok and not result.has("draft") and seal==Contract.fingerprint([base.draft,base.plan]),
			"invalid, stale, inert and conflicting changes roll back together "+str(args))
	var prior := base
	for name in Contract.PALETTES:
		t.check(Art.PALETTES.has(name) and Lines.term(name)!="","available colors "+name)
	for step in [
		set_field(1,"size","medium"),set_field(2,"speed","slow"),set_field(2,"hits",2),
		set_field(2,"effects",["damage","push"]),set_field(2,"element","venom"),set_field(1,"duration","lasting"),
		set_field(2,"when","on_touch"),set_field(2,"delay",{"ticks":6}),
		set_field(2,"figure",V.sketch("invoke","capsule","fly","amber",[V.detail("wing","arc","upper_pair","flap")]).figure),
		set_field(1,"palette","ash"),set_field(2,"palette","gold"),set_field(2,"cue",{"when":"hit","pattern":"rain","pose":"impact"})]:
		var id: int = prior.plan.handle
		var result := D.edit(prior.draft,prior.plan,id,"refine",adjust(id,[step])[1],{})
		t.check(result.ok,"valid field edit "+str(step)+" "+str(result.feedback.get("code","")))
		if not result.ok: continue
		var revision := id+1
		var back := D.edit(result.draft,result.plan,revision,"refine",adjust(revision,[undo(step.part,step.change.kind)])[1],{})
		t.check(back.ok and back.review.data.id==prior.review.data.id,"field undo restores exact prior spell "+str(step.change.kind))
		prior = result
	t.check(seal==Contract.fingerprint([base.draft,base.plan]),"all intermediate designs remain immutable")
	var both := [set_field(2,"palette","violet"),set_field(2,"guidance",{"order":"strongest","contact":"locked"})]
	var adjusted := D.edit(base.draft,base.plan,3,"refine",adjust(2,both)[1],{})
	t.check(adjusted.ok and adjusted.review.data.art[0]==base.review.data.art[0] and
		adjusted.review.data.mechanics!=base.review.data.mechanics,"independent art and behavior in one call")
	var first := D.edit(base.draft,base.plan,3,"refine",adjust(2,[set_field(2,"palette","violet")])[1],{})
	var reverse := D.edit(adjusted.draft,adjusted.plan,5,"refine",adjust(4,[undo(2,"guidance")])[1],{})
	t.check(reverse.ok and first.review.data.id==reverse.review.data.id,"partial undo equals a clean single edit")

func _panels() -> bool:
	await _new_visit(16)
	var calls := vector()
	calls[2][1].omissions = ["scale"]
	speaker.script_calls = calls
	await _submit("A soft chill around me, then a dart that goes for the closest foe.")
	if not await _await_offer("initial"): return false
	var original: Dictionary = s.current_offer().spell.data
	var guide := {"order":"weakest","contact":"locked"}
	speaker.script_calls = [adjust(2,[set_field(2,"guidance",guide),set_field(2,"palette","scarlet")]),["offer",V.offer(4)]]
	await _submit("Go for the weakest instead. Make just the dart red.")
	if not await _await_offer("two small changes"): return false
	var altered: Dictionary = s.current_offer().spell.data
	t.check(speaker.requests==5 and altered.art[0]==original.art[0] and altered.art[1].palette=="scarlet" and
		altered.effective.bodies[1].guidance==guide and altered.style.omissions==["scale"],"one two-call edit and sticky unrelated omission")
	speaker.script_calls = [adjust(4,[undo(2,"guidance")]),["offer",V.offer(6)]]
	await _submit("Go back to picking the nearest. Keep the red.")
	if not await _await_offer("selective undo"): return false
	var restored: Dictionary = s.current_offer().spell.data
	t.check(restored.mechanics==original.mechanics and restored.art==altered.art and restored.bounds==original.bounds and
		restored.style==original.style and restored.id!=original.id and speaker.requests==7,"restore targeting without touching the rest")
	speaker.script_calls = [adjust(6,[set_field(2,"palette","rose")]),["offer",V.offer(8)]]
	await _submit("Just make it pink.")
	if not await _await_offer("paint only"): return false
	var painted: Dictionary = s.current_offer().spell.data
	t.check(speaker.last_feedback.art_only and painted.mechanics==original.mechanics and painted.bounds==original.bounds and
		painted.art[0]==original.art[0] and painted.art[1].palette=="rose" and original.art[1].palette=="jade","pure art edit")
	var prior: Dictionary = s._offer_plans[s.selected].behavior
	var enlarged: Dictionary = prior.duplicate(true)
	enlarged.drawing = 8
	enlarged.reactions.append(V.child("on_touch",V.piece("field","fixed",V.touch(1,["push"]),{"aim":"radial"}),"arc"))
	speaker.script_calls = [["open_composer",{"proposal":8}],["compose",enlarged],["offer",V.offer(10,["scale"])]]
	await _submit("Add a small shove wherever that hits.")
	if not await _await_offer("structural extension"): return false
	var expanded: Dictionary = s.current_offer().spell.data
	t.check(s.revision==11 and speaker.requests==12 and expanded.effective.bodies.size()==3 and
		expanded.art[1].palette=="rose" and prior.reactions.size()==1 and speaker.largest_echo<65536,"expand without burning an edit revision")
	print("EDITS offline calls=",speaker.requests," largest_echo=",speaker.largest_echo," revisions=",s.revision)
	surface.find_child("Bind",true,false).pressed.emit()
	t.check(book.settled and book.equipped.data.id==expanded.id,"only the selected version is bound")
	surface.find_child("Skip",true,false).pressed.emit()
	shop.continue_btn.pressed.emit()
	await _frame()
	t.check(game.game_state=="fight" and main.wave_manager.magic.spell.id==expanded.id,"new wave uses the amended spell")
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
	_strict()
	var ok := await _panels()
	if game.game_state=="shop": shop.continue_btn.pressed.emit()
	if game.game_state=="fight": main._leave_fight("gameover")
	await _frame()
	return ok
