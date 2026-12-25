extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")

static func shot(bounces: int, gain: int, reset: String, aim := "radial") -> Dictionary:
	var spec := {"kind":"walls","bounces":bounces,"gain":gain,"reset":reset}
	var part := V.piece("projectile","straight",V.touch(2,["damage"]),{"aim":aim,"duration":"lasting",
		"options":[spec,X.cue("wall","rays")]})
	part.form.speed = "fast"
	return part

func _bounds(t) -> void:
	var pulse := V.piece("field","fixed",V.touch(1,["push"]),{"aim":"radial"})
	var edge := V.child("on_wall",pulse)
	var foe_bounce := V.piece("projectile","bounce",V.touch(2,["damage"]))
	t.check(X.compose(foe_bounce,[edge]).feedback.code=="NO_WALL","enemy bounces cannot trigger wall events")
	t.check(not X.compose(shot(5,30,"cast")).ok and not X.compose(shot(0,15,"hit")).ok,
		"refuse hidden speed changes or unlimited rebounds")
	var moving := shot(1,15,"hit")
	moving.options.append(X.attach("owner"))
	t.check(X.compose(moving).feedback.code=="WALL_FRAME","wall geometry is world relative")
	for bounces in [0,1,2]:
		var plan := X.compose(shot(bounces,30 if bounces else 0,"cast","cursor"),[edge])
		if not plan.ok:
			t.check(false,str(plan.feedback))
			return
		var w := World.new()
		w.caster = World.ARENA.end-Vector2(24,24)
		w.before = w.caster
		w.aim = Vector2(1,1).normalized()
		var rt := Runtime.new(plan.review,w)
		w.add(1,w.caster-Vector2(12,12),100,true)
		var events := []
		for i in 25:
			rt.step(i==0)
			events.append_array(rt.events)
		var contacts := events.filter(func(e):return e.kind=="wall")
		var nodes := events.filter(func(e):return e.kind=="spawn" and e.type==2)
		t.check(contacts.size()==1 and contacts[0].axes==Vector2.ONE and nodes.size()==1,
			"exact corner has one real contact and one reaction")
		t.check(nodes[0].pos==World.ARENA.end-Vector2(9,9) and w.foes[1].pos==w.caster-Vector2(12,12),
			"uses collision radius and preserves boss displacement immunity")
		var moving_shots := rt.bodies.values().filter(func(b):return b.type==1)
		t.check(moving_shots.is_empty() if not bounces else moving_shots[0].dir.dot(w.aim)<-0.999,
			"terminal wall stops, reflected corner reverses both axes")
		t.check(rt.fault=="" and plan.review.data.bounds.rules[2].quota==bounces+1,
			"all possible contacts and child emissions paid")
		rt.stop()

func run(t):
	_bounds(t)
	var a := A.new(t)
	var pulse := V.piece("field","fixed",V.touch(2,["slow"]),{"size":"small","aim":"radial"})
	for bounces in [1,0]:
		var part := shot(bounces,30 if bounces else 0,"hit")
		if not await a.begin("X04/wall-"+str(bounces),X.request(part,[V.child("on_wall",pulse)])): return false
		a.origin = Vector2(1200,390)
		a.main.player.global_position = a.origin
		a.unit(1,Vector2(-90,0))
		a.unit(2,Vector2(62,42))
		for i in 38:
			await a.step()
			if i==10:
				t.check(a.wm.spell_view.cues.any(func(c):return c.kind=="rays"),"only actual impact emits wall cue")
		var walls := a.events("wall")
		t.check(walls.size()==1 and walls[0].pos==Vector2(1281,390) and a.ticks("spawn")==[0,9],
			"contact at right boundary creates one field "+str(walls))
		t.check(a.ticks("slow")==[10] and a.units[2].hp==100,"secondary slows an off-axis enemy")
		t.check(a.events("rebound").is_empty() and a.ticks("reset_speed").size()==bounces and
			a.units[1].hp==100-7*bounces,"only reflected path reaches enemy behind player")
		if bounces:
			t.check(is_equal_approx(walls[0].speed,780) and a.targets(1)[0].boost==0 and
				is_equal_approx(a.targets(1)[0].speed,10),"wall speed boost clears on accepted hit")
		await a.finish()
		await t.process_frame
	return true
