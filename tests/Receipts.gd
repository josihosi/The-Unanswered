extends RefCounted
## Privacy, provenance, admission and stream integrity for the opt-in recorder.
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Log := preload("res://tests/CombatLog.gd")
const Review := preload("res://tests/CombatReplay.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Strict := preload("res://scripts/spells/StrictJson.gd")

func run(t):
	var hero = t.main.player
	var arena := Vector2(264.713,201.4)
	hero.point_at_world(arena)
	var viewport = hero.get_viewport()
	var initial: Transform2D = viewport.canvas_transform
	for delta in [Vector2(0,3.586),Vector2(-0.067,0.055),Vector2(-200,96)]:
		viewport.canvas_transform = initial.translated(delta)
		t.check(hero.aim_position()==arena,"world input survives camera motion and shake")
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(405,321)
	viewport.push_input(mouse,true)
	t.check(hero.aim_position().is_equal_approx(viewport.canvas_transform.affine_inverse()*mouse.position),
		"physical motion retakes control and aims under the visible cursor")
	viewport.canvas_transform = initial
	hero._sync_stats()
	t.check(not hero.world_target.is_finite(),"no previous aim on a new wave")
	var shot := V.piece("projectile","homing",V.touch(2,["damage","slow"]))
	var c := X.compose(shot)
	if not c.ok: return false
	var d: Dictionary = c.review.data
	var record := Log.new()
	for path in ["/tmp/test","../other","a/b","a.b","😀","", "a".repeat(49)]:
		t.check(not record.open(path),"reject a non-label")
	for route in [["offline-open-control","gpt-6-luna",0,false],["live-prayer","OFFLINE",3,true],
			["live-smoke","gpt-6-luna",0,true],["live-prayer","gpt-6-luna",3,false],
			["unknown","OFFLINE",0,false]]:
		t.check(not record.start(route[0],route[1],route[2],route[3],7,d),"closed origin")
	t.check(record.start("offline-open-control","OFFLINE",0,false,7,d),"offline route can record")
	var w := World.new()
	w.add(1,w.caster+Vector2.RIGHT*60)
	var rt := Runtime.new(c.review,w)
	var seen := []
	for i in 96:
		rt.step(i==0)
		for e in rt.events:
			e.text = "private-text"
			e.unexpected = "private-extra"
			e.bank = "private-value"
			seen.append(e.kind)
		record.sample(rt)
		record.sample(rt)
	rt.stop()
	t.check(record.complete(rt),"a closed fight covers every tick starting from zero")
	var facts := record.result(rt)
	var body := JSON.stringify(record.manifest.merged(facts),"",true,true)
	t.check(not "private-" in body and seen.size()>0 and facts.ticks==96 and facts.stats.damage>0 and
		facts.event_counts.spawn==1 and facts.event_counts.cast==1,"one sample per tick, closed numeric fields only")
	var read := Strict.decode(body.to_utf8_buffer(),Log.LIMIT,true)
	if not read.ok: return false
	t.check(Review.validate(read.value).has("spell"),"checked design recompiles identically")
	for patch in [{"format":1000},{"engine":"different"},{"model":"other"},{"route":"live-prayer"},
			{"aims":""},{"aims":null},{"aims":"z".repeat(64)},{"positions":"bad"},{"events":0},
			{"identity":d.mechanics},{"topology":""},{"requests":1},{"wave":3},{"source":{"code":"unknown"}},
			{"stopped":false},{"fault":"TEST"},{"upgrades":[null]},{"upgrades":[{"id":true,"field":"damage"}]},
			{"upgrades":[{"id":1,"field":"damage"}]},{"upgrades":[{"id":1,"field":"damage","text":"foreign"}]}]:
		t.check(Review.validate(read.value.merged(patch,true)).is_empty(),"malformed record fails "+str(patch.keys()))
	# Retain a bounded sample while comparing every tick, including late data.
	var first := Log.new()
	var second := Log.new()
	var fake := {"events":[],"tick":-1,"stopped":false,"stats":{},"fault":"","evidence":{},"world":w,"bodies":{}}
	for sequence in [[1,2],[0,2],[0,1,0,1,2],[0,1]]:
		var missed := Log.new()
		var probe := fake.duplicate()
		for at in sequence:
			probe.tick = at
			missed.sample(probe)
		probe.tick = 2
		probe.stopped = true
		t.check(not missed.complete(probe),"reject skipped, late, reordered or truncated recording "+str(sequence))
	for i in 500:
		fake.tick += 1
		fake.events = [{"kind":"slow","id":i+1,"amount":10}]
		first.sample(fake)
		if i==499:
			fake.events[0].amount = 15
			w.caster.x += 1
			w.aim = Vector2.UP if w.aim!=Vector2.UP else Vector2.DOWN
		second.sample(fake)
	t.check(first.samples.size()==12 and first.occurrences.slow==500 and first.samples==second.samples and
		first.result(fake).events!=second.result(fake).events,"a late change outside the review samples is detected")
	t.check(first.result(fake).positions!=second.result(fake).positions,"position hash covers every simulation tick")
	t.check(first.result(fake).aims!=second.result(fake).aims,"world aim fingerprints include the last tick")
	var close := Log.new()
	var far := Log.new()
	w.aim = Vector2.RIGHT
	w.focus = w.caster+Vector2.RIGHT*85
	close.sample(fake)
	w.focus = w.caster+Vector2.RIGHT*210
	far.sample(fake)
	t.check(close.result(fake).aims!=far.result(fake).aims,"equal bearings at different cursor distances are distinct inputs")
	fake.stopped = true
	fake.tick += 1
	fake.events = [{"kind":"recovery","amount":7.000001096038151}]
	first.sample(fake)
	var late := first.samples.back() as Dictionary
	t.check(first.occurrences.get("recovery",0)==1 and first.result(fake).ticks==501 and
		Log.same_samples([late],[late.merged({"amount":7.00000109603815},true)]) and
		not Log.same_samples([late],[late.merged({"amount":7.01},true)]) and
		not Log.same_samples([late],[late.merged({"tick":501},true)]),"capture closing tick and compare decimal samples")
	return true
