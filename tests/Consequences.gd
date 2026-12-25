extends RefCounted
## Outcomes depend on actual arena events, not the presence of an option.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const B := preload("res://tests/Choices.gd")
const U := preload("res://tests/Utility.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Proof := preload("res://scripts/spells/SpellEvidence.gd")

func _wall(a: A) -> bool:
	var t = a.t
	var force := {"kind":"force","distance":30}
	var pulse := B.pulse(["push"],[force])
	var extra := V.child("on_slam",B.pulse(["damage"],[X.attach("victim_only")]),"wedge")
	var base := X.compose(pulse,[extra])
	if not base.ok:
		t.check(false,"wall receipt "+str(base.feedback))
		return false
	t.check(Proof.features(base.draft).has("slam") and not Proof.features(base.draft).has("wall_impact") and
		base.review.data.bounds.damage==12 and base.review.data.bounds.forced==30,
		"price the conditional payload and impulse without claiming projectile collision")
	var fake: Dictionary = base.draft.duplicate(true)
	fake.payloads[0].effects = [{"kind":"slow","duration":12,"amount":20}]
	t.check(Compiler.compile(fake).get("code")=="NO_FORCE","a forged payload cannot fund a wall event")
	t.check(X.compose(B.pulse(["damage"]),[extra]).feedback.code=="NO_FORCE" and
		X.compose(B.pulse(["stun"],[force])).feedback.code=="NO_FORCE" and
		not X.compose(B.pulse(["push"],[{"kind":"force","distance":31}])).ok,
		"displacement and wall reactions require a real bounded force")
	for mode in ["edge","clear","already","boss"]:
		if not await a.begin("reaction/"+mode,X.request(pulse,[extra])): return false
		a.origin = Vector2(640 if mode=="clear" else 1214,390)
		a.main.player.global_position = a.origin
		var foe = a.unit(1,Vector2({"already":60,"boss":32}.get(mode,50),0),100,mode=="boss")
		var initial: Vector2 = foe.global_position
		for i in 12: await a.step()
		var bumped: bool = mode=="edge"
		t.check(a.ticks("slam").size()==int(bumped) and a.ticks("wall").is_empty() and
			a.ticks("spawn").size()==1+int(bumped) and a.rt.evidence.has("-1.slam")==bumped and
			foe.hp==(88 if bumped else 100),"only new ordinary wall impact has a follow-up "+mode)
		var shift: int = {"clear":30,"edge":10,"already":0,"boss":0}[mode]
		t.check(foe.global_position==initial+Vector2.RIGHT*shift and a.rt.stats.displacement==shift,
			"displacement uses the actual clamped position "+mode)
		if bumped:
			t.check(a.events("slam")[0].pos==foe.global_position and a.events("spawn")[1].pos==foe.global_position,
				"secondary field starts at the displaced foe")
		await a.finish()
		await t.process_frame
	var corner := World.new()
	corner.caster = World.ARENA.end-Vector2(52,52)
	corner.before = corner.caster
	corner.add(1,World.ARENA.end-Vector2(21,21))
	var rt := Runtime.new(base.review,corner)
	var count := 0
	for tick in 8:
		rt.step(tick==0)
		count += rt.events.filter(func(e):return e.kind=="slam").size()
	t.check(count==1 and corner.foes[1].hp==88 and rt.stats.damage==12,"a diagonal corner is one impact")
	rt.stop()
	return true

func _barrier(a: A) -> bool:
	var t = a.t
	var shield := U.part({"kind":"barrier","hp":8})
	var effect := V.child("on_first_block",B.pulse(["slow"]),"diamond")
	t.check(X.compose(B.pulse(["damage"]),[effect]).feedback.code=="NO_BLOCK","no fabricated block")
	for blocked in [false,true]:
		if not await a.begin("reaction/absorb-"+str(blocked),X.request(shield,[effect])): return false
		var foe = a.unit(1,Vector2(44,0))
		a.game.player_stats.dodge = 0
		await a.step()
		for i in 8:
			if blocked and i in [1,3]: U.shoot(a,4)
			await a.step()
		t.check(a.ticks("absorb").size()==2*int(blocked) and a.ticks("spawn").size()==1+int(blocked) and
			a.ticks("slow").size()==int(blocked) and (foe.slow_factor<1)==blocked,
			"first absorbed loss emits one response despite two paid hits "+str([blocked,a.ticks("absorb"),a.ticks("spawn"),a.ticks("slow"),foe.slow_factor]))
		await a.finish()
		await t.process_frame
	return true

static func ramp(on: String, stat: String, levels := 2) -> Dictionary:
	return {"kind":"ramp","on":on,"stat":stat,"levels":levels}

func _progress(a: A) -> bool:
	var t = a.t
	var orb := V.piece("projectile","return",V.touch(1,["slow"]),
		{"aim":"radial","duration":"brief","options":[ramp("return","speed")]})
	var no_return := orb.duplicate(true)
	no_return.form.path = "straight"
	t.check(not X.compose(no_return).ok,"straight shots cannot earn a return bonus")
	for invalid in [ramp("return","speed",4),ramp("absorb","speed"),ramp("return","radius"),ramp("catch","speed")]:
		t.check(not X.compose(orb.merged({"options":[invalid]},true)).ok,"bounded and producible growth "+str(invalid))
	var fixed := X.compose(orb.merged({"options":[]},true))
	var rising := X.compose(orb)
	if not rising.ok:
		t.check(false,"progression rejected "+str(rising.feedback))
		return false
	t.check(rising.review.data.bounds.power==fixed.review.data.bounds.power+4 and
		rising.review.data.bounds.applications==fixed.review.data.bounds.applications,
		"price the maximum two levels in advance with unchanged hit caps")
	if not await a.begin("reaction/accelerate",X.request(orb)): return false
	a.unit(1,Vector2(72,0))
	var speeds := []
	for cast in 4:
		if cast:
			while a.rt.tick<a.rt.ready_at-1: await a.step()
			a.press()
		await a.step()
		var before: Vector2 = a.targets(1)[0].pos
		await a.step()
		speeds.append(roundi(before.distance_to(a.targets(1)[0].pos)*600))
		for i in 48: await a.step()
	t.check(speeds.size()==4 and abs(speeds[0]-3900)<4 and abs(speeds[1]-4485)<4 and
		abs(speeds[2]-5070)<4 and speeds[3]==speeds[2],"measured velocity increases only to paid ceiling "+str(speeds))
	t.check(a.ticks("return").size()==4 and a.ticks("accelerate").size()==3 and a.rt.gains=={1:2} and
		a.rt.evidence.has("1.accelerate") and a.ticks("slow").size()==4,
		"physical return powers later casts, no extra applications")
	a.span += 3*a.rt.spell.cooldown
	await a.finish(4)
	a.main._on_wave_ended()
	t.check(a.rt.gains.is_empty(),"no gains are retained into another wave")
	a.main.shop.continue_btn.pressed.emit()
	await t.process_frame
	var ward := V.piece("field","follow_owner",V.touch(2,["slow"]),{"aim":"radial","size":"small",
		"options":[{"kind":"barrier","hp":12},ramp("absorb","radius")]})
	t.check(X.compose(ward.merged({"contact":V.PASSIVE},true)).feedback.code=="UNUSED_RADIUS",
		"radius growth must affect a real sensor")
	for hits in [0,1,3]:
		if not await a.begin("reaction/growth-"+str(hits),X.request(ward)): return false
		a.game.player_stats.dodge = 0
		var foe = a.unit(1,Vector2(94,0))
		var outside = a.unit(2,Vector2(108,0))
		for i in 12:
			if i in [2,5,8] and a.ticks("absorb").size()<hits: U.shoot(a,4)
			await a.step()
		t.check(a.ticks("grow").size()==mini(hits,2) and (foe.slow_factor<1)==(hits>=2) and
			outside.slow_factor==1.0 and a.rt.stats.blocked==4*hits and a.rt.stats.damage==0,
			"actual absorption grows field into one distant foe without enlarging shield HP "+str(hits))
		await a.finish()
		await t.process_frame
	return true

func run(t):
	var a := A.new(t)
	if not await _wall(a): return false
	if not await _barrier(A.new(t)): return false
	return await _progress(A.new(t))
