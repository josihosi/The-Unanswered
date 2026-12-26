extends RefCounted
## Measure placement, travel, identity and activation on the real arena clock.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")

func _reject(t) -> void:
	var hit := V.touch(1,["damage"])
	var airborne := V.piece("projectile","lob",hit)
	var plain := V.piece("companion","straight",hit)
	var row := {"kind":"placement","offset":60,"spacing":"row"}
	for part in [airborne.merged({"aim":"movement"},true),
			airborne.merged({"options":[X.attach("owner")]},true),
			airborne.merged({"options":[X.stage(18,"return")]},true),
			V.piece("ring","fall",hit),
			plain.merged({"options":[row]},true),
			V.piece("field","orbit",hit,{"copies":2,"options":[row]})]:
		t.check(not X.compose(part).ok,"bounded geometry "+str(part))
	t.check(X.compose(plain,[V.child("on_land",plain)]).feedback.code=="NO_FLIGHT","no fictional landing event")
	var checked := X.compose(airborne)
	if not checked.ok:
		t.check(false,"flight compile "+str(checked.feedback))
		return
	for forged in [{"flight":1},{"flight":"teleport"},{"layout":"row"},{"layout":["row"]}]:
		var item: Dictionary = checked.draft.duplicate(true)
		item.bodies[0].merge(forged,true)
		t.check(Compiler.compile(item,true).has("code"),"reject invalid sealed geometry "+str(forged))
	var capped := World.new()
	capped.focus = capped.caster+Vector2(15000,0)
	var aimed := X.compose(airborne.merged({"aim":"cursor"},true))
	var rt := Runtime.new(aimed.review,capped)
	rt.step(true)
	t.check(rt.bodies.size()==1 and rt.bodies.values()[0].goal.distance_to(capped.caster)==480,
		"world aim is sampled once and range limited")
	rt.stop()

func _lob(a: A) -> bool:
	var t = a.t
	var missile := V.piece("projectile","straight",V.PASSIVE,{"aim":"cursor"})
	var field := V.piece("field","fixed",V.touch(2,["damage"]),{"aim":"radial","size":"small"})
	var request := X.request(missile,[V.child("on_spawn",field,"arc")])
	request.compact[0][1].signature = [{"part":1,"rule":"arc_to_aim"},{"part":2,"rule":"after_landing"}]
	if not await a.begin("geometry/landing",request): return false
	var under = a.unit(1,Vector2(40,-120))
	var goal = a.unit(2,Vector2(80,0))
	await a.step()
	if a.events("destination").is_empty():
		t.check(false,"missing landing site")
		return false
	var ticket: Dictionary = a.events("destination").front()
	var point: Vector2 = ticket.at
	t.check(point.distance_to(a.origin+Vector2(80,0))<1,"cursor world point retained")
	a.main.player.point_at_world(a.origin+Vector2(180,-180))
	var apex := a.origin.y
	for i in range(ticket.duration-1):
		await a.step()
		for b in a.rt.bodies.values(): apex = minf(apex,b.pos.y)
	t.check(apex<a.origin.y-110 and under.hp==100 and goal.hp==100 and a.events("land").is_empty() and
		a.events("spawn").size()==1,"upward arc has neither ground collision nor early secondary")
	await a.step()
	t.check(a.events("land").size()==1 and a.events("land")[0].pos==point and
		a.events("spawn").size()==2 and a.events("spawn")[1].pos==point and
		a.events("spawn")[1].parent==ticket.id,"one reaction at original point after actual flight")
	for j in 5: await a.step()
	t.check(goal.hp<100 and under.hp==100 and a.rt.evidence.has("1.lob"),"only foe in landing field takes damage")
	await a.finish()
	return true

func _ranked(a: A, crowded: bool) -> bool:
	var t = a.t
	var satellite := V.piece("companion","fall",V.touch(1,["damage"]),{"aim":"strongest"})
	if not await a.begin("geometry/rank-"+str(crowded),X.request(satellite)): return false
	var target = a.unit(1,Vector2(180,0),180.0)
	var other = a.unit(2,Vector2(44,0)) if crowded else null
	await a.step()
	if a.events("destination").is_empty():
		t.check(false,"missing ranked destination")
		return false
	var site: Dictionary = a.events("destination")[0]
	t.check(site.target==target.serial and site.pos.distance_to(target.global_position+Vector2.UP*120)<1 and
		site.has("runner_up")==crowded,"falls onto the chosen serial")
	if crowded: t.check(site.selected_hp==180 and site.runner_up==other.serial and site.other_hp==100,"real ranking comparison")
	for i in site.duration:
		a.place(1,Vector2(180,i))
		await a.step()
		if i<site.duration-1: t.check(target.hp==180,"airborne objects cannot contact on the way down")
	t.check(target.hp<180 and (not crowded or other.hp==100) and a.rt.evidence.has("1.ranked_hit")==crowded and
		a.rt.evidence.has("1.fall") and a.events("land").size()==1,"real paid HP ranking needs an alternative")
	await a.finish()
	return true

func _formation(a: A, mode: String) -> bool:
	var part := V.piece("companion","follow_owner",V.touch(1,["slow"]),{"copies":3,"aim":"cursor",
		"options":[{"kind":"placement","spacing":mode,"offset":60}]})
	if not await a.begin("geometry/"+mode,X.request(part)): return false
	var first = a.unit(1,Vector2(60,44))
	var second = a.unit(2,Vector2(104,0))
	for i in 6: await a.step()
	var group := a.events("formation")
	var row := mode=="row"
	a.t.check(group.size()==3 and group[0].dir==group[2].dir and
		is_equal_approx(group[0].pos.distance_to(group[2].pos),88.0) and
		group[1].pos.distance_to(a.origin+Vector2(60,0))<1,"actual parallel formation "+mode)
	a.t.check((first.slow_factor<1)==row and (second.slow_factor<1)!=row and
		a.rt.evidence.has("1."+mode),"orientation changes which enemy is affected "+mode)
	await a.finish()
	return true

func _closing(a: A) -> bool:
	var t = a.t
	var hit := V.touch(2,["damage"])
	var p := V.piece("closing_sweep","",hit,{"aim":"cursor","size":"large"})
	var request := X.request(p)
	request.compact[0][1].signature = [{"part":1,"rule":"close_inward"}]
	if not await a.begin("geometry/counter-rotation",request): return false
	var left = a.unit(1,Vector2(78,-80))
	var right = a.unit(2,Vector2(78,80))
	var tip = a.unit(3,Vector2(120,0))
	var outside = a.unit(4,Vector2(-60,0))
	var gaps := []
	for i in 20:
		await a.step()
		var blades: Array = a.rt.bodies.values()
		if blades.size()==2: gaps.append(blades[0].pos.distance_to(blades[1].pos))
		if i==10:
			t.check(left.hp<100 and right.hp<100 and tip.hp==100,"opposite outer arcs hit before center")
	t.check(gaps.size()==20 and gaps[0]>220 and gaps[9]<gaps[0] and gaps[18]<0.5 and
		a.events("close").size()==2 and tip.hp<100 and outside.hp==100,"colliders converge with the two moving tips")
	t.check(a.rt.stats.damage<=a.rt.spell.bounds.damage,"both blades paid separately")
	await a.finish()
	return true

func _pair(a: A) -> bool:
	var p := V.piece("field","fixed",V.touch(2,["pull"]),{"aim":"between_foes",
		"options":[{"kind":"force","distance":30}]})
	var request := X.request(p)
	request.compact[0][1].signature = [{"part":1,"rule":"pull_pair"}]
	if not await a.begin("geometry/midpoint",request): return false
	var first = a.unit(1,Vector2(165,-38))
	var boss = a.unit(2,Vector2(165,0),300,true)
	await a.step()
	a.t.check(a.rt.stats.casts==0 and a.events("pair").is_empty(),"boss cannot fill a missing pair or cost recharge")
	var other = a.unit(3,Vector2(165,38))
	a.press()
	await a.step()
	var bystander = a.unit(4,Vector2(165,12))
	for j in 3: await a.step()
	var pair := a.events("pair")
	a.t.check(pair.size()==1 and pair[0].first==first.serial and pair[0].second==other.serial and
		pair[0].pos==a.origin+Vector2(165,0),"exact two serials and midpoint")
	a.t.check(first.global_position.distance_to(other.global_position)<17 and a.rt.stats.displacement>59 and
		a.events("converge").size()==1 and a.rt.evidence.has("1.converged") and
		boss.global_position==a.origin+Vector2(165,0) and bystander.global_position==a.origin+Vector2(165,12),
		"only the original pair moves toward their midpoint")
	await a.finish()
	return true

func run(t):
	if not await _closing(A.new(t)): return false
	if not await _pair(A.new(t)): return false
	_reject(t)
	if not await _lob(A.new(t)): return false
	for crowded in [true,false]:
		if not await _ranked(A.new(t),crowded): return false
	for mode in ["row","column"]:
		if not await _formation(A.new(t),mode): return false
	return true
