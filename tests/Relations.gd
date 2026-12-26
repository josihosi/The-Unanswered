extends RefCounted
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const A := preload("res://tests/ArenaCase.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

func _cardinal(t) -> void:
	var axes := {"up":Vector2.UP,"down":Vector2.DOWN,"left":Vector2.LEFT,"right":Vector2.RIGHT}
	for axis in axes:
		var ray := V.piece("projectile","straight",V.touch(1,["damage"]),{"aim":axis})
		var w := World.new()
		w.aim = -axes[axis]
		w.add(1,w.caster+axes[axis]*55)
		w.add(2,w.caster-axes[axis]*45)
		var rt := Runtime.new(X.compose(ray).review,w)
		for i in 12: rt.step(i==0)
		t.check(w.foes[1].hp==88 and w.foes[2].hp==100,"fixed world direction ignores cursor "+axis)
		rt.stop()
	for path in ["homing","fall"]:
		for rank in ["largest","strongest","nearest"]:
			var w := World.new()
			w.add(1,w.caster+Vector2.RIGHT*70,100)
			w.add(2,w.caster+Vector2.DOWN*155,50,true)
			w.add(3,w.caster+Vector2.LEFT*105,250)
			var shot := V.piece("projectile",path,V.touch(1,["damage"]),{"aim":rank})
			if path=="homing": shot.options = [{"kind":"guidance","order":rank,"contact":"locked"}]
			var c := X.compose(shot)
			if not c.ok:
				t.check(false,"order "+rank+" "+str(c.feedback))
				continue
			var rt := Runtime.new(c.review,w)
			for i in 50: rt.step(i==0)
			t.check((w.foes[1].hp<100)==(rank=="nearest") and (w.foes[2].hp<50)==(rank=="largest") and
				(w.foes[3].hp<250)==(rank=="strongest") and
				rt.evidence.has("1.largest_hit")== (rank=="largest") and
				rt.evidence.has("1.ranked_hit")== (rank=="strongest"),"radius, HP and distance select different foes "+rank+path)
			rt.stop()

func _drive(a: A, attachment: bool) -> bool:
	var lead := V.piece("projectile","straight",V.PASSIVE,{"aim":"right"})
	var pull := V.piece("field","follow_owner",V.PASSIVE,{"aim":"same_foe","options":[{"kind":"grapple","distance":120}]})
	var request := X.request(lead,[V.child("on_touch",pull)])
	if not await a.begin("relation/latch-"+str(attachment),request): return false
	var first = a.unit(1,Vector2(205,0 if attachment else 90))
	var other = a.unit(2,Vector2(30,-80))
	for i in 44: await a.step()
	a.t.check(a.rt.stats.travel==(120 if attachment else 0) and a.events("latch").size()==int(attachment) and
		first.global_position==a.origin+Vector2(205,0 if attachment else 90) and
		other.global_position==a.origin+Vector2(30,-80),"only a real latch moves the hero")
	for e in a.events("grapple"):
		a.t.check(e.target==first.serial and e.at.distance_to(e.pos)<e.at.distance_to(e.from),"travel shrinks original gap")
	await a.finish()
	return true

func _steering(t) -> void:
	var w := World.new()
	var move := V.piece("field","follow_owner",V.PASSIVE,{"aim":"left","options":[{"kind":"steer","distance":120}]})
	var rt := Runtime.new(X.compose(move).review,w)
	rt.step(true)
	var origin := w.caster
	for i in 60:
		if i<12 or i>=48: w.caster.x += 1
		elif i<24: w.caster.y -= 1
		rt.step()
	t.check(w.caster==origin+Vector2(54,-42) and rt.stats.travel==60,"bonus follows walking, pauses while idle and expires")
	rt.stop()
	move.options = [{"kind":"grapple","distance":90}]
	t.check(X.compose(move).feedback.code=="NO_LATCH","no grapple without a confirmed victim")
	var latch := V.child("on_touch",move.merged({"aim":"same_foe"},true))
	var c := X.compose(V.piece("projectile","straight",V.PASSIVE,{"aim":"right"}),[latch])
	w = World.new()
	w.add(1,w.caster+Vector2.RIGHT*100)
	w.add(2,w.caster+Vector2.UP*65)
	rt = Runtime.new(c.review,w)
	for i in 26:
		rt.step(i==0)
		if rt.evidence.has("2.grapple"): w.foes.erase(1)
	t.check(rt.stats.travel==15 and w.caster.y==origin.y,"lost target cancels remaining travel and cannot redirect")
	rt.stop()

func _interval(t) -> void:
	var primary := V.piece("field","follow_owner",V.touch(1,["slow"]),{"aim":"up","duration":"lasting"})
	var effect := V.piece("companion","fixed",V.touch(1,["damage"]),{"aim":"up","options":[
		{"kind":"only_if","test":"every_third_cast","on":"create"},{"kind":"delay","ticks":120}]})
	var c := X.compose(primary,[V.child("on_spawn",effect)])
	if not c.ok:
		t.check(false,"counted spawn "+str(c.feedback))
		return
	var w := World.new()
	w.add(1,w.caster,300)
	var rt := Runtime.new(c.review,w)
	var spawned := []
	var origins := []
	for i in 6*c.review.data.cooldown+145:
		rt.step(i<6*c.review.data.cooldown)
		for e in rt.events:
			if e.kind=="spawn":
				if e.type==1: origins.append(e.tick)
				if e.type==2: spawned.append(e.tick)
	t.check(rt.stats.casts==6 and spawned==[origins[2]+120,origins[5]+120] and w.foes[1].hp==276,
		"delayed third and sixth payments keep the parent's index through overlap "+str(spawned))
	rt.stop()
	effect.options.pop_back()
	t.check(X.compose(effect).feedback.code=="CAST_INTERVAL","a cast cannot depend on consuming itself")
	for n in [2,3,4]:
		effect.options[0].test = ["every_second_cast","every_third_cast","every_fourth_cast"][n-2]
		var linked := X.compose(primary,[V.child("on_cast",effect)])
		t.check(linked.ok,"periodic secondary with unconditional primary "+str(n))
		if not linked.ok: continue
		w = World.new()
		w.add(1,w.caster,300)
		rt = Runtime.new(linked.review,w)
		spawned.clear()
		for i in linked.review.data.cooldown*8:
			rt.step(true)
			for e in rt.events:
				if e.kind=="spawn" and e.type==2: spawned.append(rt.stats.casts)
		t.check(rt.stats.casts==8 and spawned==range(n,9,n) and w.foes[1].hp==300-12*spawned.size(),
			"only the counted sibling fires at its interval "+str([n,spawned]))
		rt.stop()
	var outside := V.piece("field","fixed",V.PASSIVE,{"aim":"right"})
	var offspring := V.piece("companion","fixed",V.touch(1,["slow"]),{"aim":"right"})
	for close in [true,false]:
		w = World.new()
		var zone := X.compose(outside,[V.child("nearby_defeat",offspring)])
		rt = Runtime.new(zone.review,w)
		rt.step(true)
		w.add(1,w.caster+Vector2(55 if close else 149,0),1)
		w.add(2,w.caster+Vector2(42,0))
		w.hit(1,3,0,0,"gun")
		rt.step()
		rt.step()
		rt.step() # accumulated denial begins after the paid contact
		t.check(rt.stats.damage==0 and rt.stats.kills==0 and (rt.stats.slow>0)==close,
			"observe a nearby defeat without granting any damage or extra kill "+str([close,rt.stats]))
		rt.stop()

func _chase(t) -> void:
	var lead := V.piece("projectile","straight",V.touch(1,["slow"]),{"aim":"right"})
	var pursue := V.piece("companion","homing",V.touch(1,["damage"]),{"aim":"same_foe"})
	for distant in [false,true]:
		if distant: pursue.options = [X.attach("launch_from_owner")]
		var c := X.compose(lead,[V.child("on_hit",pursue)])
		var w := World.new()
		w.add(1,w.caster+Vector2.RIGHT*205)
		var rt := Runtime.new(c.review,w)
		for i in 83:
			if i==29: w.add(2,w.caster+Vector2.RIGHT*45)
			rt.step(i==0)
		t.check(w.foes[1].hp==88 and w.foes[2].hp==100 and rt.evidence.has("2.same_foe") and
			rt.evidence.has("2.pursuit_hit")==distant,"a lock alone does not prove pursuit")
		rt.stop()

func run(t):
	_cardinal(t)
	_steering(t)
	_interval(t)
	_chase(t)
	for connected in [true,false]:
		if not await _drive(A.new(t),connected): return false
	return true
