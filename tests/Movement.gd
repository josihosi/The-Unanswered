extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Branch := preload("res://tests/Choices.gd")
const U := preload("res://tests/Utility.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")

static func pair() -> Dictionary:
	var a := Branch.pulse(["damage"],[Branch.guard("approaching")])
	var b := Branch.pulse(["slow"],[Branch.guard("retreating")])
	return X.request(a,[V.child("on_cast",b,"crescent")])

func _direction(t) -> void:
	var call: Dictionary = pair().compact[1][1]
	var preview := X.compose(call.main,call.reactions)
	if not preview.ok:
		t.check(false,"directional cast "+str(preview.feedback))
		return
	for motion in [Vector2.ZERO,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:
		for side in [Vector2.RIGHT,Vector2.LEFT]:
			var w := World.new()
			w.before = w.caster-motion*2
			w.add(1,w.caster+side*55)
			w.foes[1].previous += side*4
			w.add(2,w.caster-side*95)
			w.heading = -side
			var rt := Runtime.new(preview.review,w)
			for i in 4: rt.step(i==0)
			t.check((rt.stats.slow>0)==(motion==-side) and (rt.stats.damage>0)==(motion==side) and
				rt.stats.casts==int(motion.x!=0) and rt.fault=="","movement vs foe "+str([motion,side]))
	var empty := World.new()
	var engine := Runtime.new(preview.review,empty)
	empty.before = empty.caster-Vector2.RIGHT
	engine.step(true)
	t.check(engine.stats.casts==0 and engine.ready_at==0,"movement alone is not approach")

func _emission_direction(t) -> void:
	# Delay both the movement and the first direction test until a timer
	# expires. No earlier cast check may seed the per-tick direction cache.
	for guard in ["approaching","retreating"]:
		var anchor := V.piece("field","fixed",V.PASSIVE,{"aim":"radial","duration":"lasting"})
		var child := Branch.pulse(["damage"],[Branch.guard(guard)])
		var spell := X.compose(anchor,[V.child("after_half_second",child)])
		t.check(spell.ok,"timed conditional emission "+guard)
		if not spell.ok: continue
		for motion in [Vector2.ZERO,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:
			var w := World.new()
			w.add(1,w.caster+Vector2.RIGHT*35)
			var engine := Runtime.new(spell.review,w)
			for i in 35:
				if i==30: w.caster += motion*3
				engine.step(i==0)
			var charged: bool = motion==(Vector2.RIGHT if guard=="approaching" else Vector2.LEFT)
			t.check(engine.stats.casts==1 and (w.foes[1].hp<100)==charged and engine.fault=="",
				"condition uses movement on the check tick "+str([guard,motion]))
			engine.stop()

func _backtrack(a) -> bool:
	var t = a.t
	var part := U.part({"kind":"backtrack","distance":150})
	part.duration = "medium"
	var compiled := X.compose(part)
	t.check(compiled.ok and compiled.review.data.bounds.travel==150 and compiled.review.data.cooldown*35>=150*60,
		"backtracking pays the movement budget before launch")
	if not compiled.ok: return false
	var w := World.new()
	w.add(1,w.caster+Vector2(70,0))
	var rt := Runtime.new(compiled.review,w)
	for i in 75:
		w.caster += Vector2.RIGHT*3
		rt.step(i==74)
	t.check(rt.owner_path.size()==60 and rt.stats.casts==1,"the route can never exceed one second")
	for i in 70: rt.step(false)
	t.check(absf(rt.stats.travel-150)<0.001 and w.caster==World.ARENA.get_center()+75*Vector2.RIGHT,
		"long routes stop at exactly the paid distance")
	rt.stop()
	t.check(rt.owner_path.is_empty() and not rt.has_route,"paths do not cross wave boundaries")
	w = World.new()
	w.add(1,w.caster+Vector2(70,0))
	rt = Runtime.new(compiled.review,w)
	for i in 14:
		w.caster += Vector2.RIGHT*2
		rt.step(i==13)
	t.check(rt.exchange(1),"walk followed by a real position swap")
	var end := w.caster
	for tick in 9: rt.step(false)
	t.check(w.caster==end and rt.stats.travel==0,"no rewinding a teleport through the arena")
	rt.stop()
	if not await a.begin("direction/backtrack",X.request(part)): return false
	var stats: Dictionary = a.game.player_stats
	stats.dodge = 0
	var hp: float = stats.hp
	var wallet: int = stats.materials
	await a.step()
	t.check(a.rt.stats.casts==0 and a.rt.ready_at==0 and a.ticks("waiting")==[0],"no payment without a path")
	var walked := [a.main.player.global_position]
	for key in ["move_right","move_up"]:
		Input.action_press(key)
		for i in 10:
			await a.step()
			walked.append(a.main.player.global_position)
		Input.action_release(key)
	a.press()
	await a.step()
	walked.pop_back()
	walked.reverse()
	for i in 24:
		if i==4: U.shoot(a,3)
		await a.step()
	var route: Array = a.events("backtrack").map(func(e):return e.pos)
	t.check(route==walked and a.rt.evidence.has("1.backtrack"),"actual L-shaped walk in reverse, including the corner")
	t.check(a.main.player.global_position==a.origin and stats.hp==hp-3 and stats.materials==wallet,
		"the player remains vulnerable and keeps their inventory")
	a.span += 24
	await a.finish()
	await t.process_frame
	return true

func _emission(a) -> bool:
	var t = a.t
	var courier := V.piece("companion","follow_behind",V.PASSIVE,{"aim":"movement","duration":"lasting"})
	var bubble := V.piece("field","fixed",V.touch(1,["slow"]),
		{"size":"small","aim":"radial","options":[X.attach("source")]})
	var independent := X.compose(courier,[V.child("on_cast",bubble)])
	t.check(not independent.ok and independent.feedback.code=="ATTACH_SOURCE","independent casts cannot attach to nonexistent parents")
	bubble.options = []
	var unused := X.compose(courier,[V.child("on_cast",bubble)])
	t.check(not unused.ok and unused.feedback.code=="UNUSED_BODY" and "on_spawn" in unused.feedback.hint,
		"an independent sibling is not a use for the courier")
	bubble.options = [X.attach("source")]
	if not await a.begin("direction/carried",X.request(courier,[V.child("on_spawn",bubble,"arc")])): return false
	Input.action_press("move_right")
	for i in 20: await a.step()
	Input.action_release("move_right")
	var born: Array = a.events("spawn")
	if born.size()!=2:
		t.check(false,"parent and carried field must both spawn")
		return false
	var actor: Dictionary = a.rt.bodies[born[0].id]
	var field: Dictionary = a.rt.bodies[born[1].id]
	t.check(born[0].tick==born[1].tick and born[1].parent==actor.id and field.frame==actor.id and
		actor.pos==field.pos and actor.pos.x<a.main.player.global_position.x-68 and
		"76 px behind" in str(Lines.timeline(a.rt.spell)),"a birth emission rides its parent behind the player")
	var touched = a.unit(1,actor.pos-a.origin+Vector2.LEFT*12)
	var clear = a.unit(2,a.main.player.global_position-a.origin+Vector2.RIGHT*16)
	for i in 5: await a.step()
	t.check(touched.slow_factor<1 and clear.slow_factor==1.0 and a.rt.stats.slow>0,
		"the follower's field only reaches a foe near the follower")
	await a.finish()
	await t.process_frame
	var group := V.piece("companion","fixed",V.PASSIVE,{"aim":"radial","copies":3,
		"options":[{"kind":"placement","offset":144,"spacing":"circle"}]})
	if not await a.begin("direction/children",X.request(group,[V.child("on_spawn",bubble,"arc")])): return false
	for i in 3: a.unit(i+1,Vector2.RIGHT.rotated(TAU*i/3)*144)
	for i in 5: await a.step()
	var parents := {}
	for item in a.events("spawn"):
		if item.type==1: parents[item.id] = item.pos
		elif item.type==2 and parents.get(item.parent)==item.pos: parents.erase(item.parent)
	t.check(parents.is_empty() and a.ticks("spawn").size()==6 and a.ticks("slow").size()==3,
		"one origin, one child and one payment per actual parent")
	await a.finish()
	await t.process_frame
	return true

func _reclaim(t) -> bool:
	var parent := V.piece("field","fixed",V.touch(1,["slow"]),{"aim":"radial","duration":"lasting"})
	var child := V.child("on_reclaim",Branch.pulse(["damage"]),"wedge")
	var invalid := parent.duplicate(true)
	invalid.form.path = "follow_owner"
	t.check(not X.compose(invalid,[child]).ok,"cannot immediately pick up an attached object")
	for walk in [false,true]:
		var a := A.new(t)
		if not await a.begin("recover/"+str(walk),X.request(parent,[child])): return false
		var foe = a.unit(1,Vector2(0,48))
		await a.step()
		for key in ["move_right","move_left"]:
			if walk: Input.action_press(key)
			for i in 31: await a.step()
			if walk: Input.action_release(key)
			if key=="move_right":
				t.check(a.ticks("reclaim").is_empty() and a.targets(1).size()==1 and foe.hp==100,
					"neither standing on creation nor leaving a field triggers a pickup")
		t.check((foe.hp<100)==walk and a.events("reclaim").size()==int(walk) and a.targets(1).is_empty()==walk,
			"the player must return and actually consume the object to activate the child")
		await a.finish()
	return true

func _site(t) -> bool:
	var source := V.piece("companion","fixed",V.touch(1,["slow"]),{"aim":"cursor",
		"options":[{"kind":"placement","offset":180,"spacing":"normal"}]})
	var child := Branch.pulse(["damage"],[Branch.guard("source_clear")])
	for occupied in [true,false]:
		var a := A.new(t)
		if not await a.begin("clear/"+str(occupied),X.request(source,[V.child("after_half_second",child)])): return false
		var foe = a.unit(1,Vector2(210 if occupied else 20,0))
		for i in 31: await a.step()
		t.check(a.targets(2).is_empty()==occupied,"check the emitting site, independent of proximity to the hero")
		a.place(1,Vector2(210,0),false)
		for i in 5: await a.step()
		t.check((foe.hp<100)!=occupied,"only a field created at a clear location greets the later arrival")
		await a.finish()
	return true

func run(t):
	if not await _reclaim(t) or not await _site(t): return false
	_direction(t)
	_emission_direction(t)
	var a := A.new(t)
	if not await _emission(a): return false
	if not await _backtrack(a): return false
	for action in ["move_right","move_left"]:
		if not await a.begin("direction/"+action,pair()): return false
		var foe = a.unit(1,Vector2(62,0))
		Input.action_press(action)
		for j in 3: await a.step()
		Input.action_release(action)
		t.check(a.rt.stats.casts==1 and (foe.hp<100)==(action=="move_right") and
			(foe.slow_factor<1)==(action=="move_left") and a.ticks("spawn")==[0],
			"distinct direction changes actual arena effect "+action)
		await a.finish()
		await t.process_frame
	var away := U.part({"kind":"dash","distance":90})
	away.aim = "away"
	if not await a.begin("direction/escape",X.request(away)): return false
	await a.step()
	t.check(a.rt.stats.casts==0 and a.rt.ready_at==0,"no nearest foe for an escape")
	a.unit(1,Vector2(95,0))
	a.press()
	for tick in 9: await a.step()
	t.check(a.main.player.global_position==a.origin+Vector2.LEFT*90 and a.rt.stats.travel==90 and
		"away from nearest foe" in str(Lines.timeline(a.rt.spell)),"reverse launch direction moves player away from actual foe")
	await a.finish()
	await t.process_frame
	var placement := {"kind":"placement","offset":144,"spacing":"circle"}
	var part := V.piece("field","fixed",V.touch(1,["slow"]),
		{"aim":"radial","copies":3,"size":"small","options":[placement]})
	if not await a.begin("direction/formation",X.request(part)): return false
	var center = a.unit(4,Vector2(0,20))
	for i in 3: a.unit(i+1,Vector2.RIGHT.rotated(TAU*i/3)*144)
	for j in 6: await a.step()
	t.check(center.slow_factor==1.0 and a.ticks("slow").size()==3 and
		a.events("spawn").all(func(e):return absf(e.pos.distance_to(a.origin)-144)<0.01),
		"spaced satellites affect their own areas and leave the middle open")
	await a.finish()
	await t.process_frame
	return true
