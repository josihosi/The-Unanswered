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

func _recipients(t) -> void:
	var source := V.piece("projectile","straight",V.touch(1,["slow"]),{"aim":"radial"})
	for aim in ["same_foe","another_foe"]:
		var pursuit := V.piece("companion","homing",V.touch(2,["damage"]),{"aim":aim,
			"options":[{"kind":"delay","ticks":6}]})
		t.check(X.compose(pursuit).feedback.code=="FOLLOWUP_TARGET","a cast has no previous recipient")
		var design := X.compose(source,[V.child("on_hit",pursuit)])
		if not design.ok:
			t.check(false,"compile bounded recipient "+str(design.feedback))
			continue
		var tampered: Dictionary = design.draft.duplicate(true)
		tampered.rules[2].actions[0].exclude = aim=="same_foe"
		t.check(Compiler.compile(tampered).get("code")=="FOLLOWUP_FRAME","forged recipient exclusions are refused")
		for lost in [false,true]:
			var w := World.new()
			w.add(1,w.caster+Vector2(60,0),100)
			var rt := Runtime.new(design.review,w)
			var first := false
			var hits := []
			for n in 88:
				rt.step(n==0)
				for e in rt.events:
					if e.kind=="hit" and e.payload==1 and not first:
						first = true
						w.add(2,e.pos,100) # a closer, unaffected decoy
						w.foes[1].pos += Vector2(30,50)
						w.foes[1].previous = w.foes[1].pos
						if lost: w.foes[1].hp = 0
					if e.kind=="follow_hit": hits.append([e.source,e.target])
			var expected := [] if lost and aim=="same_foe" else [[1,1 if aim=="same_foe" else 2]]
			t.check(first and hits==expected and rt.fault=="" and rt.evidence.has("2."+aim)==(not expected.is_empty()),
				"original serial survives delay, target movement and loss "+str([aim,lost,hits,rt.fault]))
			t.check(w.foes[2].hp==(100 if aim=="same_foe" else 93),"no borrowed payment")
			rt.stop()
	var w := World.new()
	var lock := V.piece("projectile","homing",V.touch(2,["damage"]),{"options":[guide("nearest")]})
	w.add(1,w.caster+Vector2(50,0),1)
	w.add(2,w.caster+Vector2(120,0),40)
	var rt := Runtime.new(X.compose(lock).review,w)
	for tick in 64: rt.step(tick==0)
	t.check(rt.stats.kills==1 and not w.targetable(1) and w.foes[2].hp==40,"locked pursuit cannot acquire a bystander after a kill")
	rt.stop()

func _relay(t) -> bool:
	var relay := V.piece("projectile","relay",V.touch(3,["slow"]),{"duration":"lasting"})
	var finish := V.piece("field","fixed",V.touch(1,["damage"]),{"aim":"radial"})
	var burst := [V.child("on_last_hit",finish)]
	var plan := X.compose(relay,burst)
	if not plan.ok:
		t.check(false,"relay chain "+str(plan.feedback))
		return false
	for count in [1,3]:
		var a := A.new(t)
		if not await a.begin("R01/transfer-"+str(count),X.request(relay,burst)): return false
		for j in count: a.unit(j+1,Vector2(54+64*j,0))
		for tick in 108: await a.step()
		var links := a.events("handoff")
		var chain := a.events("hit").filter(func(h): return h.payload==1)
		t.check(chain.size()==count and links.size()==count-1 and a.rt.stats.damage==(12 if count==3 else 0),
			"last hit depends on three real recipients "+str([chain,links]))
		if count==3 and links.size()==2:
			t.check(links[0].id==links[1].id and links[0].source==a.units[1].serial and
				links[0].target==a.units[2].serial and links[1].source==a.units[2].serial and links[1].target==a.units[3].serial and
				links[1].tick-links[0].tick>12 and a.rt.evidence.has("1.handoff"),"same object passes through three different foes")
		if count==1: t.check(not a.rt.evidence.has("1.handoff"),"an attempted relay cannot prove transfer")
		await a.finish()
		await t.process_frame
	return true

func run(t):
	_selection(t)
	_recipients(t)
	if not await _relay(t): return false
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
