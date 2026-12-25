extends RefCounted
## Resolve the target from the arena as it is on acquisition, not at cast time.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

static func guide(order: String, contact := "locked") -> Dictionary:
	return {"kind":"guidance","order":order,"contact":contact}

static func staged(order: String) -> Dictionary:
	return V.piece("projectile","straight",V.touch(1,["damage"]),{"aim":"radial","duration":"lasting",
		"options":[X.stage(12,"dwell"),X.stage(30,"homing"),guide(order),X.cue("acquire","rays")]})

func _selection(t) -> void:
	var nearest := X.compose(staged("nearest"))
	var aimed := X.compose(staged("strongest").merged({"aim":"strongest"},true))
	var late := X.compose(staged("strongest"))
	var weak := X.compose(staged("weakest"))
	t.check(nearest.review.data.bounds.power==13 and aimed.review.data.bounds.power==14 and
		late.review.data.bounds.power==14 and weak.review.data.bounds.power==14,
		"launch and late HP selection cost one premium per application")
	var reordered: Dictionary = aimed.draft.duplicate(true)
	reordered.rules.reverse()
	var price := Compiler.compile(reordered,false)
	t.check(not price.has("code") and price.bounds.power==14,"HP premium independent of declaration order "+str(price.get("code","")))
	var w := World.new()
	for x in [7,3,1]:
		w.add(x,w.caster+Vector2(90,0),30)
	w.prepare()
	for mode in ["nearest","strongest","weakest","farthest"]:
		t.check(w.pick(w.caster,100,2,mode)==[-1,-3],"stable tie by serial "+mode)
	w.foes[1].hp = 2
	w.foes[7].hp = 12
	w.foes[3].pos.x += 4
	w.foes[7].pos.x += 7
	w.prepare()
	t.check(w.pick(w.caster,100,3,"weakest")==[-1,-7,-3] and w.pick(w.caster,100,1,"farthest")==[-7],
		"ordering uses current HP or current distance")
	var invalid := staged("nearest")
	invalid.options = [guide("nearest")]
	t.check(X.compose(invalid).feedback.code=="GUIDANCE","reject guidance with no guided leg")
	var payment := V.touch(2,["damage"])
	for path in ["bounce","homing_bounce"]:
		var part := V.piece("projectile",path,payment,{"aim":"radial"})
		var plan := X.compose(part)
		w = World.new()
		w.add(1,w.caster+Vector2(60,0))
		w.add(2,w.caster+Vector2(180,0))
		var rt := Runtime.new(plan.review,w)
		var shifted := false
		for n in 50:
			rt.step(n==0)
			if rt.events.any(func(e):return e.kind=="rebound"):
				shifted = true
				w.foes[2].pos.y += 72
				w.foes[2].previous = w.foes[2].pos
		t.check(shifted and w.foes[1].hp==93 and w.foes[2].hp==(93 if path=="homing_bounce" else 100),
			"only guided rebounds track after redirection "+path)
		rt.stop()

func run(t):
	_selection(t)
	for order in ["nearest","strongest","weakest","farthest"]:
		var a := A.new(t)
		if not await a.begin("X17/select-"+order,X.request(staged(order))): return false
		a.unit(1,Vector2(36,0),90)
		a.unit(2,Vector2(230,80),150)
		a.unit(3,Vector2(285,-80),70)
		a.unit(4,Vector2(240,-120),30)
		var target: int = {"nearest":3,"strongest":2,"weakest":4,"farthest":1}[order]
		var before := [0,90,150,70,30]
		for tick in 90:
			if tick==21:
				a.place(1,Vector2(342,0),false)
				a.place(3,Vector2(144,12),false)
			await a.step()
			if tick==30:
				t.check(a.rt.stats.damage==0 and a.ticks("acquire").is_empty() and a.targets(1)[0].lock==0,
					"passes initial bystander, no preselection during dwell")
			if tick==31:
				t.check(a.ticks("acquire")==[31] and a.events("acquire")[0].target==a.units[target].serial and
					a.wm.spell_view.cues.any(func(c):return c.kind=="rays"),"actual target and visible selection "+order)
		for key in a.units:
			t.check(a.units[key].hp==before[key]-(12 if key==target else 0),"only selected target pays "+order+" "+str(key))
		await a.finish()
		await t.process_frame
	return true
