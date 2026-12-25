extends RefCounted
## Offline compositions through the actual prayer, equip and combat path.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")

static func compose(part: Dictionary, reactions := [], links := [], timing := "invoke") -> Dictionary:
	var sketch := D.edit(Compiler.blank(),{},0,"sketch",V.sketch(timing),{})
	return D.edit(sketch.draft,sketch.plan,1,"compose",V.behavior(part,reactions,links),{})

static func request(part: Dictionary, reactions := [], links := []) -> Dictionary:
	return {"compact":V.steps(V.sketch(),V.behavior(part,reactions,links))}

static func cue(when: String, pattern: String) -> Dictionary:
	return {"kind":"cue","when":when,"pattern":pattern,"pose":"action"}

static func stage(age: int, move: String) -> Dictionary:
	return {"kind":"then","age":age,"motion":move}

static func attach(to: String) -> Dictionary:
	return {"kind":"attach","to":to}

func _closed(t) -> void:
	var first := V.piece("projectile","straight",V.touch(1,["damage"]))
	for opts in [[attach("source")],[attach("owner"),attach("owner")],
			[{"kind":"delay","ticks":0}],[stage(24,"return"),stage(30,"dwell")],
			[stage(90,"return")],[stage(18,"dwell"),stage(12,"return")],
			[stage(12,"dwell"),stage(24,"homing"),stage(36,"return")],
			[cue("catch","rain")],[cue("hit","script")]]:
		var bad := compose(first.merged({"options":opts},true))
		t.check(not bad.ok and not bad.has("draft"),"reject invalid options atomically "+str(opts))
	var plain := compose(first)
	var painted := compose(first.merged({"options":[cue("spawn","rays")]},true))
	t.check(plain.ok and painted.ok and plain.review.data.id!=painted.review.data.id and
		plain.review.data.mechanics==painted.review.data.mechanics and plain.review.data.bounds==painted.review.data.bounds,
		"cosmetic cues preserve mechanical identity and power")
	var tamper: Dictionary = painted.draft.duplicate(true)
	tamper.bodies[0].cue.pattern = "custom"
	t.check(Compiler.compile(tamper).get("code")=="OPTION","compiled records validate visual fields again")
	var plan := compose(first.merged({"options":[stage(18,"homing"),stage(30,"return")]},true))
	t.check(plan.ok and plan.review.data.bounds.requests==1 and
		plan.feedback.compiled.triggers[1].recipient=="enemy" and plan.feedback.compiled.forms[0].shape.radius==9,
		"compiled facts include actual recipient, sensor and guided request")

func run(t):
	_closed(t)
	var a := A.new(t)
	var out := V.piece("projectile","straight",V.touch(1,["damage"]),{"aim":"radial",
		"options":[stage(18,"dwell"),stage(30,"return"),cue("turn","ripples")]})
	var leaf := V.piece("field","fixed",V.touch(1,["slow"]),{"aim":"radial",
		"options":[cue("spawn","confetti")]})
	if not await a.begin("X01/legs",request(out,[V.child("on_return",leaf,{"kind":"accent","shape":"arc","palette":"jade"})])): return false
	a.unit(1,Vector2(100,0))
	a.unit(2,Vector2(0,42))
	a.unit(3,Vector2(230,0))
	var hold := Vector2.ZERO
	for tick in 64:
		await a.step()
		if tick==18 and a.targets(1): hold = a.targets(1)[0].pos
		if tick==30:
			t.check(hold==a.origin+Vector2(117,0) and a.targets(1)[0].pos==hold,"18 outward ticks and 12 still ticks")
			t.check(a.wm.spell_view.cues.any(func(c):return c.kind=="ripples") and
				a.wm.spell_view.poses[a.targets(1)[0].id].track=="action","turn activates authored pose and visual")
	t.check(a.ticks("stage")==[18,30] and a.ticks("return").size()==1 and
		a.ticks("spawn")==[0,a.ticks("return")[0]],"reaction waits for physical return")
	t.check(a.units[1].hp==88 and a.units[2].hp==100 and a.units[3].hp==100 and a.ticks("slow").size()==1,
		"outward hit and separate return effect")
	t.check(a.wm.spell_view.cues.any(func(c):return c.kind=="confetti") and a.rt.spell.art[1].palette=="jade",
		"event accent and independent secondary palette")
	t.check("pause" in str(Lines.timeline(a.rt.spell)),"player details list dwell timing")
	await a.finish()
	await t.process_frame
	var leader := V.piece("projectile","straight",V.PASSIVE,{"aim":"radial"})
	var motif: Dictionary = V.sketch("invoke","ellipse","fly","violet",[V.detail("wing","taper","upper_pair","flap")]).figure
	motif.kind = "figure"
	var rider := V.piece("field","fixed",V.touch(3,["damage"],"storm","repeat"),{"aim":"radial",
		"options":[attach("victim_only"),{"kind":"delay","ticks":12},cue("hit","rain")]})
	if not await a.begin("X02/victim",request(leader,[V.child("on_touch",rider,motif)])): return false
	a.unit(1,Vector2(65,0))
	a.unit(2,Vector2(68,26))
	for tick in 55:
		if tick==15: a.place(1,Vector2(90,34))
		if tick==25: a.place(1,Vector2(100,38))
		await a.step()
		if tick==30:
			t.check(a.targets(2).size()==1 and a.targets(2)[0].pos==a.units[1].global_position,"tracks current subject after delay")
			t.check(a.wm.spell_view.cues.any(func(c):return c.kind=="rain"),"hit creates the requested effect")
	var times := a.ticks("hit")
	t.check(times.size()==3 and times[0]==a.ticks("spawn")[1]+1 and times[0]>=18 and
		times[1]-times[0]==12 and times[2]-times[1]==12,"delayed strikes at priced intervals "+str(times))
	t.check(a.units[1].hp==88 and a.units[2].hp==100 and a.rt.spell.art[1].motion=="fly" and
		a.rt.spell.art[1].parts[1].pose=="flap","neighbor untouched and independent fitted animated motif")
	await a.finish()
	await t.process_frame
	var companion := V.piece("companion","straight",V.PASSIVE,{"aim":"radial","duration":"lasting"})
	var aura := V.piece("field","fixed",V.touch(2,["damage"]),{"size":"small","aim":"radial",
		"options":[attach("source")]})
	if not await a.begin("X03/source",request(companion,[V.child("after_half_second",aura)])): return false
	a.unit(1,Vector2(280,0))
	a.unit(2,Vector2(0,20))
	for tick in 58: await a.step()
	t.check(a.ticks("spawn")==[0,30] and a.targets(2)[0].pos==a.targets(1)[0].pos and
		a.units[1].hp<100 and a.units[2].hp==100,"source frame travels with its maker")
	a.rt.retire(a.targets(1)[0].id)
	await a.step()
	t.check(a.targets(2).is_empty(),"loss of a source retires its attached body")
	await a.finish()
	return true
