extends RefCounted
const V := preload("res://tests/ActionFlow.gd")
const A := preload("res://tests/ArenaCase.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const W := preload("res://scripts/spells/Battlefield.gd")
const Proof := preload("res://scripts/spells/ActionProof.gd")
const Watch := preload("res://scripts/spells/ActionWitness.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")

func _loops(t) -> void:
	for path in ["figure_eight","ellipse","orbit_hero"]:
		var pick := V.build(V.sketch(V.act("projectile",path,["slow"])),"far")
		if not pick.ok:
			t.check(false,"path "+path+" "+str(pick.feedback))
			continue
		var w := W.new()
		var rt := Runtime.new(pick.review,w)
		rt.monitor = Watch.new()
		var crossings := 0
		var lobes := {}
		var pole := INF
		w.add(1,w.caster,100)
		for i in 145:
			rt.step(i==0)
			if rt.bodies.is_empty(): continue
			var b: Dictionary = rt.bodies.values()[0]
			var point: Vector2 = b.pos-w.caster
			pole = minf(pole,point.length())
			if point.length()<9: crossings += 1
			if absf(point.x)>40 and absf(point.y)>20:
				lobes[Vector2i(signi(roundi(point.x)),signi(roundi(point.y)))] = true
		var check := Proof.assess(pick.plan.actions,rt.monitor.result())
		t.check(lobes.size()==4 and (crossings>0)==(path=="figure_eight") and (rt.stats.slow>0)==(path=="figure_eight"),
			"actual swept path and center hit "+path)
		t.check(check.unverified.is_empty()==(path=="figure_eight"),"orbital motion alone cannot prove a contact "+path+" "+str(check))
		t.check(absf(pole-{"figure_eight":0,"ellipse":38,"orbit_hero":76}[path])<4,"minor axis "+path)
		if path!="orbit_hero":
			var forged: Dictionary = pick.draft.duplicate(true)
			forged.bodies[0].curve = "other"
			t.check(C.compile(forged,true).get("code")=="CURVE_LIMIT","unregistered path refused")
		rt.stop()

func _perimeter(a: A) -> bool:
	var idea := V.sketch(V.act("surrounding_ring","wear_on_hero",["hurt"]))
	if not await a.begin("spatial/band",{"compact":V.calls(idea,"wide")}): return false
	var west = a.unit(1,Vector2.LEFT*108)
	var center = a.unit(2,Vector2.ZERO)
	var east = a.unit(3,Vector2.RIGHT*108)
	var beyond = a.unit(4,Vector2.UP*180)
	for i in 14: await a.step()
	a.t.check(west.hp<100 and east.hp<100 and center.hp==100 and beyond.hp==100,"opposite sides simultaneous with a hollow interior")
	a.place(4,Vector2.UP*108)
	for i in 3: await a.step()
	a.t.check(beyond.hp<100 and center.hp==100,"a later arrival meets the same radius")
	await a.finish()
	return true

func _lure(a: A) -> bool:
	var decoy := V.act("familiar","stay_here",["chase_this_actor"],"nothing",{"toward":"right","traits":["in_front"]})
	if not await a.begin("spatial/lure",{"compact":V.calls(V.sketch(decoy),"lasting")}): return false
	var victim = a.unit(1,Vector2(26,60))
	var boss = a.unit(2,Vector2(-80,40),100,true)
	victim.speed = 70
	var start: Vector2 = victim.global_position
	for tick in 18: await a.step()
	a.t.check(victim.order=="lure" and victim.global_position.x>start.x+6 and not a.rt.world.concealed and boss.order=="" and
		a.rt.stats.control>=12 and a.events("pursuit").size()==1,"enemy visibly changes direction to follow the actor while hero remains exposed")
	for tick in 33: await a.step()
	var finish: Vector2 = victim.global_position
	for tick in 5: await a.step()
	a.t.check(victim.order=="" and victim.global_position.x<finish.x and a.rt.stats.control<=48,"ordinary pursuit restored on time")
	await a.finish()
	return true

func _moving_lure(a: A, motion: String) -> bool:
	var decoy := V.act("familiar",motion,["chase_this_actor"])
	if not await a.begin("spatial/attract_"+motion,{"compact":V.calls(V.sketch(decoy),"lasting")}): return false
	var victim = a.unit(1,Vector2(0,115))
	var immune = a.unit(2,Vector2(-90,-40),100,true)
	victim.speed = 75
	await a.step()
	var redirects := 0
	var positions := []
	for tick in 44:
		var before: Vector2 = victim.global_position
		var target: Vector2 = a.targets(1).front().pos
		positions.append(target)
		var desired := before.direction_to(target)
		var ordinary := before.direction_to(a.main.player.global_position)
		await a.step()
		var actual := before.direction_to(victim.global_position)
		a.t.check(actual.dot(desired)>0.995,"physical pursuit follows the current "+motion+" decoy")
		if actual.dot(ordinary)<0.94: redirects += 1
	var events := a.events("pursuit")
	a.t.check(redirects>=8 and a.rt.stats.control>7 and events.size()==1,"pursuit differs from the normal chase")
	if not events.is_empty():
		var e: Dictionary = events.front()
		a.t.check(e.to==positions[e.tick-2] and e.from.direction_to(e.to).dot(e.from.direction_to(e.pos))>0.99,
			"receipt names the observed destination of the paid displacement")
	a.t.check(immune.order=="" and not a.rt.world.concealed and a.rt.stats.damage==0,"no boss control, free veil or invented damage")
	for tick in 6: await a.step()
	a.t.check(victim.order=="" and a.rt.stats.control<=48,"redirect finishes even though the actor survives")
	await a.finish()
	return true

func _collision(wrong := false) -> Dictionary:
	var receiver := V.act("area","place_ahead",[],"nothing",{"toward":"right"})
	var arrival := V.act("projectile","fly",[],"nothing",{"toward":"up" if wrong else "right"})
	var burst := V.act("projectile","fly",["hurt"],"nothing",{"copies":3})
	return V.sketch(receiver,[V.after("also_on_cast",arrival),V.after("two_parts_meet",burst)])

func _meeting(a: A) -> bool:
	var spec := _collision()
	if not await a.begin("spatial/meeting",{"compact":V.calls(spec)}): return false
	a.rt.monitor = Watch.new()
	var foe = a.unit(1,Vector2(184,0))
	await a.finish()
	var births := a.events("spawn")
	var entered := a.events("meet")
	var proof := Proof.assess(V.D.Actions.request(spec),a.rt.monitor.result())
	a.t.check(entered.size()==1 and births.size()==5 and foe.hp<100 and proof.unverified.is_empty(),"clocked meeting caused damage "+str(proof))
	if entered.size()==1 and births.size()==5:
		var e: Dictionary = entered[0]
		var headings := {}
		for child in births.slice(2):
			headings[child.dir] = true
			a.t.check(child.pos.distance_to(e.pos)<0.1 and child.tick==e.tick and child.parent==e.id,"fan starts on the actual contact")
		a.t.check(headings.size()==3 and e.pos.distance_to(a.origin)>50 and e.pos.distance_to(foe.global_position)>50 and e.tick>1,
			"three physical headings, independent of foe position")
	return true

func _noncontacts(t) -> void:
	for overlap in [true,false]:
		var spec := _collision(not overlap)
		if overlap: spec.first.motion = "stay_here"
		var forged := V.build(spec)
		if not forged.ok:
			t.check(false,"noncontact compile "+str(forged.feedback))
			continue
		var w := W.new()
		w.add(1,w.caster+Vector2(192,0))
		var rt := Runtime.new(forged.review,w)
		var spawns := 0
		for i in 91:
			rt.step(i==0)
			spawns += rt.events.filter(func(e):return e.kind=="spawn").size()
		t.check(spawns==2 and rt.stats.damage==0 and not rt.stopped,"born already overlapping or missing the other disk does not emit a volley")
		rt.stop()
		var altered: Dictionary = forged.draft.duplicate(true)
		altered.rules[2].peer = altered.rules[2].source
		t.check(C.compile(altered,true).get("code")=="MEETING_PAIR","no self contact")
	var invalid := _collision()
	invalid.cast_parts = "switch_A_B"
	t.check(V.build(invalid).feedback.get("code")=="CROSS_CHOICE","a rendezvous cannot cross mutually exclusive alternatives")

func _miss(t) -> void:
	var tool := V.act("thrust","natural",["slow"],"nothing",{"toward":"right"})
	var after := V.act("area","wear_on_hero",[],"heal")
	var miss := V.build(V.sketch(tool,[V.after("on_miss",after)]))
	if not miss.ok:
		t.check(false,"miss reaction "+str(miss.feedback))
		return
	for reachable in [true,false]:
		var w := W.new()
		w.hp = 55
		w.add(1,w.caster+Vector2.RIGHT*(45 if reachable else -45))
		var rt := Runtime.new(miss.review,w)
		var triggers := 0
		for i in 42:
			rt.step(i==0)
			triggers += rt.events.filter(func(e):return e.kind=="miss").size()
		t.check(triggers==int(not reachable) and (rt.stats.slow>0)==reachable and rt.stats.healing==(0 if reachable else 4),
			"only a genuine empty attack can restore health")
		rt.stop()

func _push(t) -> void:
	for force in ["push_along_aim","push_away_from_me","fling_randomly","knock_away"]:
		var distant: bool = force in ["push_away_from_me","knock_away"]
		var tool := V.act("area","place_ahead" if distant else "stay_here",[force],"nothing",{"toward":"right" if force!="fling_randomly" else "natural"})
		var spec := V.sketch(tool)
		var choice := V.build(spec,"wide")
		if not choice.ok:
			t.check(false,"axis "+force+str(choice.feedback))
			continue
		var paths := []
		for seed_id in ([6,6,17] if force=="fling_randomly" else [6]):
			var w := W.new()
			w.run_seed = seed_id
			var hub: Vector2 = w.caster+Vector2.RIGHT*(144 if distant else 0)
			var rt := Runtime.new(choice.review,w)
			rt.monitor = Watch.new()
			var dirs := [Vector2.LEFT,Vector2.UP,Vector2.DOWN,Vector2.RIGHT]
			for i in 4: w.add(i+1,hub+dirs[i]*30,100,i==3)
			for tick in 6: rt.step(tick==0)
			var path := []
			for i in 4:
				var start: Vector2 = hub+dirs[i]*30
				var displacement: Vector2 = w.foes[i+1].pos-start
				var expected: Vector2 = dirs[i]
				if force=="push_along_aim": expected = Vector2.RIGHT
				if force=="push_away_from_me": expected = (start-w.caster).normalized()
				if i==3:
					t.check(displacement.is_zero_approx(),"boss ignores "+force)
				else:
					path.append(displacement)
					t.check(displacement.length()>16 and (force=="fling_randomly" or displacement.normalized().dot(expected)>0.99),
						"movement agrees at each impact "+force+" "+str(i)+" "+str(displacement))
			paths.append(path)
			var proof := Proof.assess(choice.plan.actions,rt.monitor.result())
			t.check(proof.unverified.is_empty(),"push witnessed "+force+" "+str(proof))
			rt.stop()
		if paths.size()==3:
			t.check(paths[0]==paths[1] and paths[1]!=paths[2],"per-cast seeded bearings replay and vary")
			spec.avoid = ["random"]
			t.check(not V.build(spec).ok,"prohibiting random motion also prohibits scatter")
	var illegal := V.act("area","wear_on_hero",["push_along_aim","fling_randomly"])
	t.check(V.build(V.sketch(illegal)).feedback.get("code")=="FORCE_AXIS","two different bearings cannot label one movement")

func _warning(t) -> void:
	var sensor := V.act("area","stay_here")
	var answer := V.act("projectile","seek",["slow"],"nothing",{"toward":"closing_enemy"})
	for minimum in [1,3]:
		var signal_name := "alarm" if minimum==1 else "surrounded"
		var idea := V.sketch(sensor,[V.after("when_enemy_closes" if minimum==1 else "when_three_close",answer)])
		var choice := V.build(idea,"far")
		if not choice.ok:
			t.check(false,"warning setup "+str(choice.feedback))
			continue
		for number in [0,1,2,3]:
			var w := W.new()
			var rt := Runtime.new(choice.review,w)
			rt.monitor = Watch.new()
			w.add(1,w.caster+Vector2.RIGHT*55)
			w.add(2,w.caster+Vector2.RIGHT*120)
			w.add(3,w.caster+Vector2.DOWN*140)
			w.add(4,w.caster+Vector2.LEFT*145)
			w.add(5,w.caster+Vector2.UP*260)
			var warnings := []
			for tick in 60:
				if tick in [3,4,5,6]:
					# Unmoving bystander is closer. Another pursuer starts out of range.
					for id in range(2,6):
						var f: Dictionary = w.foes[id]
						f.pos += f.pos.direction_to(w.caster)*(2 if id<=number+1 or id==5 else -2)
				rt.step(tick==0)
				warnings.append_array(rt.events.filter(func(e): return e.kind==signal_name))
			var armed: bool = number>=minimum
			t.check(not rt.stopped and warnings.size()==int(armed) and (rt.stats.slow>0)==armed,
				"measured closing threshold, no periodic retrigger "+signal_name+" "+str(number))
			if not warnings.is_empty():
				t.check(warnings[0].target==2 and warnings[0].tick==3 and warnings[0].count==number and
					warnings[0].pos.distance_to(warnings[0].at)>100,"warn before contact, never count stationary or retreating foes")
			var proof := Proof.assess(choice.plan.actions,rt.monitor.result())
			t.check(proof.unverified.is_empty()==armed,"response reaches the moving enemy "+signal_name+" "+str(proof))
			rt.stop()
		var wrong := idea.duplicate(true)
		wrong.first.actor = "projectile"
		t.check(not V.build(wrong).ok,"unbounded alarms on flying projectiles rejected")
	var moving := V.act("area","wear_on_hero")
	var guard := V.build(V.sketch(moving,[V.after("when_enemy_closes",answer)]))
	if not guard.ok:
		t.check(false,"moving sensor "+str(guard.feedback))
		return
	var world := W.new()
	world.add(1,world.caster+Vector2.RIGHT*120)
	var runtime := Runtime.new(guard.review,world)
	var seen := false
	for i in 20:
		world.caster.x += 2
		runtime.step(i==0)
		if runtime.events.any(func(e):return e.kind=="alarm"): seen = true
	t.check(not seen and runtime.stats.slow==0,"hero moving toward a stationary target does not count as a pursuer")
	runtime.stop()

func _warn_live(a: A) -> bool:
	var listener := V.act("area","wear_on_hero")
	var response := V.act("projectile","seek",["hurt"],"nothing",{"toward":"closing_enemy"})
	var spec := V.sketch(listener,[V.after("when_enemy_closes",response)])
	if not await a.begin("spatial/warning",{"compact":V.calls(spec,"far")}): return false
	var bystander = a.unit(1,Vector2(60,0))
	var approaching = a.unit(2,Vector2(155,0))
	for tick in 3: await a.step()
	a.t.check(a.events("alarm").is_empty(),"a waiting foe is not a threat in motion")
	approaching.speed = 72
	for tick in 5: await a.step()
	a.t.check(a.events("alarm").size()==1 and approaching.hp==100 and a.wm.spell_view.cues.any(func(c):
		return c.kind=="warning" and c.bearing.x>0.9 and c.count==1),"single visible warning precedes the impact")
	await a.finish()
	a.t.check(approaching.hp<100 and bystander.hp==100 and a.events("alarm").size()==1 and a.events("pursue").size()==1,
		"the response ignores the stationary bystander and reaches its recorded subject")
	return true

func _destination(t) -> void:
	for aim in ["cursor","nearest"]:
		var fixture := V.build(V.sketch(V.act("area","place_at_target",["slow"],"nothing",{"toward":aim})))
		if not fixture.ok:
			t.check(false,"stationary location "+str(fixture.feedback))
			continue
		var w := W.new()
		var initial := w.caster
		var point := initial+Vector2(145,0)
		w.focus = point+Vector2(0,160)
		var expected := w.focus if aim=="cursor" else point
		w.add(1,point)
		w.add(2,w.focus)
		var rt := Runtime.new(fixture.review,w)
		rt.monitor = Watch.new()
		rt.step(true)
		if rt.bodies.is_empty():
			t.check(false,"spawned at site")
			continue
		var marker: Dictionary = rt.bodies.values().front()
		t.check(marker.pos==expected and rt.events.any(func(e):return e.kind=="placed" and e.pos==expected and e.from==initial),
			"snapshot selects the "+aim+" location")
		for k in 10: rt.step()
		t.check((w.foes[1].slow>0)==(aim=="nearest") and (w.foes[2].slow>0)==(aim=="cursor"),"only the selected site can affect a foe")
		w.focus = initial
		w.caster.x -= 70
		w.foes[1].pos.x += 125
		w.foes[2].pos.x += 125
		for k in 10: rt.step()
		var result := Proof.assess(fixture.plan.actions,rt.monitor.result())
		t.check(marker.pos==expected and result.unverified.is_empty(),"later motion and cursor changes cannot drag a ground placement "+str(result))
		var brief:=Lines.brief(fixture.review.data)
		var detail:=str(Lines.timeline(fixture.review.data))
		if aim=="nearest":
			t.check("nearest foe" in brief and "nearest foe" in detail and "where you aimed" not in brief and "sampled aim point" not in detail,"verified nearest snapshot is accurately described in both offer and detail")
		else:
			t.check("where you aimed" in brief and "sampled aim point" in detail and "nearest foe" not in brief,"verified cursor placement preserves existing aim wording")
		rt.stop()
		var bad: Dictionary = fixture.draft.duplicate(true)
		bad.rules[0].actions[0].frame = "owner"
		t.check(C.compile(bad,true).get("code")=="SITE_AIM","ground placement cannot ride a moving anchor")
	for upside in [false,true]:
		var path := "rise_from_below" if upside else "drop_from_above"
		var chosen := V.build(V.sketch(V.act("projectile",path,["hurt"],"nothing",{"toward":"cursor"})))
		if not chosen.ok:
			t.check(false,"vertical trajectory "+str(chosen.feedback))
			continue
		var w := W.new()
		w.focus = w.caster+Vector2(100,0)
		w.add(1,w.focus)
		w.add(2,w.focus+Vector2(0,70 if upside else -70))
		var rt := Runtime.new(chosen.review,w)
		rt.monitor = Watch.new()
		rt.step(true)
		var actor: Dictionary = rt.bodies.values().front()
		var begin: Vector2 = actor.pos
		for tick in actor.airtime-1: rt.step()
		t.check(w.foes[1].hp==100 and w.foes[2].hp==100 and (actor.pos.y-begin.y)*(-1 if upside else 1)>100,
			"opposite directions and no airborne damage "+path)
		for k in 5: rt.step()
		t.check(w.foes[1].hp<100 and w.foes[2].hp==100 and Proof.assess(chosen.plan.actions,rt.monitor.result()).unverified.is_empty(),
			"impact deals damage only at the final location "+path)
		rt.stop()

func run(t):
	_destination(t)
	_warning(t)
	_push(t)
	_loops(t)
	_noncontacts(t)
	_miss(t)
	if not await _warn_live(A.new(t)): return false
	if not await _meeting(A.new(t)): return false
	if not await _perimeter(A.new(t)): return false
	if not await _lure(A.new(t)): return false
	if not await _moving_lure(A.new(t),"follow_behind"): return false
	return await _moving_lure(A.new(t),"widen_when_running")
