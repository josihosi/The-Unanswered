extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Evidence := preload("res://scripts/spells/SpellEvidence.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")

func _leech(t) -> void:
	var drain := V.piece("projectile","return",{"kind":"drain","hits":1,"element":"venom"},{"aim":"radial"})
	var offer := X.compose(drain)
	for injured in [false,true]:
		var w := World.new()
		if injured: w.hp -= 14
		w.add(1,w.caster+Vector2(50,0))
		var rt := Runtime.new(offer.review,w)
		for i in 100: rt.step(i==0)
		var unseen := Evidence.unobserved(offer.draft,{"seen":{1:true},"evidence":rt.evidence})
		t.check(rt.stats.damage>0 and (rt.stats.healing>0)==injured and (unseen==[] if injured else unseen==[[1,"heal"]]),
			"only a return with actual healing proves recovery "+str(unseen))
		rt.stop()

func run(t):
	_leech(t)
	var shot := V.piece("projectile","straight",V.touch(1,["damage"]),{"aim":"radial"})
	var first := V.sketch()
	first.essentials = ["enemy_bounce","burn","custom_audio"]
	var sketch := D.edit(Compiler.blank(),{},0,"sketch",first,{})
	var plan := D.edit(sketch.draft,sketch.plan,1,"compose",V.behavior(shot),{})
	t.check(plan.ok and plan.feedback.missing_essentials==first.essentials and
		"compose" in D.surface(plan.plan,true,4).names,"missing intent gets an actionable opportunity to repair")
	var offered := D.edit(plan.draft,plan.plan,2,"offer",V.offer(),{})
	t.check(offered.spell.data.style.fit=="approximate" and offered.spell.data.style.omissions==["motion","effect"],
		"empty model omissions cannot claim a match to absent requirements")
	var bad := V.sketch()
	bad.avoid = ["damage"]
	var blocked := D.edit(Compiler.blank(),{},0,"sketch",bad,{})
	for effects in [["damage"],["burn"],["charm"]]:
		var attempt := shot.merged({"contact":V.touch(1,effects)},true)
		var edited := D.edit(blocked.draft,blocked.plan,1,"compose",V.behavior(attempt),{})
		t.check(not edited.ok and edited.feedback.code=="FORBIDDEN_EFFECT" and blocked.draft.bodies.is_empty(),
			"explicit negative blocks indirect as well as direct damage "+str(effects))
	var child := V.piece("field","fixed",V.touch(2,["push"],"neutral","repeat"),
		{"options":[X.attach("victim_only")],"aim":"radial"})
	var combined := X.compose(shot,[V.child("on_touch",child)])
	var w := World.new()
	w.add(1,w.caster+Vector2(40,0),100,true)
	var rt := Runtime.new(combined.review,w)
	for i in 55: rt.step(i==0)
	var proof := {"seen":{1:1,2:1},"evidence":rt.evidence}
	var unseen := Evidence.unobserved(combined.draft,proof)
	t.check(rt.stats.damage>0 and rt.stats.displacement==0 and unseen.has([-2,"push"]) and unseen.has([2,"repeat_victim"]),
		"a spawned child that never moved the target stays unproved")
	t.check(not unseen.has([-1,"damage"]),"independent main damage remains proved")
	rt.stop()
	w = World.new()
	w.add(1,w.caster+Vector2(40,0))
	rt = Runtime.new(combined.review,w)
	for i in 55: rt.step(i==0)
	proof.evidence = rt.evidence
	t.check(rt.stats.displacement==30 and Evidence.unobserved(combined.draft,proof).is_empty(),"actual repeated impulses prove the smaller claim")
	rt.stop()
	var a := A.new(t)
	var wish := V.sketch()
	wish.essentials = ["slow","custom_audio","wall_bounce"]
	wish.avoid = ["damage"]
	var safer := V.piece("projectile","straight",V.touch(2,["slow"]),{"aim":"radial","options":[{"kind":"walls","bounces":1,"gain":15,"reset":"hit"}]})
	var r := {"compact":V.steps(wish,V.behavior(safer))}
	if not await a.begin("X16/partial",r): return false
	t.check(a.rt.spell.style.fit=="approximate" and a.rt.spell.style.omissions==["effect"],
		"actual bound card cannot hide missing sound")
	a.unit(1,Vector2(46,0))
	await a.drain()
	t.check(a.rt.stats.slow>0 and a.units[1].hp==100 and a.ticks("wall").is_empty(),
		"actual accepted alternative has slow, no substituted damage and no false collision")
	var notice := Lines.caution({"missing":["custom_audio"],"not_confirmed":[[1,"wall_bounce"]]},true)
	t.check("custom sound" in notice and "wall rebound" in notice and "Unconfirmed" in notice,
		"authored card distinguishes unavailable from unobserved")
	await a.finish()
	return true
