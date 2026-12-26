extends RefCounted
## Compare a selected reference to a deliberately different one at runtime.
const V := preload("res://tests/ActionFlow.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const W := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Watch := preload("res://scripts/spells/ActionWitness.gd")
const A := preload("res://tests/ArenaCase.gd")

static func examples() -> Dictionary:
	var rear := V.act("area","follow_behind",["slow"],"nothing",{"only_when":"behind"})
	var inward := V.act("area","stay_here",["slow"],"heal_inside")
	var circle := V.act("projectile","orbit_foe",[],"nothing",{"toward":"nearest"})
	var reply := V.act("area","stay_here",["hurt"],"nothing",{"toward":"only_struck_enemy"})
	var fright := V.act("familiar","stay_here",["fear_this_object"],"nothing",{"toward":"right","traits":["in_front"]})
	var site := V.act("area","arena_center",["slow"])
	return {"arc":V.sketch(circle,[V.after("after_full_turn",reply)]),"rear":V.sketch(rear),"field":V.sketch(inward),
		"object":V.sketch(fright),"site":V.sketch(site)}

func _orbit(t,design: Dictionary) -> void:
	var pick := V.build(design,"lasting")
	if not pick.ok:
		t.check(false,"orbit setup "+str(pick.feedback))
		return
	for disappears in [false,true]:
		var w := W.new()
		w.add(1,w.caster+Vector2(120,0))
		w.add(2,w.caster+Vector2(145,4))
		var rt := Runtime.new(pick.review,w)
		rt.monitor = Watch.new()
		var shots := 0
		var turns := 0
		var t0 := -1
		for i in 152:
			if i==30 and disappears: w.foes.erase(1)
			if w.foes.has(1): w.foes[1].pos.y += 0.12
			rt.step(i==0)
			for e in rt.events:
				if e.kind=="lap":
					turns += 1
					t0 = i
					t.check(e.target==1 and e.degrees>=359.95 and e.duration>=103,"one physical turn about the original moving target")
				if e.kind=="spawn" and e.type==2:
					shots += 1
					t.check(t0==i and e.pos.distance_to(w.foes[1].pos)<.1,"the completed circuit releases from its center")
		t.check(rt.fault=="" and w.foes[2].hp==100 and turns==int(not disappears) and shots==turns,"lost center must never transfer to a bystander "+str([turns,shots,rt.fault]))
		t.check((rt.stats.damage>0)==(not disappears),"no early damage on an incomplete turn")
		if not disappears:
			var result := D.Proof.assess(pick.plan.actions,rt.monitor.result())
			t.check(result.unverified.is_empty(),"circuit proof "+str(result))
		rt.stop()

func _occupy(t,idea: Dictionary) -> void:
	var offer := V.build(idea,"lasting")
	if not offer.ok:
		t.check(false,"occupancy setup "+str(offer.feedback))
		return
	for eligible in [false,true]:
		var w := W.new()
		var origin := w.caster
		w.hp = 30
		w.add(1,origin)
		var rt := Runtime.new(offer.review,w)
		rt.monitor = Watch.new()
		var heal := []
		for i in 100:
			w.caster = origin if i<10 or (eligible and i>=30) else origin+Vector2(120,0)
			rt.step(i==0)
			for e in rt.events:
				if e.kind=="recovery":
					heal.append(i)
					t.check(i>=41 and e.duration>=12 and e.inside and e.pos.distance_to(e.at)<=e.radius,"pay after a continuous stay")
		t.check(heal.size()==int(eligible) and w.hp==30+4*int(eligible) and rt.stats.slow>0 and rt.fault=="","same field, separate recipients "+str(heal))
		rt.stop()

func _positions(t,ideas: Dictionary) -> void:
	for key in ["rear","site"]:
		var offer := V.build(ideas[key],"lasting")
		if not offer.ok:
			t.check(false,"placement setup "+str(offer.feedback))
			continue
		var w := W.new()
		w.caster += Vector2(300,0)
		w.add(1,W.ARENA.get_center())
		w.add(2,w.caster-Vector2(20,0))
		w.add(3,w.caster+Vector2(20,0))
		var rt := Runtime.new(offer.review,w)
		rt.monitor = Watch.new()
		for tick in 8: rt.step(tick==0)
		t.check(w.foes[3].slow==0 and rt.fault=="","no effect in front on spawn")
		t.check((w.foes[1].slow>0)==(key=="site") and (w.foes[2].slow>0)==(key=="rear"),"distinct world/heading frames "+key)
		if key=="site":
			var result := D.Proof.assess(offer.plan.actions,rt.monitor.result())
			t.check(result.unverified.is_empty(),"stationary actor in center "+str(result))
		else:
			t.check(rt.monitor.result().gates.get("1.behind")==3,"both sides were exercised")
		rt.stop()

func _escape(t,idea: Dictionary) -> bool:
	for center in ["fear_this_object","scare_away"]:
		var plan := idea.duplicate(true)
		plan.first.foes = [center]
		var a := A.new(t)
		if not await a.begin("frame/"+center,{"compact":V.calls(plan,"lasting")}): return false
		var foe = a.unit(1,Vector2(45,0))
		foe.speed = 60
		var boss = a.unit(2,Vector2(75,0),100,true)
		var at: Vector2 = foe.global_position
		for tick in 10: await a.step()
		t.check(foe.order=="fear" and boss.order=="","ordinary enemies only "+center)
		t.check((foe.global_position.x-at.x)*(1 if center=="scare_away" else -1)>1,"different flight references actually reverse travel "+center)
		await a.finish()
	return true

func run(t):
	var ideas := examples()
	_orbit(t,ideas.arc)
	_occupy(t,ideas.field)
	_positions(t,ideas)
	return await _escape(t,ideas.object)
