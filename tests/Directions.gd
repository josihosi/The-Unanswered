extends RefCounted
## Contact direction must follow the pivot. Corroborate with both coordinates,
## actor IDs and effect receipts so displacement totals cannot hide reversals.
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const A := preload("res://tests/ArenaCase.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")

func _strike(a: A, kind: String) -> bool:
	var p := V.piece("sweep","",V.touch(3,[kind]),{"aim":"radial","size":"large"})
	if not await a.begin("direction/pivot-"+kind,X.request(p)): return false
	var distances := {}
	for i in 3:
		var offset := Vector2.RIGHT.rotated(0.5*(i-1))*(44+32*i)
		var foe = a.unit(i+1,offset)
		distances[foe.serial] = offset.length()
	var immune = a.unit(4,Vector2(72,0),100,true)
	for i in 25: await a.step()
	var hits := a.events(kind)
	a.t.check(hits.size()==3 and immune.global_position==a.origin+Vector2(72,0),"three bounded ordinary impulses "+str(hits))
	for hit in hits:
		var diff: float = hit.pos.distance_to(hit.at)-hit.origin.distance_to(hit.at)
		a.t.check(hit.from.distance_to(a.origin)<0.01 and distances.has(hit.target) and
			absf(distances.get(hit.target,-1)-hit.origin.distance_to(hit.at))<0.01 and
			absf(diff-(15 if kind=="push" else -15))<0.01,"signed displacement from the wielder "+str(hit))
	a.t.check(a.rt.evidence.has("-1."+("outward" if kind=="push" else "inward")) and
		not a.rt.evidence.has("-1.force_reversed"),"causal displacement on the paid group")
	await a.finish()
	return true

func _attract(t) -> void:
	var p := V.piece("field","fixed",V.touch(2,["pull"]),{"aim":"between_foes","size":"large"})
	var plan := X.compose(p)
	for gap in [58,138]:
		var w := World.new()
		w.add(1,w.caster+Vector2(95,0))
		w.add(2,w.caster+Vector2(95,gap))
		var rt := Runtime.new(plan.review,w)
		rt.step(true)
		rt.step()
		var result: bool = gap==58
		t.check(is_equal_approx(w.foes[1].pos.distance_to(w.foes[2].pos),gap-30) and
			rt.evidence.has("1.converged")==result and rt.stats.displacement==30,
			"attraction alone cannot prove touch "+str(gap))
		rt.stop()
	var w := World.new()
	for i in 3: w.add(i+1,w.caster+Vector2([40,185,234][i],0))
	var rt := Runtime.new(plan.review,w)
	rt.step(true)
	rt.step()
	t.check(rt.evidence.has("1.converged") and w.foes[1].pos==w.caster+Vector2(40,0),
		"local pair selection leaves a closer singleton alone")
	rt.stop()

func _growth(t) -> void:
	var wish := V.sketch()
	wish.signature = [{"part":1,"rule":"grow_on_block"}]
	var base := D.edit(Compiler.blank(),{},0,"sketch",wish,{})
	var ward := V.piece("field","follow_owner",{"kind":"intercept","shots":1},
		{"aim":"radial","options":[{"kind":"barrier","hp":12}]})
	var checked := D.edit(base.draft,base.plan,1,"compose",V.behavior(ward),{})
	if not checked.ok:
		t.check(false,"combined reaction "+str(checked.feedback))
		return
	t.check(checked.draft.bodies[0].ramp.on=="block","contact and projectile protection share the gain")
	for blows in [0,1,3]:
		var rt := Runtime.new(checked.review,World.new())
		rt.step(true)
		for i in 3:
			if i<blows: rt.absorb(4)
			rt.step()
		var guard: Dictionary = rt.bodies.values().front()
		var proof := {"seen":{1:true},"evidence":rt.evidence}
		t.check(rt.stats.blocked==4*blows and guard.get("earned_radius",76)==76+18*blows and
			D.Bindings.missing(checked.draft,wish,proof).is_empty()==(blows>0) and
			guard.barrier==12-4*blows,"same ward grows after ordinary hits without gaining HP "+str(blows))
		rt.stop()
	var copy: Dictionary = checked.draft.duplicate(true)
	copy.bodies[0].ramp.on = "catch"
	t.check(not D.Bindings.missing(copy,wish).is_empty(),"interception alone cannot promise all-hit growth")
	copy.bodies[0].ramp.on = "block"
	copy.bodies[0].erase("utility")
	t.check(Compiler.compile(copy,true).has("code"),"dual protection requires a real absorption source")

func run(t):
	_attract(t)
	_growth(t)
	for k in ["push","pull"]:
		if not await _strike(A.new(t),k): return false
	return true
