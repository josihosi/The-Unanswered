extends RefCounted
## Contrasting typed choices with independent measurements in the actual
## resolver. No words from a player or a remote decision are supplied here.
const V := preload("res://tests/ActionFlow.gd")
const R := preload("res://tests/WishFlow.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Witness := preload("res://scripts/spells/ActionWitness.gd")
var t

func _spin() -> void:
	for anchor in ["hero","nearest_foe"]:
		var samples := {}
		var judgments := {}
		for direction in ["counterclockwise","clockwise"]:
			var raw := R.packet_for(R.read([R.clause("creation","circle",anchor)]))
			raw.essential[0].event = "object_circles_"+direction
			var locked := D.Reading.accept(raw,"Typed")
			t.check(locked.has("facts") and locked.facts.essential[0].turn==direction,"turn is locked independently of size, anchor and action")
			if not locked.has("facts"): continue
			judgments[direction] = locked.facts
			var act := V.act("projectile","orbit_hero",["slow"])
			var idea := V.sketch(act).merged({"bind_parts":[1]})
			var first := D.interpreted(V.Compiler.blank(),{},0,"sketch_action",idea,{},locked.facts)
			t.check(first.ok,"lower "+direction+" around "+anchor+" "+str(first.feedback.get("code","")))
			if not first.ok: continue
			var s := D.edit(first.draft,first.plan,1,"compose_action",V.selection("lasting"),{})
			t.check(s.ok,"compile "+direction+" around "+anchor+" "+str(s.feedback.get("code","")))
			if not s.ok: continue
			var w := World.new()
			w.add(1,w.caster+Vector2(233,35),500)
			var rt := Runtime.new(s.review,w)
			rt.monitor = Witness.new()
			var prev := Vector2.ZERO
			var swept := 0.0
			for tick in 92:
				w.caster += Vector2(-0.35,0.65)
				w.foes[1].pos += Vector2(1.0,-0.5)
				rt.step(tick==0)
				for b in rt.bodies.values():
					var ray: Vector2 = b.pos-(w.caster if anchor=="hero" else w.foes[1].pos)
					if not prev.is_zero_approx(): swept += prev.angle_to(ray)
					prev = ray
			t.check(rt.stats.casts==1 and swept*(1 if direction=="clockwise" else -1)>PI,
				"integrated physical winding around changing "+anchor+" "+str(rad_to_deg(swept)))
			print("TURN ",anchor," ",direction," degrees=",snappedf(rad_to_deg(swept),0.1))
			samples[direction] = rt.monitor.result()
			rt.stop()
		for expected in judgments:
			for actual in samples:
				var measured := M.assess(judgments[expected],samples[actual],[1])
				t.check(measured.unconfirmed.is_empty() if expected==actual else "reversed_direction" in measured.items[0].missing,
					anchor+" "+expected+" versus "+actual+" "+str(measured))

func run(runner) -> bool:
	t = runner
	_spin()
	return true
