extends RefCounted
## Synthetic decisions, never suggestions for the remote model. Require an
## effect in the resolver and contrast the nearest wrong interpretation.
const V := preload("res://tests/ActionFlow.gd")
const R := preload("res://tests/WishFlow.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const A := preload("res://tests/ArenaCase.gd")
const Observer := preload("res://scripts/spells/ActionWitness.gd")
var t

static func setup(clauses: Array, proposal: Dictionary, assigns: Array, profile := "lasting", avoid := []) -> Dictionary:
	var words := R.packet_for(R.read(clauses,avoid))
	var read := D.Reading.accept(words,"Fictional arena")
	if read.has("code"): return {"ok":false,"feedback":read}
	var first := D.interpreted(V.Compiler.blank(),{},0,"sketch_action",proposal.merged({"bind_parts":assigns}),{},read.facts)
	if not first.ok: return first
	return D.edit(first.draft,first.plan,1,"compose_action",V.selection(profile,first.plan.actions.then.size()),{})

func _test(s: Dictionary, label: String) -> bool:
	t.check(s.ok,label+" "+str(s.feedback.get("code","")))
	return s.ok

func _reach() -> void:
	var shot := V.act("projectile","seek",["hurt"],"nothing",{"traits":["grow_after_hit"],"toward":"right"})
	var clause := R.clause("creation","extend","any","hit_streak_until_miss","repeated")
	var plan := setup([clause],V.sketch(shot),[1],"quick")
	if not _test(plan,"bound reach"): return
	var w := World.new()
	var rt := Runtime.new(plan.review,w)
	rt.monitor = Observer.new()
	w.add(1,w.caster+Vector2.RIGHT*56,1000)
	var witness := rt.monitor
	var lengths := []
	var resets := 0
	for distance in [64,120,300,120]:
		var tip := 0.0
		w.foes[1].pos = w.caster+Vector2.RIGHT*distance
		w.foes[1].previous = w.foes[1].pos
		for tick in rt.spell.cooldown:
			rt.step(tick==0)
			for event in rt.events:
				if event.kind=="miss_reset": resets += 1
			for b in rt.bodies.values(): tip = maxf(tip,b.pos.distance_to(w.caster))
		lengths.append(roundi(tip))
	var learned := M.assess(R.read([clause]),witness.result())
	t.check(lengths==[96,108,120,96] and resets==1 and learned.unconfirmed.is_empty(),"hit reach, hit again, miss, reset "+str([lengths,resets,learned]))
	rt.stop()

func _impulse() -> bool:
	var a := A.new(t)
	var article := V.sketch(V.act("sweep","natural",["fear_this_object"],"nothing",{"toward":"right"}))
	var clause := R.clause("foe","be_pushed","hero","on_contact")
	var wish := R.read([clause],["damage"])
	if not await a.begin("events/physical",{"compact":R.flow(wish,article,["met"],"wide")}): return false
	a.rt.monitor = Observer.new()
	var foe = a.unit(1,Vector2.RIGHT*55)
	var start: Vector2 = foe.global_position
	var boss = a.unit(2,Vector2.RIGHT*116,100,true)
	await a.finish()
	var facts: Dictionary = a.rt.monitor.result()
	t.check(a.events("fear").is_empty() and a.events("push").size()==1 and foe.global_position.distance_to(a.origin)>start.distance_to(a.origin)+29,"the victim moves away from the player without fear")
	t.check(foe.hp==100 and boss.global_position==a.origin+Vector2.RIGHT*116 and a.rt.stats.control==0,"no implicit harm, boss shove or control")
	t.check(M.assess(wish,facts).unconfirmed.is_empty() and M.assess(R.read([R.clause("foe","flee","hero")]),facts).unconfirmed==[1],"physical impulse and retreat remain different observations")
	return true

func _dose() -> bool:
	var a := A.new(t)
	var article := V.sketch(V.act("projectile","seek",["hurt"]))
	var wish := R.read([R.clause("foe","poison")])
	if not await a.begin("events/doses",{"compact":R.flow(wish,article,["met"])}): return false
	a.rt.monitor = Observer.new()
	var foe = a.unit(1,Vector2.RIGHT*55)
	while a.events("hit").is_empty() and a.rt.tick<40: await a.step()
	t.check(foe.hp==100,"no immediate damage substituted")
	for gap in 4:
		for k in 15: await a.step()
		t.check(foe.hp==100-2*(gap+1),"metered dose "+str(gap))
	await a.finish()
	var proof: Dictionary = a.rt.monitor.result()
	t.check(M.assess(wish,proof).unconfirmed.is_empty() and M.assess(R.read([R.clause("foe","burn")]),proof).unconfirmed==[1],"poison needs an actual toxic payment")
	var appearance := V.sketch(V.act("area","stay_here",["slow"]))
	var plain := V.build(appearance)
	if _test(plain,"palette control"):
		var w := World.new()
		var idle := Runtime.new(plain.review,w)
		idle.monitor = Observer.new()
		w.add(1,w.caster,50)
		for i in 90: idle.step(i==0)
		t.check(M.assess(wish,idle.monitor.result()).unconfirmed==[1] and w.foes[1].hp==50,"a slow cannot confirm poison")
		idle.stop()
	return true

func _life() -> bool:
	var source := V.act("familiar","stay_here")
	var result := V.act("area","stay_here",["slow"])
	var article := V.sketch(source,[V.after("after_half_second",result)])
	var wish := R.read([R.clause("creation","vulnerable"),R.clause("creation","change_form","any","if_survives")])
	for lethal in [false,true]:
		var a := A.new(t)
		if not await a.begin("events/survive-"+str(lethal),{"compact":R.flow(wish,article,["met","met"],"quick",[1,2])}): return false
		a.rt.monitor = Observer.new()
		var foe = a.unit(1,Vector2.RIGHT*20)
		foe.damage_timer = 0
		foe.damage = 8 if lethal else 0
		await a.finish()
		var outcome := M.assess(wish,a.rt.monitor.result(),[1,2])
		t.check(a.ticks("destroyed")==([31] if lethal else []) and a.ticks("slow")==([] if lethal else [49]),"changing form requires survival "+str([a.ticks("destroyed"),a.ticks("slow")]))
		t.check(outcome.unconfirmed==([2] if lethal else []),"HP and expiry linked to the same actor "+str(outcome))
	return true

func _escape() -> bool:
	var source := V.act("projectile","seek",[], "nothing",{"toward":"nearest"})
	var child := V.act("area","wear_on_hero",[],"move_opposite",{"toward":"left"})
	var plan := V.sketch(source,[V.after("when_parent_appears",child)])
	var wish := R.read([R.clause("creation","rise"),R.clause("player","evade","any","after_previous")])
	var a := A.new(t)
	if not await a.begin("events/escape",{"compact":R.flow(wish,plan,["met","met"],"far",[1,2])}): return false
	a.rt.monitor = Observer.new()
	a.unit(1,Vector2(90,0))
	a.unit(2,Vector2(-45,0))
	await a.finish()
	var checks := M.assess(wish,a.rt.monitor.result(),[1,2])
	var motions := a.events("evade")
	t.check(checks.unconfirmed.is_empty() and not a.events("land").is_empty() and motions.size()==6 and motions.front().tick>a.ticks("land").front(),"propulsion begins after a visible landing "+str(checks))
	t.check(motions.all(func(item):return item.gap>item.previous_gap and (item.pos-item.from).length()<=20.001) and a.rt.stats.travel<=120.001,"every step increases actual nearest clearance and pays full travel")
	var bare := World.new()
	t.check(D.Options.Utility.escape(bare,20).is_empty(),"no invented threat")
	bare.move_owner(World.ARENA.position+World.OWNER_HALF)
	bare.add(1,bare.caster+Vector2(40,40),100,true)
	t.check(D.Options.Utility.escape(bare,20).is_empty(),"a corner without a safer route grants no displacement")
	var locked := D.schema("sketch_action",0,true,1,["movement"])
	t.check("move_to_safety" not in locked["$defs"].action.properties.hero.enum,"an explicit movement ban still applies")
	return true

func _walk_intervals() -> void:
	# Step 15 is divisible by both intervals. An ordinary observed cast
	# must be attributed to the condition of its own launch rule.
	for interval in [3,5]:
		var wanted := "every_third_step" if interval==3 else "every_fifth_step"
		var other := "every_fifth_step" if interval==3 else "every_third_step"
		var asked := R.clause("creation","wave","any",wanted)
		var wrong := R.clause("creation","wave","any",other)
		var actor := V.act("area","wear_on_hero",["slow"],"nothing",{"only_when":other})
		var proposal := V.sketch(actor,[],{"trigger":"auto"})
		var s := setup([asked],proposal,[1],"quick")
		if not _test(s,"correct walking interval"): return
		var w := World.new()
		w.add(1,w.caster+Vector2.RIGHT*36,100000)
		var rt := Runtime.new(s.review,w)
		rt.monitor = Observer.new()
		var launches := []
		for tick in 48*15:
			w.before = w.caster
			w.caster.x += 1 if tick%200<100 else -1
			rt.step()
			for e in rt.events:
				if e.kind=="cast": launches.append(e.stride)
		var facts := rt.monitor.result()
		t.check(rt.strides==15 and launches==([3,6,9,12,15] if interval==3 else [5,10,15]),
			"real launch cadence "+str(interval)+" "+str(launches))
		t.check(M.assess(R.read([asked]),facts,[1]).unconfirmed.is_empty() and
			M.assess(R.read([wrong]),facts,[1]).unconfirmed==[1],"a shared multiple cannot certify a different cadence")
		rt.stop()

func _walk_lineage() -> void:
	var actor := V.act("area","wear_on_hero",["slow"])
	var plan := V.sketch(actor,[V.after("also_on_cast",actor.duplicate(true)),V.after("when_parent_appears",actor.duplicate(true),"first")])
	var a := R.clause("creation","appear","any","every_third_step")
	var b := R.clause("creation","appear","any","every_fifth_step")
	var s := setup([a,b],plan,[1,2],"quick")
	if not _test(s,"independent step branches"): return
	var w := World.new()
	w.add(1,w.caster+Vector2.RIGHT*20,50000)
	var rt := Runtime.new(s.review,w)
	rt.monitor = Observer.new()
	for tick in 48*15:
		w.before = w.caster
		w.caster.x += 1 if tick%200<100 else -1
		rt.step()
	var seen := rt.monitor.result()
	t.check(rt.strides==15 and not seen.episodes.is_empty() and seen.episodes.back().size()==3,
		"the two independent parents and a child share the fifteenth stride")
	for i in [1,2,3]:
		var missing: Array = M.assess(R.read([a,b]),seen,[i,i]).unconfirmed
		t.check(missing==([1] if i==2 else [2]),"only the actual child inherits the walking gate of part one "+str(i))
	rt.stop()

func _walking() -> bool:
	for interval in [3,5]:
		var clauses := R.read([R.clause("creation","wave","any","every_third_step" if interval==3 else "every_fifth_step")])
		var actor := V.act("area","wear_on_hero",["slow"],"nothing",{"only_when":"moving"})
		var a := A.new(t)
		if not await a.begin("events/stride-"+str(interval),{"compact":R.flow(clauses,V.sketch(actor),["met"],"quick")}): return false
		a.rt.monitor = Observer.new()
		for i in 90: await a.step()
		t.check(a.rt.stats.casts==0 and a.rt.strides==0 and a.events("spawn").is_empty(),"standing still never emits a step")
		var target = a.unit(1,Vector2.RIGHT*(48.0*interval+42))
		Input.action_press("move_right")
		for i in 180:
			await a.step()
			if a.rt.strides>=interval: break
		Input.action_release("move_right")
		t.check(a.rt.strides==interval and a.events("cast").size()==1 and a.ticks("cast")==[a.ticks("stride").back()] and a.events("cast").front().stride==interval,"launch on precisely the counted stride "+str(a.ticks("cast")))
		var walk: float = a.origin.distance_to(a.main.player.global_position)
		t.check(walk>=48*interval and walk<48*interval+12,"measured walking only "+str(walk))
		for i in 220: await a.step()
		t.check(a.rt.strides==interval and a.events("slow").size()==1 and target.hp==100,"one expanding, non-damaging wave and no repeated trigger after stopping")
		t.check(M.assess(clauses,a.rt.monitor.result()).unconfirmed.is_empty(),"actor born on the counted stride")
		await a.finish()
	return true

func _segment() -> bool:
	for block in [true,false]:
		var field := V.act("area","stay_here",["knock_away"] if block else ["slow"],"nothing",{"toward":"right"})
		var terms := [R.clause("creation","wall","placed_in_front") if block else R.clause("creation","bridge")]
		var wish := R.read(terms,["damage"])
		var a := A.new(t)
		var sketch := V.sketch(field)
		var result := setup(terms,sketch,[1],"lasting",["damage"])
		if not _test(result,"link endpoints "+str(result.feedback.get("field",""))): return false
		if not await a.begin("events/segment-"+str(block),{"compact":R.flow(wish,sketch,["met"])}): return false
		a.rt.monitor = Observer.new()
		var x := 88 if block else 0
		var inside = a.unit(1,Vector2(x,0))
		var outside = a.unit(2,Vector2(x,130))
		var start: Vector2 = inside.global_position
		await a.finish()
		t.check(a.rt.stats.peak_links==1 and a.events("formation").size()==2 and a.events("formation")[0].pos.distance_to(a.events("formation")[1].pos)==160,"one real connector across two spaced endpoints")
		t.check(a.events("hit").size()==1 and a.events("hit")[0].target==inside.serial and outside.global_position==a.origin+Vector2(x,130),"effect requires touching the actual line")
		t.check(a.events("stun").size()==int(block) and a.events("slow").size()==int(not block) and inside.global_position.x-start.x==(30 if block else 0),"contact stopping versus movement reduction")
		var evidence: Dictionary = a.rt.monitor.result()
		t.check(M.assess(wish,evidence).unconfirmed.is_empty() and D.Proof.assess(a.game.book.design.actions,evidence).unverified.is_empty(),"proof follows the line to both emitters "+str([M.assess(wish,evidence),D.Proof.assess(a.game.book.design.actions,evidence)]))
	return true

func _visits() -> bool:
	var parent := V.act("familiar","follow_behind")
	var child := V.act("area","stay_here",["slow"])
	var sketch := V.sketch(parent,[V.after("nearby_death",child)])
	var terms := [R.clause("creation","visit","any","nearby_death","several"),R.clause("offspring","appear","any","after_arrival")]
	var wish := R.read(terms)
	var input := setup(terms,sketch,[1,2],"far")
	if not _test(input,"compile waypoint visit"): return false
	var a := A.new(t)
	if not await a.begin("events/visit",{"compact":R.flow(wish,sketch,["met","met"],"far",[1,2])}): return false
	a.rt.monitor = Observer.new()
	var sites := [Vector2(150,0),Vector2(-160,0),Vector2(60,40)]
	for i in sites.size():
		a.unit(10+i,sites[i],10)
		a.unit(20+i,sites[i]+Vector2(0,24))
	a.unit(60,Vector2.RIGHT*594,10)
	for i in 13:
		if i==4: a.units[60].take_hit(10)
		if i in [5,8,10]: a.units[10+[5,8,10].find(i)].take_hit(10)
		await a.step()
	t.check(a.events("remember").size()==2 and a.events("visited").is_empty() and a.events("slow").is_empty(),"storing a site neither targets the removed foe nor casts immediately")
	await a.finish()
	var children := a.events("spawn").filter(func(entry):return entry.type==2)
	var visits := a.events("visited")
	t.check(children.size()==2 and visits.size()==2 and a.events("slow").size()==2 and a.rt.stats.kills==0,"exactly two visits and no extra kill credit")
	if children.size()==2 and visits.size()==2:
		for i in 2:
			t.check(children[i].tick==visits[i].tick and children[i].pos==a.origin+sites[i] and visits[i].duration>5,"physical arrival before child "+str(i))
	var evidence := M.assess(wish,a.rt.monitor.result(),[1,2])
	t.check(evidence.unconfirmed.is_empty(),"two serials and their own visits "+str(evidence))
	return true

func _passenger() -> void:
	var conditions := [R.clause("creation","carry"),R.clause("foe","release")]
	for mode in ["moving","stationary","stun"]:
		var form := V.act("familiar","stay_here",["stun"] if mode=="stun" else ["carry_enemy"],"nothing",{"toward":"right"})
		if mode=="moving": form = V.act("familiar","fly",["slow"],"nothing",{"toward":"right"})
		var result := setup(conditions,V.sketch(form),[1,1] if mode=="moving" else [0,0],"lasting")
		if not _test(result,mode): return
		var w := World.new()
		var rt := Runtime.new(result.review,w)
		rt.monitor = Observer.new()
		w.add(1,w.caster+Vector2.RIGHT*(45 if mode=="moving" else 2),100)
		var taken := Vector2.INF
		var freed := Vector2.INF
		for n in 110:
			rt.step(n==0)
			for e in rt.events:
				if e.kind=="hold": taken = e.pos
				if e.kind=="release": freed = e.pos
		var evidence := M.assess(R.read(conditions),rt.monitor.result(),[1,1])
		var unseen := [] if mode=="moving" else [1] if mode=="stationary" else [1,2]
		t.check(evidence.unconfirmed==unseen,"distinguish actual travel, confinement and stun "+mode+" "+str(evidence))
		t.check(w.foes[1].hp==100 and not w.foes[1].held and freed.is_finite() and
			(mode!="moving" or (taken.is_finite() and taken.distance_to(freed)>=12 and w.foes[1].pos==freed)),
			"ordinary live foe restored at the end of the trip "+mode+" "+str([taken,freed]))
		rt.stop()

func run(runner) -> bool:
	t = runner
	_reach()
	_walk_intervals()
	_walk_lineage()
	_passenger()
	if not await _visits(): return false
	if not await _segment(): return false
	if not await _walking(): return false
	if not await _escape(): return false
	if not await _impulse(): return false
	if not await _dose(): return false
	return await _life()
