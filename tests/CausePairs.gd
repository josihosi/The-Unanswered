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

func _obstruction() -> void:
	# Same contact action, three carriers. Move the enemy and the hero
	# independently. Only a real collision immobilizes the enemy.
	for role in ["escort","pursue","throw"]:
		var escort: bool = role=="escort"
		var shot: bool = role=="throw"
		var via := "flying_shot" if shot else "mobile_helper"
		var target := "hero" if escort else "nearest_foe"
		var clauses := [R.clause("creation","follow" if escort else "fly" if shot else "pursue",target).merged({"via":via}),
			R.clause("foe","blocked","any","on_hit").merged({"via":via})]
		var act := V.act("projectile" if shot else "familiar","fly" if shot else "natural",["stun"])
		var s := preload("res://tests/EventFlow.gd").setup(clauses,V.sketch(act),[1,1],"lasting")
		t.check(s.ok,"blocking "+role+" "+str(s.feedback.get("code","")))
		if not s.ok: continue
		var w := World.new()
		w.add(1,w.caster+Vector2(-115 if escort else 165,0),100)
		w.add(2,w.caster+Vector2(0,245),300,true)
		var rt := Runtime.new(s.review,w)
		rt.monitor = Witness.new()
		var held := 0
		var body := ""
		var path := ""
		var contact := Vector2.ZERO
		var stop := Vector2.ZERO
		for step in 88:
			w.caster.x += -0.2 if escort else -0.5
			var foe: Dictionary = w.foes[1]
			if not foe.stagger:
				foe.pos += Vector2(1 if escort else -1,0 if shot or escort else 0.8)
			else:
				held += 1
				if held==1: stop = foe.pos
				t.check(foe.pos==stop,"actual stopped motion "+role)
			rt.step(step==0)
			for obj in rt.bodies.values():
				body = obj.def.kind
				path = obj.def.get("path",{}).get("kind","")
			for e in rt.events:
				if e.kind=="stun": contact=e.pos
		var result := M.assess(R.read(clauses),rt.monitor.result(),[1,1])
		t.check(body==("shot" if shot else "actor") and path==("line" if shot else "follow" if escort else "seek")
			and held>0 and not w.foes[1].stagger and not w.foes[2].stagger and rt.stats.damage==0,
			"actual carrier, temporary stop and no unrelated payments "+role+" "+str([body,path,held]))
		t.check(result.unconfirmed.is_empty(),role+" observed on the moving carrier "+str(result))
		print("STOP ",role," at=",contact," ticks=",held)
		rt.stop()

func run(runner) -> bool:
	t = runner
	_spin()
	_obstruction()
	return true
