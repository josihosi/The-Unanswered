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

func _sites() -> void:
	for actor in ["linked_pair","area"]:
		for site in ["between_hero_and_nearest","beyond_nearest"]:
			var is_line: bool = actor=="linked_pair"
			var beyond: bool = site=="beyond_nearest"
			var first := V.act(actor,"natural",["slow"],"nothing",{"toward":site,"copies":2 if is_line else 1})
			var s := V.build(V.sketch(first),"lasting")
			t.check(s.ok,"compile "+actor+" "+site+" "+str(s.feedback.get("code","")))
			if not s.ok: continue
			for delta in [Vector2(132,-94),Vector2(-318,47),Vector2(0,70)]:
				var w := World.new()
				var hero := w.caster
				w.add(3,hero-Vector2.RIGHT*420)
				w.add(12,hero+delta)
				w.heading = Vector2.LEFT
				w.aim = Vector2.UP
				var rt := Runtime.new(s.review,w)
				rt.monitor = Witness.new()
				rt.step(true)
				var sites := rt.events.filter(func(e):return e.kind=="placed")
				t.check(sites.size()==(2 if is_line else 1) and sites.all(func(e):return e.target==12),
					"sampled one nearest foe despite heading, cursor and earlier serial")
				if sites.is_empty(): continue
				var center: Vector2 = (sites.front().pos+sites.back().pos)*0.5
				var expected: Vector2 = hero+(delta+20*delta.normalized() if beyond else 0.5*delta)
				t.check(center.distance_to(expected)<0.02,"measured world center "+str([site,center,expected]))
				if is_line:
					var span: Vector2 = sites.back().pos-sites.front().pos
					t.check(absf(span.dot(delta.normalized()))<0.02 and absf(span.length()-160)<0.02,"actual perpendicular span")
				# The targeting foe steps off the line. Only a third enemy
				# walks into the original world-space site.
				w.foes[12].pos = hero+Vector2(170,230)
				w.foes[12].previous = w.foes[12].pos
				w.add(18,center)
				for k in 6: rt.step()
				var measured := rt.monitor.result()
				for choice in ["between_hero_and_nearest","beyond_nearest"]:
					var r := M.assess(R.read([R.clause("creation","bridge" if is_line else "appear",choice)]),measured,[1])
					t.check(r.unconfirmed.is_empty()==(choice==site),"independent site comparison "+str(r))
				t.check(w.foes[18].slow>0 and w.foes[12].slow==0 and rt.stats.damage==0,"walk-in actor actually slowed "+site)
				rt.stop()
			var room := World.new()
			var test := Runtime.new(s.review,room)
			test.step(true)
			t.check(test.stats.casts==0,"no target gives no placement or recharge")
			if beyond:
				room.add(1,room.caster+Vector2(479,0))
				test.step(true)
				t.check(test.stats.casts==0,"no wrong-side fallback or spend at the edge of reach")
			test.stop()

func _order() -> void:
	# A nearby second foe is never an acceptable substitute when the
	# recipient was named, even if the triggering hit is fatal.
	for first in ["soak","shock","stun"]:
		var next := "shock" if first!="shock" else "soak"
		var claims := [R.clause("foe","stop" if first=="stun" else first),R.clause("foe",next,"original_victim","after_previous")]
		var main := V.act("projectile","seek",[first])
		var child := V.act("area","stay_here",[next])
		var s := preload("res://tests/EventFlow.gd").setup(claims,V.sketch(main,[V.after("first_touch",child)]),[1,2],"quick")
		t.check(s.ok,"recipient-specific chain "+first+" "+str(s.feedback.get("code","")))
		if not s.ok: continue
		var w := World.new()
		w.add(3,w.caster+Vector2.RIGHT*70)
		w.add(8,w.caster+Vector2.RIGHT*70)
		var rt := Runtime.new(s.review,w)
		rt.monitor = Witness.new()
		var changes := []
		var wet_for := 0
		for tick in 74:
			rt.step(tick==0)
			for e in rt.events:
				if e.kind in ["wet","shock","stun"]: changes.append(e)
			if w.foes[3].slow>0 and rt.statuses.values().any(func(k):return k.get("wet",false)): wet_for += 1
		var measured := M.assess(R.read(claims),rt.monitor.result(),[1,2])
		var names: Array = changes.map(func(e):return e.kind)
		t.check(names==["wet" if first=="soak" else first,"wet" if next=="soak" else next] and
			changes[1].tick-changes[0].tick>=18 and changes.all(func(e):return e.target==3),"order & same foe "+str(changes))
		t.check(w.foes[3].hp<100 and w.foes[8].hp==100 and w.foes[8].slow==0 and w.foes[3].slow==0
			and wet_for==(0 if first=="stun" else 24),"one finite status & damage "+str([first,wet_for]))
		t.check(measured.unconfirmed.is_empty(),first+" paid before "+next+" "+str(measured))
		print("ORDER ",names," ticks=",changes.map(func(e):return e.tick)," foe=",changes.map(func(e):return e.target))
		rt.stop()
	for lethal in [true,false]:
		var shot := V.act("projectile","fly",["hurt"])
		var child := V.act("projectile","place_at_target",["slow"],"nothing",{"toward":"only_struck_enemy"})
		var s := V.build(V.sketch(shot,[V.after("first_touch",child)]),"quick")
		t.check(s.ok,"compile contact-linked shot")
		if not s.ok: continue
		var w := World.new()
		w.add(4,w.caster+Vector2.RIGHT*38,1 if lethal else 50)
		w.add(5,w.caster+Vector2.RIGHT*38,50)
		var rt := Runtime.new(s.review,w)
		var recipients := []
		for i in 35:
			rt.step(i==0)
			for e in rt.events:
				if e.kind=="slow": recipients.append(e.target)
		t.check(recipients==([] if lethal else [4]) and w.foes[5].hp==50 and not w.foes[5].slow,
			"first touch must not migrate after lethal impact "+str([lethal,recipients]))
		rt.stop()

func run(runner) -> bool:
	t = runner
	_spin()
	_obstruction()
	_sites()
	_order()
	return true
