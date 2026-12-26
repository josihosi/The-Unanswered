extends "res://tests/Audience.gd"
## Synthetic decisions only. Drive validation, worker, visible prayer,
## explicit binding and real fight. No text-to-operation mapping.
const D := preload("res://scripts/prayer/DesignTools.gd")
const V := preload("res://tests/CompositionSamples.gd")
const A := preload("res://tests/ArenaCase.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")
const C := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

static func act(actor: String, motion: String, foes := [], hero := "nothing", opts := {}) -> Dictionary:
	return {"actor":actor,"motion":motion,"toward":"natural","foes":foes,"hero":hero,"only_when":"always","traits":[],"copies":1}.merged(opts,true)

static func after(when: String, action: Dictionary, from := "previous") -> Dictionary:
	return {"parent":from,"when":when,"action":action}

static func sketch(first: Dictionary, then := [], opts := {}) -> Dictionary:
	return {"trigger":"invoke","cadence":"adaptive","first":first,"then":then,"cast_parts":"together","avoid":[],"cannot_do":[],
		"figure":V.sketch("invoke","diamond","bank","ice",[V.detail("edge","taper","front","extend")]).figure}.merged(opts,true)

static func selection(profile: String, n := 0, drawing := 1) -> Dictionary:
	var effects := []
	effects.resize(n+1)
	effects.fill("none")
	var args := {"drawing":drawing,"profile":profile,"element":"frost","flourishes":effects}
	if n>0:
		args.appearances = []
		for i in n: args.appearances.append({"kind":"accent","shape":"crescent","palette":"jade"})
	return args

static func calls(idea: Dictionary, profile := "far") -> Array:
	return [["sketch_action",idea],["compose_action",selection(profile,idea.then.size())],["offer",V.offer()]]

static func build(idea: Dictionary, profile := "far") -> Dictionary:
	var a := D.edit(Compiler.blank(),{},0,"sketch_action",idea,{})
	if not a.ok: return a
	return D.edit(a.draft,a.plan,1,"compose_action",selection(profile,idea.then.size()),{})

func _wire() -> void:
	var ingredient := act("projectile","fly",["slow"])
	var idea := sketch(ingredient,[after("each_paid_hit",act("area","stay_here",["knock_away"]))])
	var a := D.edit(Compiler.blank(),{},0,"sketch_action",idea,{})
	if not a.ok:
		t.check(false,"action sketch "+str(a.feedback))
		return
	t.check(a.draft.bodies.is_empty() and a.draft.drawings.size()==1 and a.draft.rules.is_empty(),"intent alone cannot equip or cast")
	var old := C.fingerprint([a.plan,a.draft])
	var req: Dictionary = D.tools(["compose_action"],[],1,2,[],[],a.plan.profiles)[0].parameters
	t.check(req.properties.profile.enum==a.plan.profiles and req.properties.appearances.minItems==1 and
		req.properties.appearances.maxItems==1 and req.properties.drawing.enum==[1],"exact legal handles and one appearance per reaction")
	for wrong in [selection("far",1,0),selection("far",2),selection("far",0),selection("invalid",1),selection("far",1).merged({"script":"untrusted"})]:
		t.check(not D.edit(a.draft,a.plan,1,"compose_action",wrong,{}).ok,"malformed second edit stays atomic")
	t.check(old==C.fingerprint([a.plan,a.draft]),"failed choices cannot mutate plans")
	var placements := 0
	for profile in a.plan.profiles:
		var second := D.edit(a.draft,a.plan,1,"compose_action",selection(profile,1),{})
		t.check(second.ok and second.draft.rules.size()==4 and second.draft.drawings.size()==2,
			"every offered choice compiles with secondary art "+profile+str(second.feedback.get("code","")))
		if second.ok: placements += 1
	t.check(placements>=2,"more than one physical execution")
	for bad in [sketch(act("area","orbit_parent",["hurt"])),sketch(act("sweep","fly",["hurt"])),
		sketch(act("area","stay_here",["ignite"]),[],{"avoid":["damage"]}),
		sketch(act("area","stay_here",[],"pull_me_to_hit_enemy")),
		sketch(act("projectile","seek",["hurt"],"nothing",{"toward":"up"})),
		sketch(act("familiar","seek",["hurt"]),[],{"avoid":["companion"]})]:
		var reject := D.edit(Compiler.blank(),{},0,"sketch_action",bad,{})
		t.check(not reject.ok and reject.feedback.has("hint"),"incompatible requests get a repair route "+str(reject.feedback.get("code","")))
	var over := idea.duplicate(true)
	over.first.copies = 999
	t.check(D.check("sketch_action",0,over).code=="OPTION","no extra copies")
	var blind := D.schema("sketch_action",0,true,1,["damage"])
	t.check("hurt" not in blind["$defs"].action.properties.foes.items.enum,"hide contradictory effects after an explicit exclusion")
	var start := act("projectile","widen_when_running",["slow"],"nothing",{"only_when":"moving"})
	var stop := act("projectile","tighten_when_running",["slow"],"nothing",{"only_when":"still"})
	var contradictory := sketch(start,[after("also_on_cast",stop)])
	t.check(build(contradictory).feedback.get("code")=="MIXED_ORBITS","opposing motion guards cannot establish one consistently directed change")
	var steady := act("area","wear_on_hero",[],"protect",{"only_when":"retreating"})
	var advance := steady.merged({"only_when":"approaching"},true)
	t.check(build(sketch(steady,[after("also_on_cast",advance)])).feedback.get("code")=="SAME_BRANCH","different guards cannot prove a change when outcomes are identical")
	advance.hero = "nothing"
	advance.foes = ["slow"]
	t.check(build(sketch(steady,[after("also_on_cast",advance)])).ok,"physically different guarded alternatives compile")

func _separation() -> void:
	var a := act("projectile","boomerang",["slow"])
	var b := act("area","stay_here",["hurt"])
	var chain := D.Actions.request(sketch(a,[after("on_return",b)]))
	var correct := [[1,-1,["cast_source","slow","turn","return","form_projectile","returned_hero"]],[2,0,["return_source","world_frame","damage","form_area"]]]
	var observed := {"episodes":[correct]}
	t.check(D.Proof.assess(chain,observed).unverified.is_empty(),"same return paid a consequence")
	var wrong_destination := correct.duplicate(true)
	wrong_destination[0][2][-1] = "returned_launch"
	t.check([1,"returned_hero"] in D.Proof.assess(chain,{"episodes":[wrong_destination]}).unverified,
		"reaching the old casting spot cannot certify a return to the moving hero")
	var split := correct.duplicate(true)
	split[0][2].erase("slow")
	split.append([1,-1,["cast_source","slow","form_projectile"]])
	t.check(not D.Proof.assess(chain,{"episodes":[split]}).unverified.is_empty(),"separate projectiles cannot share proof")
	var wrong := correct.duplicate(true)
	wrong[0][2][4] = "form_familiar"
	t.check([1,"form_projectile"] in D.Proof.assess(chain,{"episodes":[wrong]}).unverified,
		"identical direction and effect on a different kind of actor cannot pass")
	wrong = correct.duplicate(true)
	wrong[1][1] = -1
	t.check([2,"same_lineage"] in D.Proof.assess(chain,{"episodes":[wrong]}).unverified,"another emitter cannot supply the return")
	wrong = correct.duplicate(true)
	wrong[1][2][0] = "hit_source"
	t.check([2,"return_source"] in D.Proof.assess(chain,{"episodes":[wrong]}).unverified,"an early payoff cannot prove return")
	chain.then[0].when = "also_on_cast"
	wrong[1][2][0] = "cast_source"
	var separated := {"episodes":[[correct[0]],[wrong[1]]]}
	t.check([1,"same_cast"] in D.Proof.assess(chain,separated).unverified,"distinct casts cannot pay simultaneous promises")
	chain.cast_parts = "cycle_between_casts"
	t.check(D.Proof.assess(chain,separated).unverified.is_empty(),"sequential casts permit different episodes")
	var record := {"episodes":[[[1,-1,["cast_source","outward","form_sweep"]]]],"reversed":["1.reversed"]}
	var push := D.Actions.request(sketch(act("sweep","natural",["knock_away"])))
	t.check([1,"direction_reversed"] in D.Proof.assess(push,record).unverified,"a single good contact cannot excuse reversed contacts")
	var armor := act("area","natural",[],"protect")
	var twin := D.Actions.request(sketch(a,[after("on_return",b),after("on_return",armor,"first")]))
	var split_events := [[1,-1,correct[0][2],-1,0],[2,0,correct[1][2],-1,1],[3,0,["return_source","absorb","hero_absorb","form_area"],-1,2]]
	var missed := D.Proof.assess(twin,{"episodes":[split_events]})
	t.check([2,"same_event"] in missed.unverified and 2 not in missed.verified_parts,
		"causes from separate events cannot complete one promised response")
	split_events[2][4] = 1
	t.check(D.Proof.assess(twin,{"episodes":[split_events]}).unverified.is_empty(),"same physical source and occurrence")
	var outward := D.Actions.request(sketch(act("projectile","fly",["slow"],"nothing",{"copies":3,"toward":"against_movement"})))
	var lone := {"episodes":[[[1,-1,["cast_source","forward","slow","movement","form_projectile"]]]]}
	var lack: Array = D.Proof.assess(outward,lone).unverified
	t.check([1,"against_movement"] in lack and [1,"copies_3"] in lack,"a single forward hit cannot prove a backward fan")

func _panels() -> bool:
	await _new_visit(6)
	speaker.pretty_echo = true
	var hero := act("area","wear_on_hero",[],"protect",{"traits":["grow_when_blocking"]})
	var chain := sketch(hero,[after("on_block",act("area","stay_here",["slow"]))],{"cannot_do":["world_time"]})
	speaker.script_calls = calls(chain,"lasting")
	await _submit("Offline check of shield timing")
	if not await _await_offer("three decisions with causal proof"): return false
	var offer: Dictionary = s.current_offer()
	var evidence: Dictionary = offer.report.action_check
	t.check(evidence.verified_parts==[1,2] and evidence.unverified.is_empty(),"ordinary absorption grew the same form before issuing offer "+str(evidence))
	t.check(offer.spell.data.style.fit=="approximate" and "timing" in offer.spell.data.style.omissions,"declared impossibility cannot become a direct fit")
	t.check(speaker.handled and speaker.valid_request and speaker.largest_echo<65536 and speaker.requests==3 and not speaker.capabilities().verified,"offline native handles, strict schema, no live claim")
	print("ACTIONS responses=",speaker.shapes," bytes=",speaker.transmitted," evidence=",evidence)
	t.check("world_time" not in _labels() and "action_check" not in _labels(),"no tool labels in player chat")
	surface.find_child("Bind",true,false).pressed.emit()
	if not book.settled: return false
	surface.find_child("Skip",true,false).pressed.emit()
	shop.continue_btn.pressed.emit()
	await _frame()
	return game.game_state=="fight"

func _combat() -> bool:
	var arena := A.new(t)
	var first := act("projectile","fly",["slow"],"nothing",{"toward":"right"})
	var follow := act("familiar","seek",["hurt"],"nothing",{"toward":"only_struck_enemy"})
	var idea := sketch(first,[after("each_paid_hit",follow)])
	if not await arena.begin("actions/chase",{"compact":calls(idea)}): return false
	arena.rt.monitor = Witness.new()
	var target = arena.unit(1,Vector2.RIGHT*205)
	for i in 22: await arena.step()
	var other = arena.unit(2,Vector2.RIGHT*46)
	await arena.finish()
	var report := D.Proof.assess(D.Actions.request(idea),arena.rt.monitor.result())
	t.check(target.hp<100 and other.hp==100 and not arena.events("pursue").is_empty() and report.unverified.is_empty(),
		"same victim reached in actual wave after a nearer foe appeared "+str(report))
	return true

func _relative_size() -> bool:
	var maker := act("familiar","follow_behind",[],"nothing",{"traits":["larger"]})
	var emitted := act("projectile","fly",["hurt"],"nothing",{"toward":"right","traits":["smaller"]})
	var idea := sketch(maker,[after("when_parent_appears",emitted)])
	idea.figure.details[0].role = "head"
	var steps := calls(idea)
	steps[1][1].appearances = [{"kind":"reuse"}]
	steps[1][1].flourishes = ["ripples","confetti"]
	var a := A.new(t)
	if not await a.begin("actions/scale",{"compact":steps}): return false
	var target = a.unit(1,Vector2.RIGHT*130)
	await a.step()
	var view = a.wm.spell_view
	var big: Dictionary = view.frame_for(a.targets(1).front())
	var little: Dictionary = view.frame_for(a.targets(2).front())
	t.check(a.rt.spell.art.size()==1 and big.extent>1.8*little.extent and
		big.sockets.emit.distance_to(big.at)>little.sockets.emit.distance_to(little.at),
		"same drawing has distinct sizes and proportionate emission sockets")
	t.check(view.cues.any(func(c):return c.kind=="ripples") and not view.cues.any(func(c):return c.kind=="confetti"),
		"the emitter has its own visual event, no hit yet")
	for tick in 20: await a.step()
	t.check(target.hp<100 and view.cues.any(func(c):return c.kind=="confetti"),"second accent comes from a real combat event")
	var original = a.rt.spell
	var plain: Dictionary = original.source.duplicate(true)
	for b in plain.bodies:
		b.erase("art_extent")
		b.erase("cue")
	var same := Compiler.compile(plain,true)
	t.check(same.has("spell") and original.mechanics==same.spell.data.mechanics and same.spell.data.draw_key==original.draw_key and
		same.spell.data.bounds==original.bounds,"cosmetic changes alone do not alter power, seeds or game identity")
	plain.bodies[0].art_extent = 1000
	t.check(Compiler.compile(plain,true).get("code")=="ART_EXTENT","corrupt display size rejected independently of authoring")
	await a.finish()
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
	_wire()
	_separation()
	if not await _panels(): return false
	if not await _relative_size(): return false
	return await _combat()
