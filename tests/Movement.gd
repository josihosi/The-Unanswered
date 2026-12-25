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

func run(t):
	_direction(t)
	var a := A.new(t)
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
