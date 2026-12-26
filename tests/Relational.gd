extends "res://tests/DirectPairs.gd"
## Contrast actual effects in the same arena before checking the run's own
## evidence. All choices are supplied in these tests.
func run(runner) -> bool:
	t = runner
	_rank()
	_edges()
	_homes()
	_budget_advice()
	_doses()
	_protection()
	_regions()
	_swap_form()
	_release()
	_lap_site()
	_sweep()
	_formation()
	_injury_rate()
	return true

const Pressure := preload("res://scripts/spells/SpellBalancer.gd")

func _wound(world: RefCounted, serial: int, damage: int):
	var shot := Pressure.Volley.new()
	shot.serial = serial
	shot.damage = damage
	shot.before = world.caster+Vector2(0,60)
	shot.after = world.caster
	return shot

func _injury_rate() -> void:
	for mod in ["faster_on_hero_damage","slower_on_hero_damage"]:
		var helper := V.part("living_helper","follow_behind_hero",["slow"],{"traits":[mod]})
		var p := _compile(helper,[V.after("independent_cast",V.part("disk","on_hero",["absorb_hits"]))],"quick")
		if p.is_empty(): continue
		var world := World.new()
		world.hp = 100
		var rt := Runtime.new(p.review,world)
		rt.monitor = Monitor.new()
		rt.step(true)
		var actor: Dictionary = rt.bodies.values().filter(func(b):return b.type==1).front()
		var id: int = actor.id
		var pool: float = rt.bodies.values().filter(func(b):return b.type==2).front().barrier
		var base: float = actor.def.path.speed
		var signed_step := 0.15 if mod=="faster_on_hero_damage" else -0.15
		world.caster += Vector2(350,0)
		var speeds := []
		for count in [0,1,3,4]:
			var shots := [_wound(world,40+count,int(pool) if count==0 else 1)]
			if count==3: shots.append(_wound(world,71,1))
			rt.step(false,false,shots)
			rt.step(false)
			var rate: float = actor.before.distance_to(actor.pos)*60.0
			speeds.append(snappedf(rate,0.1))
			t.check(rt.exists(id) and rt.bodies[id].get("gain_level",0)==mini(3,count),"same living actor")
			t.check(world.hp==100-count and absf(rate-base*(1.0+minf(3,count)*signed_step))<0.4 and
				rt.stats.casts==1 and rt.gains.is_empty(),"only survived damage, includes two hits during cooldown, capped "+str([count,rate,base,world.hp]))
		t.check(rt.monitor.result().episodes[0][0][2].has(mod),"measured stride on the wounded cast")
		world.add(40,actor.pos,500)
		for tick in 4: rt.step()
		t.check(world.foes[40].slow>0,"same moving actor affects a foe "+str([rt.stats.slow,world.foes[40].slow]))
		while rt.tick<rt.ready_at-1 and rt.tick<360: rt.step()
		rt.step(true)
		var next := rt.bodies.values().filter(func(b):return b.type==1 and b.id!=id)
		t.check(next.size()==1 and next.front().get("wounds",0)==0 and not next.front().has("earned_speed"),
			"new cast starts at its own base speed")
		_take(mod,p,rt,{"id":id,"rates":speeds,"shield":pool,"hp":world.hp})
	_compare()

func _formation() -> void:
	for count in [2,3]:
		var threat := V.part("disk","approach_then_circle_foe",["damage"],{"traits":["smaller"],"copies":count})
		var p := _compile(threat,[],"quick")
		if p.is_empty(): continue
		var world := World.new()
		world.add(13,world.caster+Vector2(260,-41),500)
		var rt := Runtime.new(p.review,world)
		rt.monitor = Monitor.new()
		var entered := {}
		var hit := {}
		var phase := []
		var before := Vector2.ZERO
		var speed := 0.0
		var angles := []
		for tick in 130:
			if tick==2: world.add(19,world.caster+Vector2(47,-6),500)
			rt.step(tick==0)
			for e in rt.events:
				if e.kind=="orbit": entered[e.id] = tick
				if e.kind=="hit":
					t.check(entered.has(e.id) and entered[e.id]<tick and e.target==13 and e.id not in hit,"contact only after that copy entered orbit")
					hit[e.id] = tick
			if tick==55:
				for body in rt.bodies.values():
					var ray: Vector2 = body.pos-world.foes[13].pos
					t.check(absf(ray.length()-48)<0.1 and body.frame==-13,"same real pivot and radius")
					phase.append(ray)
			for body in rt.bodies.values():
				if body.approach:
					speed = maxf(speed,body.before.distance_to(body.pos))
				if body.id==2 and tick>40:
					var ray: Vector2 = body.pos-world.foes[13].pos
					if before.length()>1: angles.append(before.angle_to(ray))
					before = ray
		t.check(not rt.fault and phase.size()==count and entered.size()==count and hit.size()==count,"all separate physical copies held and paid "+str([entered,hit]))
		t.check(speed<=12.01 and not angles.is_empty() and angles.all(func(n):return n>0 and n<0.1),"bounded approach and sustained rotation")
		for j in phase.size():
			var actual: float = absf(phase[j].angle_to(phase[(j+1)%phase.size()]))
			t.check(absf(actual-TAU/count)<0.001,"distinct slots in orbit "+str(actual))
		var paid: float = 500-world.foes[13].hp
		t.check(paid>0 and paid<=p.review.data.bounds.damage and world.foes[19].hp==500,"bounded payments and no premature collision")
		print("FORMATION copies=",count," entered=",entered," hit=",hit," damage=",paid," budget=",p.review.data.bounds.damage)
		rt.stop()

func _sweep() -> void:
	for travel in ["circle_hero_clockwise","arc_around_hero"]:
		var first := V.part("living_helper",travel,["damage"])
		var q := W.start(V.idea(first),"Typed input",V.Compiler.blank(),{},0,{})
		t.check(q.ok and q.feedback.actors[0].max_degrees.quick==168 and q.feedback.actors[0].max_degrees.lasting==525,
			"priced angular ceilings "+travel)
		for timing in ["quick","lasting"]:
			var p := _compile(first,[],timing)
			if p.is_empty(): continue
			var w := World.new()
			w.add(1,w.caster+Vector2(72,0),500)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var swept := 0.0
			var last := Vector2.ZERO
			for tick in 154:
				rt.step(tick==0)
				for b in rt.bodies.values():
					var ray: Vector2 = b.pos-w.caster
					if not last.is_zero_approx(): swept += absf(last.angle_to(ray))
					last = ray
			var measured := M.assess(p.facts,rt.monitor.result(),p.assigned)
			var partial: bool = timing=="quick"
			var need_turn: bool = travel=="circle_hero_clockwise"
			t.check((swept>=TAU)!=partial and rt.stats.damage>0,"angle and real contact "+str([travel,timing,rad_to_deg(swept)]))
			t.check(measured.unconfirmed.is_empty()==(not partial or not need_turn),"a partial sweep is not a complete turn "+str(measured))
			if partial and need_turn: t.check(measured.items[0].missing==["full_turn"],"precise unmet requirement")
			rt.stop()

func _lap_site() -> void:
	for which in ["body","center"]:
		var first := V.part("disk","circle_hero_counterclockwise")
		var then := [V.after("after_orbit_at_"+which,V.part("shot","chase_nearest_enemy",["damage"]))]
		var q := W.start(V.idea(first,then),"Site",V.Compiler.blank(),{},0,{})
		t.check(q.ok and q.feedback.actors[1].launch_site==("orbiting_body" if which=="body" else "orbit_center"),"quote actual launch site")
		if not q.ok: continue
		if which=="body":
			var late: Array = then.duplicate(true)
			late[0].actor_after.traits = ["delay_briefly"]
			var denied := W.start(V.idea(first,late),"Delay",V.Compiler.blank(),{},0,{})
			var reason: Dictionary = denied.feedback.get("counteroffer",{}).get("original_failure",denied.feedback)
			t.check(reason.get("code")=="LAP_SITE","a moving origin cannot also be a delayed live attachment "+str(reason))
		else:
			var ambiguous: Array = then.duplicate(true)
			ambiguous[0].when = "after_one_whole_orbit"
			var old := W.start(V.idea(first,ambiguous),"Default",V.Compiler.blank(),{},0,{})
			t.check(old.ok and old.feedback.actors[1].launch_site=="orbit_center" and "approximate_motion" in old.feedback.missing,"default site needs disclosure")
		var paint := V.art(2,"wide")
		paint.signals[0] = {"pattern":"shatter","when":"emit","anchor":"actor"}
		var cue := W.illustrate(paint,q.plan,q.draft,1,{})
		t.check(cue.ok and cue.draft.bodies[0].cue.pattern=="pulse" and cue.feedback.not_shown[0].reason=="parent_survives","no break-up for a surviving emitter")
		var p := _compile(first,then,"wide")
		if p.is_empty(): continue
		var world := World.new()
		world.add(23,world.caster+Vector2(142,0),400)
		var rt := Runtime.new(p.review,world)
		rt.monitor = Monitor.new()
		var released := 0
		var birth := -1
		var delta := []
		for tick in 168:
			world.caster.y += 0.25
			rt.step(tick==0)
			for e in rt.events:
				if e.kind!="spawn" or e.type!=2: continue
				released += 1
				birth = tick
				var lap: Array = rt.events.filter(func(h):return h.kind=="lap" and h.id==e.parent)
				t.check(lap.size()==1 and rt.exists(e.parent),"one actual winding on this emitter")
				if lap.is_empty(): continue
				delta = [e.pos.distance_to(lap[0].pos),e.pos.distance_to(lap[0].at)]
				t.check(delta[0 if which=="body" else 1]<0.05 and delta[1 if which=="body" else 0]>20,"distance to both physical sites "+str(delta))
		t.check(not rt.fault and released==1 and birth>30 and rt.stats.damage>0,"one release and actual hit")
		_take(which,p,rt,delta)
	_compare()

func _release() -> void:
	for when in ["half_second_later","after_one_whole_orbit"]:
		var timed: bool = when=="half_second_later"
		var first := V.part("shot","approach_then_circle_foe")
		var next := [V.after(when,V.part("disk","stay_here",["slow"],{"traits":["larger"]}))]
		var q := W.start(V.idea(first,next),"Timing",V.Compiler.blank(),{},0,{})
		t.check(q.ok and not q.plan.has("alternative"),"direct timer and full winding")
		if not q.ok: continue
		var fact: Dictionary = W.compact("weave",q.feedback).actors[1]
		t.check(("165 degrees" in fact.get("timing",""))==timed and (fact.begins=="after_360_degrees")!=timed,"show the actual timing constraint")
		var p := _compile(first,next,"far")
		if p.is_empty(): continue
		for lost in [false,true]:
			if lost and timed: continue
			var world := World.new()
			world.add(9,world.caster+Vector2(166,-18),400)
			var rt := Runtime.new(p.review,world)
			rt.monitor = Monitor.new()
			var angle := 0.0
			var last := Vector2.ZERO
			var child := -1
			var orbit := -1
			var degrees := -1.0
			var paid := -1
			for tick in 153:
				if tick==36 and lost: world.foes.erase(9)
				if world.foes.has(9): world.foes[9].pos.y += 0.12
				rt.step(tick==0)
				for b in rt.bodies.values():
					if b.type==1 and not b.approach and world.foes.has(9):
						var ray: Vector2 = b.pos-world.foes[9].pos
						if last.length()>0.1: angle += last.angle_to(ray)
						last = ray
				for e in rt.events:
					if e.kind=="orbit": orbit = tick
					if e.kind=="spawn" and e.type==2:
						child = tick
						degrees = rad_to_deg(angle)
					if e.kind=="slow": paid = tick
			t.check(not rt.fault and orbit>1,"real approach")
			if lost:
				t.check(child<0 and paid<0,"no effect after losing the moving pivot, even if the timer elapsed")
			else:
				t.check(paid>child and child>orbit and (child==30 if timed else child>60),"separate actual release times and consequence")
				t.check((degrees>0 and degrees<166) if timed else degrees>=359.9,"measured signed sweep "+str(degrees))
				print("RELEASE ",when," acquired=",orbit," release=",child," slow=",paid," degrees=",degrees)
			rt.stop()

# Rewire only the child's event before illustration. A carried effect
# belongs on the successor, even though the original actor declares it.
func _carry_replacement(a: Dictionary, b: Dictionary, stage: String, explicit: Dictionary) -> void:
	var donor := a.merged({"enemy_effects":["slow"]},true)
	var child := b.merged({"enemy_effects":[],"parent_attack":"carry_parent_attack"},true)
	var initial := W.start(V.idea(donor,[V.after("parent_born",child)]),"Typed input",V.Compiler.blank(),{},0,{})
	t.check(initial.ok and not initial.plan.has("alternative"),"ordinary emission before change")
	if not initial.ok: return
	var proposal := W.C.fingerprint(initial.plan)
	var missing := W.change(V.correction(1,a)[1],initial.plan,initial.reading,initial.draft,{},1,{})
	t.check(not missing.ok and missing.feedback.code=="IMPACT_SOURCE","never fabricate a removed source effect")
	var paid := W.change(V.correction(2,child,1,"parent_hits")[1],initial.plan,initial.reading,initial.draft,{},1,{})
	t.check(not paid.ok and paid.feedback.code=="EMITTER","a passive parent cannot score a hit")
	var revised := W.change(V.correction(2,child,1,stage)[1],initial.plan,initial.reading,initial.draft,{},1,{})
	t.check(W.C.fingerprint(initial.plan)==proposal,"failed and successful edits preserve the original")
	t.check(revised.ok,stage+" can carry an attack "+str(revised.feedback.get("code","")))
	if not revised.ok: return
	var art := W.illustrate(V.art(2,"lasting",2),revised.plan,revised.draft,2,{})
	t.check(art.ok and art.review.data.mechanics==explicit.mechanics and art.review.data.bounds==explicit.bounds,
		"same paid combat as a single explicit successor effect "+stage)

func _swap_form() -> void:
	for move_first in [false,true]:
		var stage := "replace_parent_on_foe_contact" if move_first else "replace_parent_after_pause"
		var a := V.part("shot","chase_nearest_enemy" if move_first else "stay_here")
		var b := V.part("living_helper","stay_here" if move_first else "chase_nearest_enemy",["slow"])
		var p := _compile(a,[V.after(stage,b)])
		if p.is_empty(): continue
		_carry_replacement(a,b,stage,p.review.data)
		var w := World.new()
		w.add(13,w.caster+Vector2(169,3),300)
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		var births := []
		var retired := -1
		var slow := -1
		var last := Vector2.ZERO
		var moved := [0.0,0.0]
		var overlapped := false
		var changed := false
		for tick in 115:
			rt.step(tick==0)
			if rt.bodies.size()>1: overlapped = true
			for e in rt.events:
				if e.kind=="spawn": births.append([tick,e.id,e.pos,e.parent])
				if e.kind=="retire" and e.type==1:
					retired = tick
					last = e.pos
				if e.kind=="slow" and e.target==13: slow = tick
				if e.kind=="transfigure": changed = true
			for body in rt.bodies.values():
				moved[body.type-1] = maxf(moved[body.type-1],body.pos.distance_to(body.origin))
		t.check(not rt.fault and not overlapped and not changed and births.size()==2,"one successor and no change of enemy "+str(births))
		if births.size()!=2:
			rt.stop()
			continue
		t.check(births[1][3]==births[0][1] and births[1][0]==retired and retired>0 and births[1][2].distance_to(last)<8,"lineage, retirement and same location")
		t.check(moved[0 if move_first else 1]>100 and moved[1 if move_first else 0]<0.1 and slow>retired and w.foes[13].hp==300,
			"only one stage travels, successor slows "+str([moved,retired,slow]))
		_take(stage,p,rt,{"travel":moved,"change_at":retired,"slow_at":slow})
	_compare()

func _regions() -> void:
	for side in ["inside","outside"]:
		var p := _compile(V.part(side+"_circle","stay_here",["slow"]))
		if p.is_empty(): continue
		for shift in [false,true]:
			var w := World.new()
			var origin := w.caster
			var expected := 7 if side=="inside" else 8
			w.add(7,origin+Vector2(76,0),300)
			w.add(8,origin-Vector2(76.25,0),300,true)
			w.add(9,origin-Vector2(124.25,0),300)
			if shift:
				w.foes[7].pos = origin+Vector2(114,0)
				w.foes[8].pos = origin-Vector2(26,0)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var hits := []
			for tick in 8:
				if shift and tick==3:
					# Cross both ways within one tick. A large target's
					# sprite overlaps the rim on either side.
					w.foes[7].pos.x -= 55
					w.foes[8].pos.x -= 55
				rt.step(tick==0)
				for e in rt.events:
					if e.kind!="hit": continue
					var distance: float = e.recipient_at.distance_to(e.actor_at)
					t.check(e.boundary==76 and e.reach==(76 if side=="inside" else 124),"declared reach")
					t.check((distance<=76)==(side=="inside") and distance<=124,"enemy center on intended side")
					hits.append(e.target)
			t.check(w.foes[9].slow==0 and not rt.fault,"outer limit clips overlapping enemy")
			if shift:
				t.check(hits==([8,7] if side=="inside" else [7,8]),"two distinct end-of-tick occupancies "+str(hits))
				rt.stop()
			else:
				t.check(hits==[expected] and w.foes[expected].slow>0 and w.foes[15-expected].slow==0,"paid only on intended side "+str(hits))
				_take(side,p,rt,{"slowed":hits})
	_compare()

func _budget_advice() -> void:
	var hp := {"traits":["smaller","destructible"]}
	var patient := V.part("living_helper","follow_behind_hero",[],hp)
	var provider := V.part("living_helper","on_hero",["heal_nearby_other_helper"],hp)
	var pair := V.idea(patient,[V.after("parent_born",provider,"first")],{"start":"automatic"})
	var original := W.C.fingerprint(pair)
	var rejected := W.start(pair,"Test",V.Compiler.blank(),{},0,{})
	t.check(not rejected.ok and rejected.feedback.code=="OVER_VITALITY" and
		"option for part 2" in rejected.feedback.hint and "Keep part 1 destructible" in rejected.feedback.hint and
		"heal_nearby_other_helper" in rejected.feedback.hint,"the checked reduction keeps its patient")
	t.check(original==W.C.fingerprint(pair),"a price probe cannot edit the supplied actors")
	var amended := pair.duplicate(true)
	amended.then[0].actor_after.traits = ["smaller"]
	var priced := W.start(amended,"Test",V.Compiler.blank(),{},0,{})
	t.check(priced.ok and not priced.plan.has("alternative") and
		"destructible" in priced.plan.actions.first.traits and priced.plan.actions.then[0].action.hero=="heal_helper",
		"proposed price retains the ally-only dose and its recipient")
	var many := V.part("shot","ricochet_on_foes",["slow","temporarily_recruit","absorb_hits"],{"traits":["three_contacts"]})
	var power := W.start(V.idea(many),"Test",V.Compiler.blank(),{},0,{})
	t.check(not power.ok and power.feedback.code=="OVER_POWER" and
		"divide_power" in power.feedback.hint and "omit" not in power.feedback.hint,"price a smaller barrier before dropping a contact")

func _doses() -> void:
	var solitary := V.idea(V.part("living_helper","stay_here",["heal_nearby_other_helper"]))
	var absent := W.start(solitary,"Test",V.Compiler.blank(),{},0,{})
	t.check(not absent.ok and absent.feedback.code=="NO_PATIENT" and "independent_cast" in absent.feedback.hint,
		"request a reachable target instead of healing the player")
	for other in [false,true]:
		var effect := "heal_nearby_other_helper" if other else "heal_hero_if_inside"
		var companion := V.part("living_helper","on_hero",[],{"traits":["destructible"]})
		var p := _compile(V.part("living_helper","stay_here",[effect]),[V.after("independent_cast",companion)])
		if p.is_empty(): continue
		t.check(p.review.data.bounds.heal10==40 and p.review.data.bounds.vitality==16,"one priced dose and HP pool")
		if other: _patient_switch(p)
		for mode in ["normal","dead","interrupted","full"]:
			var field := World.new()
			field.hp = 100 if mode=="full" else 43
			var start := field.caster
			field.add(9,start,300)
			if mode=="dead": field.foes[9].damage = 50
			var rt := Runtime.new(p.review,field)
			rt.monitor = Monitor.new()
			var doses := []
			var wounds := []
			var helper := 0
			var first_paid := -1
			for tick in 32:
				if tick==3: field.foes[9].pos.x += 600
				if tick>=4: field.caster.y += 0.8
				if mode=="interrupted":
					if tick==9: field.caster.x += 140
					if tick==13: field.caster = start
				rt.step(tick==0)
				for e in rt.events:
					if e.kind=="spawn" and e.type==2: helper = e.id
					if e.kind=="wound": wounds.append([e.id,e.left])
					if e.kind=="recovery":
						doses.append([e.get("helper",0),e.amount])
						first_paid = tick
						t.check(e.duration==12 and e.pos.distance_to(e.at)<=84,"same subject stayed in range")
			t.check(not rt.fault and wounds==[[helper,0.0 if mode=="dead" else 12.0]],"real bite "+str(wounds))
			var paid: bool = not ((other and mode=="dead") or (not other and mode=="full"))
			t.check(doses==([[helper if other else 0,4.0]] if paid else []),"bounded dose "+str([effect,mode,doses]))
			t.check(field.hp==(100 if mode=="full" else 43 if other else 47),"only recipient gains HP")
			t.check(first_paid<0 or first_paid==(24 if mode=="interrupted" else 12),"interrupted stay must restart "+str(first_paid))
			if mode=="dead": t.check(not rt.exists(helper),"no resurrection")
			else: t.check(rt.exists(helper) and rt.bodies[helper].hp==(16 if other else 12),"same helper was treated")
			if mode=="normal": _take(effect,p,rt,{"hero":field.hp,"helper":rt.bodies[helper].hp,"receipts":doses})
			else: rt.stop()
	_compare()

func _patient_switch(p: Dictionary) -> void:
	# Isolate the dose rule. Two synthetic, wounded instances of the same
	# type enter successively. Normal spawning and damage are covered above.
	var field := World.new()
	field.hp = 40
	var rt := Runtime.new(p.review,field)
	field.add(9,field.caster+Vector2(90,0),300)
	rt.step(true)
	var original: Dictionary = rt.bodies.values().filter(func(o):return o.type==1).front()
	var first: Dictionary = rt.bodies.values().filter(func(o):return o.type==2).front()
	var second: Dictionary = first.duplicate()
	second.id = 90
	rt.bodies[90] = second
	first.hp = 9.0
	second.hp = 9.0
	for tick in 19:
		rt.tick += 1
		if tick==7: first.pos.x += 175.0
		Runtime.Utility.occupy(rt,rt.roots[original.root],original)
		if tick==17: t.check(second.hp==9.0,"no borrowed attendance")
	t.check(first.hp==9.0 and second.hp==13.0 and field.hp==40,"recipient change restarts the full stay")
	t.check(field.rolling_heal(80)==4.0 and field.hp==44,"helper and hero share a single rolling cap")
	rt.bodies.erase(90)
	rt.stop()

func _homes() -> void:
	for actor in ["shot","disk"]: _home_for(actor)

func _home_for(actor: String) -> void:
	for destination in ["hero","launch"]:
		var pick := _compile(V.part(actor,"chase_hit_then_return_to_"+destination,["damage"]))
		if pick.is_empty(): continue
		for miss in [false,true]:
			var w := World.new()
			var original := w.caster
			w.add(97,original+Vector2(184,0),500)
			var rt := Runtime.new(pick.review,w)
			rt.monitor = Monitor.new()
			var hit := -1
			var turn := -1
			var returned := -1
			var value := {}
			var outward := 0.0
			for tick in 176:
				if tick and tick<72: w.caster.y += 1.65
				if miss and tick==1: w.foes[97].pos += Vector2(0,650)
				rt.step(tick==0)
				for e in rt.events:
					if e.kind=="hit": hit = tick
					if e.kind=="turn":
						turn = tick
						outward = e.pos.distance_to(original)
					if e.kind=="return":
						returned = tick
						value = {"launch":e.pos.distance_to(original),"hero":e.pos.distance_to(w.caster)}
						t.check(e.origin==original and e.hero==w.caster,"both anchors preserved")
			t.check(not rt.fault,"return ledger stayed bounded")
			if miss:
				t.check(hit==-1 and turn==-1 and returned==-1,"a miss must not silently use a timed return")
				rt.stop()
			else:
				t.check(hit>0 and turn==hit and returned>turn and outward>(120 if actor=="shot" else 60),"outbound hit causes the turn "+str([hit,turn,returned,outward]))
				t.check(value.get(destination,INF)<0.01 and value.get("hero" if destination=="launch" else "launch",0)>(55 if actor=="shot" else 28),
					"moving player separates destinations "+str(value))
				_take(actor+"/home/"+destination,pick,rt,{"range":outward,"hit":hit,"arrival":returned,"distances":value})
	_compare()

func _edges() -> void:
	for ways in ["starts","stops"]:
		var score := V.idea(V.part("disk","on_hero",["slow"]),[],{"start":"hero_"+ways+"_moving"})
		var base := W.start(score,"Test",V.Compiler.blank(),{},0,{})
		t.check(base.ok and not base.plan.has("alternative"),"change of motion accepted")
		if not base.ok: continue
		var paint := W.illustrate(V.art(1),base.plan,base.draft,1,{})
		t.check(paint.ok,"priced motion response")
		if not paint.ok: continue
		var p := {"review":paint.review,"facts":base.reading.facts,"assigned":base.plan.assigned}
		var field := World.new()
		field.add(71,field.caster,900)
		var rt := Runtime.new(p.review,field)
		rt.monitor = Monitor.new()
		var span: int = rt.spell.cooldown+12
		var starts: Array = []
		var paid := []
		for n in span*5:
			var moving: bool = n/span in [1,3]
			# A stationary facing change is inert. Stop and restart in
			# the first running stretch, including a start on cooldown.
			if n==span+4: moving = false
			if moving: field.caster.x += 0.25 if n/span==1 else -0.25
			field.heading = Vector2.LEFT if n%2 else Vector2.RIGHT
			field.foes[71].pos = field.caster+Vector2(8,0)
			rt.step(n%5==0)
			for e in rt.events:
				if e.kind=="cast":
					starts.append(n)
					t.check((e.stride_before>0)==(ways=="stops") and (e.stride_now>0)==(ways=="starts"),"receipt retains actual displacement")
				if e.kind=="slow": paid.append(e.tick)
		var expected := [span,3*span] if ways=="starts" else [span+4,2*span,4*span]
		t.check(starts==expected and paid.size()==expected.size(),"only transitions launch once, no queued retry "+str([span,starts,paid]))
		_take(ways,p,rt,{"launch":starts,"slowed":paid})
	_compare()

func _rank() -> void:
	for actor in ["living_helper","shot"]:
		for size in ["largest","smallest"]:
			var pick := _compile(V.part(actor,"chase_"+size+"_enemy",["slow"]))
			if pick.is_empty(): continue
			var target := 8 if size=="largest" else 5
			for ties in [false,true]:
				var world := World.new()
				# Neither HP nor distance selects the requested extreme.
				world.add(1,world.caster+Vector2(38,0),100)
				world.add(8,world.caster+Vector2(175,-40),60)
				world.add(5,world.caster+Vector2(185,21),340)
				if not ties:
					world.foes[5].radius = 8.0
					world.foes[8].radius = 40.0
				var rt := Runtime.new(pick.review,world)
				rt.monitor = Monitor.new()
				var hits := []
				var locks := []
				for tick in 90:
					rt.step(tick==0)
					for event in rt.events:
						if event.kind=="acquire": locks.append(event.target)
						if event.kind=="slow": hits.append(event.target)
				var actual := 1 if ties else target
				t.check(not rt.fault and hits==[actual] and locks==[actual],"physical size and contact lock "+str([actor,size,ties,hits,locks]))
				t.check(rt.evidence.has("1."+size+"_hit")!=ties,"no rank proof without size contrast")
				if not ties: _take(actor+"/"+size,pick,rt,{"hits":hits,"locks":locks})
				else: rt.stop()
		_compare()

func _protection() -> void:
	var request := V.R.read([V.R.clause("player","guard"),V.R.clause("creation","guard")])
	var hero := _compile(V.part("disk","on_hero",["absorb_hits"]),[],"quick")
	if not hero.is_empty():
		var caster := Runtime.new(hero.review,World.new())
		caster.monitor = Monitor.new()
		caster.step(true)
		t.check(caster.absorb(0)==0 and M.assess(request,caster.monitor.result()).unconfirmed==[1,2],
			"a charged shield without a payment proves nothing")
		t.check(caster.absorb(4)==0 and caster.hero_absorbed==4 and caster.helper_absorbed==0 and
			M.assess(request,caster.monitor.result(),[1,2]).unconfirmed==[2],
			"only the exact paying source counts for hero protection")
		caster.stop()
	for tag in ["absorb","catch","helper_absorb"]:
		t.check(M.assess(request,{"episodes":[[[1,-1,[tag]]]]}).unconfirmed==[1,2],
			"generic block, interception and helper shield cannot prove hero payment "+tag)
	for order in ["nearest","farthest"]:
		var effect := "guard_helper_nearest_hero" if order=="nearest" else "guard_helper_farthest_from_hero"
		var source := V.part("living_helper","stay_here",[effect])
		var others := V.part("living_helper","stay_here",[],{"copies":2})
		var absent := W.start(V.idea(source),"Test",V.Compiler.blank(),{},0,{})
		t.check(not absent.ok and absent.feedback.code=="NO_GUARD_PAIR","require recipients instead of a player shield")
		var p := _compile(source,[V.after("independent_cast",others)],"quick")
		if p.is_empty(): continue
		t.check(p.review.data.bounds.vitality==16 and p.review.data.bounds.barrier==8,"two health pools and one bounded shield")
		var w := World.new()
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		rt.step(true)
		var helpers := rt.bodies.values().filter(func(b):return b.type==2)
		if helpers.size()!=2:
			t.check(false,"expected pair, got "+str(helpers.size()))
			rt.stop()
			continue
		var a: Dictionary = helpers[0]
		var b: Dictionary = helpers[1]
		var giver: Dictionary = rt.bodies.values().filter(func(body):return body.type==1).front()
		var anchor := w.caster
		var outward: Vector2 = b.pos.direction_to(a.pos)
		t.check(a.pos.distance_to(b.pos)>32,"distinct companions "+str([a.pos,b.pos]))
		t.check(rt.absorb(3.0)==3.0 and giver.guard_hp==8,"hero cannot use the ally pool")
		var history := []
		for side in [1,-1]:
			var expected: Dictionary = a if (side==1)==(order=="nearest") else b
			var other: Dictionary = b if expected.id==a.id else a
			w.caster = anchor+outward*75*side
			for helper in [a,b]:
				var key: int = helper.id+100*side+200
				w.add(key,helper.pos,400)
				w.foes[key].damage = 5 if side==-1 else 3
			rt.step(false)
			var blocked: Array = rt.events.filter(func(e):return e.kind=="absorb")
			var wounds: Array = rt.events.filter(func(e):return e.kind=="wound")
			t.check(blocked.size()==1 and blocked[0].id==giver.id and blocked[0].helper==expected.id and
				blocked[0].order==order and blocked[0].pos==expected.pos and blocked[0].amount==(3 if side==1 else 5),
				"measured live ranking "+str([order,side,blocked]))
			t.check(wounds.size()==1 and wounds[0].id==other.id and giver.guard_hp==(5 if side==1 else 0),
				"only unprotected victim is wounded "+str(wounds))
			history.append([w.caster,a.hp,b.hp,giver.guard_hp])
		var last: Dictionary = b if order=="nearest" else a
		w.add(999,last.pos,400)
		rt.step(false)
		t.check(rt.stats.blocked==8 and last.hp==1 and not rt.fault and rt.events.all(func(e):return e.kind!="absorb"),
			"same pool exhausted across changes "+str([rt.stats.blocked,last.hp]))
		t.check(rt.helper_absorbed==8 and rt.hero_absorbed==0 and
			M.assess(request,rt.monitor.result()).unconfirmed==[1,2],"real paid helper barrier cannot fulfill a hero guard")
		_take(effect,p,rt,history)
		_guard_tie(p,order)
	_compare()

func _guard_tie(p: Dictionary,order: String) -> void:
	var w := World.new()
	var rt := Runtime.new(p.review,w)
	rt.monitor = Monitor.new()
	rt.step(true)
	var helpers := rt.bodies.values().filter(func(b):return b.type==2)
	helpers.sort_custom(func(a,b):return a.id<b.id)
	var focus: Dictionary = helpers.front()
	var spread: Vector2 = w.caster.direction_to(focus.pos)
	var shot = _wound(w,900,10)
	shot.before = focus.pos+spread*55
	shot.after = focus.pos+spread*3
	rt.step(false,false,[shot])
	var paid: Array = rt.events.filter(func(e):return e.kind=="absorb")
	t.check(paid.size()==1 and paid[0].helper==focus.id and paid[0].distance==paid[0].runner_up and
		paid[0].amount==8 and focus.hp==6 and helpers.back().hp==8 and rt.stats.blocked==10 and shot.done,
		"stable tie, one claimed projectile, leftover damage "+str([order,paid,focus.hp,rt.stats.blocked]))
	var satisfied := M.assess(p.facts,rt.monitor.result(),p.assigned)
	t.check(not satisfied.unconfirmed.is_empty(),"tied targets cannot establish which rank was chosen")
	rt.stop()
