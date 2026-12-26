extends RefCounted
## Contrast supplied typed decisions with their minimal opposites in the
## same scenes. Measure world quantities first, then cross-check each
## request against BOTH records. There is no language model in this test.
const V := preload("res://tests/Weaving.gd")
const W := preload("res://scripts/prayer/Weave.gd")
const M := preload("res://scripts/spells/WishMeasure.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Monitor := preload("res://scripts/spells/ActionWitness.gd")
var t
var records := {}

func _compile(first: Dictionary, then := [], profile := "lasting") -> Dictionary:
	var p := W.start(V.idea(first,then),"Typed input",V.Compiler.blank(),{},0,{})
	t.check(p.ok and not p.plan.has("alternative"),"direct without substitutions "+str(p.feedback.get("code","")))
	if not p.ok or p.plan.has("alternative"): return {}
	var test := W.illustrate(V.art(1+then.size(),profile),p.plan,p.draft,1,{})
	t.check(test.ok,"price "+str(test.feedback.get("code","")))
	if not test.ok: return {}
	return {"review":test.review,"facts":p.reading.facts,"assigned":p.plan.assigned,"links":W.links(p.plan)}

func _take(tag: String, p: Dictionary, rt: RefCounted, sample: Variant) -> void:
	var witness: Dictionary = rt.monitor.result()
	rt.stop()
	records[tag] = {"facts":p.facts,"assigned":p.assigned,"witness":witness}
	print("CONTRAST ",tag," ",sample)

func _compare() -> void:
	t.check(records.size()==2,"both supplied counterparts compiled")
	for expected in records:
		var item: Dictionary = records[expected]
		for actual in records:
			var tested := M.assess(item.facts,records[actual].witness,item.assigned)
			t.check(tested.unconfirmed.is_empty()==(actual==expected),
				expected+" versus "+actual+" "+str(tested))
	records.clear()

func _spin() -> void:
	for pivot in ["hero","foe"]:
		for handed in ["clockwise","counterclockwise"]:
			var p := _compile(V.part("living_helper","circle_hero_"+handed if pivot=="hero" else "circle_nearest_foe",["slow"],
				{"traits":[] if pivot=="hero" else [handed]}))
			if p.is_empty(): continue
			var w := World.new()
			var origin := w.caster
			w.add(16,origin+Vector2(195,-28),500)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var previous := Vector2.ZERO
			var angle := 0.0
			var radial := 0.0
			for tick in 116:
				w.caster += Vector2(-0.22,-0.41)
				w.foes[16].pos += Vector2(0.1,0.5)
				rt.step(tick==0)
				for b in rt.bodies.values():
					var r: Vector2 = b.pos-(w.caster if pivot=="hero" else w.foes[16].pos)
					if previous.length()>1.0: angle += previous.angle_to(r)
					radial = r.length()
					previous = r
				# A distinct mover steps into the orbit after launch. The
				# nearer late arrival cannot steal the chosen pivot.
				if tick==9: w.add(54,previous+(w.caster if pivot=="hero" else w.foes[16].pos),500)
			t.check(angle*(1 if handed=="clockwise" else -1)>PI and radial>25 and w.foes[16].hp==500 and rt.stats.slow>0,
				"signed angle, pivot and real second subject "+str([pivot,handed,angle,radial,rt.stats.slow]))
			_take(pivot+"/"+handed,p,rt,{"degrees":snappedf(rad_to_deg(angle),0.1),"radius":radial,"slowed":rt.stats.slow})
		_compare()

func _force() -> void:
	for effect in ["pull_toward_object","repel_from_object"]:
		var p := _compile(V.part("disk","at_enemy",[effect]))
		if p.is_empty(): continue
		var w := World.new()
		var anchor := w.caster+Vector2(-164,71)
		w.add(2,anchor,500)
		w.add(6,anchor+Vector2(-14,19),500)
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		var prior: float = w.foes[6].pos.distance_to(anchor)
		for tick in 15: rt.step(tick==0)
		var change: float = w.foes[6].pos.distance_to(anchor)-prior
		t.check(change*(1 if effect=="repel_from_object" else -1)>2 and rt.stats.damage==0,
			"motion relative to contact center "+str([effect,change]))
		_take(effect,p,rt,{"separation_change":change})
		var bad: Dictionary = records[effect].witness.duplicate(true)
		bad.reversed.append("1.reversed")
		var conflict := M.assess(p.facts,bad,p.assigned)
		t.check("reversed_direction" in conflict.items[0].missing,"another positive displacement cannot hide a reversal")
	_compare()

func _sequence() -> void:
	var comparisons := []
	for same in [true,false]:
		for first in ["electric_hit","soak_and_slow"]:
			var next := "soak_and_slow" if first=="electric_hit" else "electric_hit"
			var timing := "then_same_foe" if same else "then_different_foe"
			var p := _compile(V.part("shot","chase_nearest_enemy",[first]),
				[V.after(timing,V.part("disk","stay_here",[next]))],"quick")
			if p.is_empty(): continue
			var w := World.new()
			w.add(3,w.caster+Vector2(-50,72),160)
			w.add(7,w.caster+Vector2(-55,152),160)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var sequence := []
			for tick in 76:
				rt.step(tick==0)
				for e in rt.events:
					if e.kind in ["wet","shock"]: sequence.append([e.kind,e.target,e.tick])
			t.check(sequence.size()==2 and sequence[0][1]==3 and sequence[1][1]==(3 if same else 7)
				and sequence[0][0]==("shock" if first=="electric_hit" else "wet") and sequence[0][0]!=sequence[1][0]
				and sequence[1][2]-sequence[0][2]>=18,"delay, actual recipient and sequence "+str([timing,first,sequence]))
			_take(timing+"/"+first,p,rt,sequence)
		comparisons.append(records.duplicate())
		_compare()
	for i in 2:
		for item in comparisons[i].values():
			for other in comparisons[1-i].values():
				var compared := M.assess(item.facts,other.witness,item.assigned)
				t.check(2 in compared.unconfirmed,"different recipients cannot prove one another "+str(compared))

func _sides() -> void:
	for side in ["behind","ahead"]:
		var p := _compile(V.part("disk","on_hero",["slow"],{"only_when":"foe_behind_hero" if side=="behind" else "foe_ahead_of_hero"}))
		if p.is_empty(): continue
		var w := World.new()
		w.heading = Vector2.UP
		w.aim = Vector2.RIGHT
		w.add(8,w.caster+Vector2(4,23))
		w.add(4,w.caster+Vector2(4,-23))
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		for tick in 7:
			w.caster += 2.25*Vector2.UP
			rt.step(tick==0)
		t.check((w.foes[8].slow>0)==(side=="behind") and (w.foes[4].slow>0)==(side=="ahead"),
			"recipient follows heading, not cursor or serial "+side)
		_take(side,p,rt,{"behind":w.foes[8].slow,"ahead":w.foes[4].slow})
	_compare()

func run(runner) -> bool:
	t = runner
	_spin()
	_force()
	_sequence()
	_sides()
	_location()
	_weapon()
	_mobile()
	_attachment()
	_danger()
	_emitters()
	_bearings()
	_landing()
	_split()
	return true

func _bearings() -> void:
	# Both shots can hit. Only actual travel away from the nearest foe
	# proves the reverse bearing. Change the axis, not just the target id.
	for axis in [Vector2(-0.6,0.8),Vector2(0.8,0.6)]:
		for path in ["straight_at_enemy","straight_away_from_enemy"]:
			var p := _compile(V.part("living_helper","stay_here"),[V.after("parent_born",V.part("shot",path,["slow"]))],"far")
			if p.is_empty(): continue
			var w := World.new()
			w.add(27,w.caster+axis*91,500)
			w.add(8,w.caster-axis*143,500)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var travel := 0.0
			var affected := []
			for tick in 54:
				rt.step(tick==0)
				for foe in [8,27]:
					if w.foes[foe].slow>0 and foe not in affected: affected.append(foe)
				for b in rt.bodies.values():
					if b.type==2: travel = (b.pos-b.origin).dot(axis)
			var toward: bool = path=="straight_at_enemy"
			t.check((travel>30 if toward else travel< -30) and affected==([27] if toward else [8]),
				"measured child bearing and recipient "+str([path,axis,travel,rt.stats.slow]))
			_take(path,p,rt,{"travel":travel,"recipient":affected})
		_compare()

func _landing() -> void:
	for pair in [["rain_from_above","rain_at_aim"],["arc_then_land","arc_to_aim"],["rise_from_below","rise_at_aim"]]:
		for path in pair:
			var p := _compile(V.part("shot",path,["slow"],{"copies":3,"traits":["smaller"]}),[],"quick")
			if p.is_empty(): continue
			var w := World.new()
			var target := w.caster+Vector2(-152,52)
			var marker := w.caster+Vector2(201,-20)
			w.focus = marker
			w.add(17,target,500)
			w.add(30,marker,500)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var sites := []
			for tick in 49:
				if tick==2: w.focus = target
				rt.step(tick==0)
				for e in rt.events:
					if e.kind=="land": sites.append(e)
			var aim: bool = path==pair[1]
			var goal := marker if aim else target
			var accurate: bool = sites.size()==3
			for i in sites.size():
				accurate = accurate and sites[i].pos.distance_to(goal+16.0*(i-1)*Vector2.RIGHT)<0.01 and sites[i].target==(0 if aim else 17)
			t.check(accurate and (w.foes[30].slow>0)==aim and (w.foes[17].slow>0)!=aim,
				"landing at cast-time focus vs nearby enemy "+str([path,goal,sites,rt.stats.slow]))
			_take(path,p,rt,{"sites":sites.map(func(s):return s.pos),"slowed":rt.stats.slow})
		_compare()

func _split() -> void:
	var first := V.part("shot","straight_at_enemy")
	var timing := "split_parent_on_foe_contact"
	var second := V.part("shot","fan_out",["slow"],{"traits":["smaller"],"copies":2})
	var up := V.after("replace_parent_on_foe_contact",V.part("shot","up",["slow"]),"first")
	var down := V.after("replace_parent_on_foe_contact",V.part("shot","down",["slow"]),"first")
	for bad in [[up,down],[V.after(timing,second.merged({"copies":1},true))],
		[V.after(timing,second.merged({"traits":["delay_briefly"]},true))],
		[V.after(timing,second.merged({"travel":"straight_at_enemy"},true))]]:
		var attempt := W.start(V.idea(first,bad),"trial",V.Compiler.blank(),{},0,{})
		var error: Dictionary = attempt.feedback.get("counteroffer",{}).get("original_failure",attempt.feedback)
		t.check(error.get("code")==("COMPETING_RETIREMENTS" if bad.size()==2 else "SPLIT_SOURCE"),
			"reject bad split in the original before offering any fallback "+str(error))
	for n in [2,3]:
		for retire in [false,true]:
			var child := second.merged({"copies":n},true)
			var p := _compile(first,[V.after(timing if retire else "parent_touches_foe",child)],"quick")
			if p.is_empty(): continue
			var w := World.new()
			w.add(12,w.caster+Vector2.DOWN*120,500)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var siblings := []
			var ended := -1
			var recipients := []
			for tick in 48:
				rt.step(tick==0)
				for e in rt.events:
					if e.kind=="retire" and e.type==1: ended = tick
					if e.kind=="slow": recipients.append(e.target)
					if e.kind!="spawn" or e.type!=2: continue
					for other in siblings:
						t.check(other.parent==e.parent and other.tick==e.tick and other.pos==e.pos and other.dir.dot(e.dir)<0.01,
							"siblings diverge from one parent and one contact point")
					siblings.append(e)
					w.add(21+siblings.size(),e.pos+e.dir*116,500)
			var facts: Dictionary = rt.monitor.result()
			var fragments: Array = facts.episodes[0].filter(func(row):return row[0]==2 and "fragmented" in row[2])
			t.check(siblings.size()==n and recipients.size()==n and 12 not in recipients and rt.fault=="",
				"every projectile can reach its own target, no second hit on the original "+str([n,recipients,rt.fault]))
			t.check(not siblings.is_empty() and (ended==siblings[0].tick)==retire and fragments.size()==(n if retire else 0),
				"payoff requires disappearance, not a fan alone "+str([retire,ended,fragments.size()]))
			print("SPLIT ",n," retire=",ended," verified=",fragments.size()," recipients=",recipients)
			rt.stop()
	# Independently shaped siblings are still a split if they share an
	# actual contact and diverge. Each type must retain its own count.
	up.when = "parent_touches_foe"
	var unlike := _compile(first,[up,down],"quick")
	if unlike.is_empty(): return
	var arena := World.new()
	arena.add(12,arena.caster+Vector2.DOWN*120,500)
	var game := Runtime.new(unlike.review,arena)
	game.monitor = Monitor.new()
	for tick in 40: game.step(tick==0)
	var split: Array = game.monitor.result().episodes[0].filter(func(row):return "fragmented" in row[2])
	t.check(split.size()==2 and split[0][0]!=split[1][0] and split.all(func(row):return "copies_1" in row[2]),
		"separate types on one event keep per-type counts")
	game.stop()

func _location() -> void:
	for site in ["between_hero_and_closest_enemy","past_closest_enemy_from_hero"]:
		var p := _compile(V.part("line_between_posts",site,["slow"]))
		if p.is_empty(): continue
		var w := World.new()
		var origin := w.caster
		var direction := Vector2(-0.8,-0.6)
		w.add(2,origin+280*Vector2.RIGHT)
		w.add(9,origin+180*direction)
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		rt.step(true)
		var posts := rt.events.filter(func(e):return e.kind=="placed")
		w.foes[9].pos += Vector2(127,-141)
		w.foes[9].previous = w.foes[9].pos
		w.add(15,origin+90*direction)
		w.add(21,origin+200*direction)
		for tick in 7: rt.step(false)
		var near: bool = site.begins_with("between")
		t.check(posts.size()==2 and (w.foes[15].slow>0)==near and (w.foes[21].slow>0)!=near,"new walk-in target at the right site")
		if posts.size()==2:
			var span: Vector2 = posts[0].pos-posts[1].pos
			var distance: float = ((posts[0].pos+posts[1].pos)*0.5-origin).dot(direction)
			t.check(absf(span.dot(direction))<0.02 and absf(distance-(90 if near else 200))<0.02,
				"measured separation "+str(distance))
			_take(site,p,rt,{"distance":distance,"slowed":15 if near else 21})
		else: rt.stop()
	_compare()

func _weapon() -> void:
	for path in ["ahead_of_me","behind_me"]:
		var p := _compile(V.part("swing",path,["repel_from_hero"]))
		if p.is_empty(): continue
		var w := World.new()
		w.heading = Vector2.DOWN
		w.aim = Vector2.LEFT
		w.add(2,w.caster+Vector2(0,71))
		w.add(4,w.caster+Vector2(0,-71))
		var a: float = w.foes[2].pos.y
		var b: float = w.foes[4].pos.y
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		for tick in 32:
			w.caster += 0.5*w.heading
			rt.step(tick==2)
		var forward: bool = path=="ahead_of_me"
		var one: float = w.foes[2].pos.y-a
		var two: float = w.foes[4].pos.y-b
		t.check((one>0)==forward and (two<0)!=forward and (one==0 or two==0),"physical side of the strike "+str([path,one,two]))
		_take(path,p,rt,[one,two])
	_compare()

func _danger() -> void:
	for gate in ["always","foe_near_hero","three_foes_near_hero"]:
		var actor := V.part("disk","on_hero",["absorb_hits"],{"only_when":gate})
		var p := W.start(V.idea(actor,[],{"start":"automatic"}),"Defensive ward",V.Compiler.blank(),{},0,{})
		t.check(p.ok and not p.plan.has("alternative"),"price a real conditional barrier")
		if not p.ok: continue
		var shown: Dictionary = W.compact("weave",p.feedback).actors[0]
		t.check(shown.has("activation")==(gate=="always") and shown.get("only_when","always")==gate,"show the difference between a timer and a threat check")
		var result := W.illustrate(V.art(1,"lasting"),p.plan,p.draft,1,{})
		if not result.ok:
			t.check(false,"draw a real conditional barrier")
			continue
		var samples := []
		for count in [0,1,3]:
			var w := World.new()
			w.add(40,w.caster+Vector2(200,0),100)
			for i in count: w.add(10+i,w.caster+Vector2(80,22*i),100)
			var rt := Runtime.new(result.review,w)
			rt.step(false)
			var cost := rt.absorb(9.0)
			var protected: bool = gate=="always" or (count>=1 if gate=="foe_near_hero" else count>=3)
			t.check(cost==(1.0 if protected else 9.0) and not rt.fault,"before-hit mitigation with actual distances "+gate+"/"+str(count))
			samples.append(9.0-cost)
			rt.stop()
		print("DANGER ",gate," absorbed @0,1,3=",samples)

func _attachment() -> void:
	for kind in ["living_helper","shot"]:
		for step in [0,1]:
			var p := _compile(V.part(kind,"stay_on_enemy",["damage","slow"]))
			if p.is_empty(): continue
			var w := World.new()
			var goal := w.caster+Vector2(85,0)
			# The lower ID overlaps the chosen target, but is slightly farther.
			w.add(1,goal+Vector2(2,0),100)
			w.add(7,goal,100)
			var rt := Runtime.new(p.review,w)
			rt.monitor = Monitor.new()
			var drift := 0.0
			for tick in 28:
				w.foes[7].pos += Vector2(0,step)
				rt.step(tick==0)
				if not rt.bodies.is_empty():
					drift = maxf(drift,rt.bodies.values()[0].pos.distance_to(w.foes[7].pos))
			var trace: Dictionary = rt.monitor.result()
			var stayed: bool = trace.episodes.any(func(rows):return rows.any(func(row):return "attached_after_hit" in row[2]))
			t.check(drift<0.01 and w.foes[7].hp<100 and w.foes[1].hp==100 and stayed==(step==1),
				"an attached hit follows the intended target through a bystander, motion evidence needs movement "+kind)
			print("LATCH ",kind," movement=",step," target_hp=",w.foes[7].hp," bystander_hp=",w.foes[1].hp," drift=",drift," follows=",stayed)
			rt.stop()

func _mobile() -> void:
	for path in ["follow_behind_hero","chase_nearest_enemy"]:
		var p := _compile(V.part("living_helper",path,["stun_on_contact"]))
		if p.is_empty(): continue
		var w := World.new()
		w.heading = Vector2.RIGHT
		w.add(1,w.caster+Vector2(114,0))
		w.add(7,w.caster+Vector2(-143,0))
		var rt := Runtime.new(p.review,w)
		rt.monitor = Monitor.new()
		var targets := []
		for tick in 100:
			w.caster += 0.55*w.heading
			if not w.foes[7].stagger: w.foes[7].pos.x += 1.85
			rt.step(tick==0)
			for e in rt.events:
				if e.kind=="stun" and e.target not in targets: targets.append(e.target)
		t.check(not targets.is_empty() and targets.front()==(7 if path=="follow_behind_hero" else 1),"position and actual first contact "+str([path,targets]))
		_take(path,p,rt,targets)
	_compare()

# The trigger picks a time, the source picks a point and the target picks
# a recipient. A moving hero and a late decoy distinguish all three.
func _emitters() -> void:
	for actor in ["living_helper","disk"]:
		for when in ["parent_touches_foe","one_enemy_approaches","parent_hits"]:
			var paid: bool = when=="parent_hits"
			var warning: bool = when=="one_enemy_approaches"
			var parent := V.part(actor,"chase_nearest_enemy" if actor=="living_helper" else "placed_ahead",["damage"] if paid else [])
			var child := V.part("shot","chase_struck_enemy",["slow"])
			var p := _compile(parent,[V.after(when,child)])
			if p.is_empty(): continue
			var expected := "parent_at_detection" if warning else ("hero" if paid else "parent_at_contact")
			t.check(p.links[0].get("pursuit_starts_at")==expected and p.links[0].get("follows")=="triggering_enemy",
				"report the actual launch origin separately from the recipient")
			var w := World.new()
			w.add(3,w.caster+Vector2(278,0),500)
			var rt := Runtime.new(p.review,w)
			var launches := 0
			var source_gap := INF
			var owner_gap := INF
			var target_gap := INF
			var birth := -1
			for tick in 159:
				w.caster.y += 0.25
				if tick>17 and w.foes[3].pos.x>w.caster.x+35: w.foes[3].pos.x -= 3.5
				rt.step(tick==0)
				for e in rt.events:
					if e.kind!="spawn" or e.type!=2: continue
					launches += 1
					if birth!=-1: continue
					birth = tick
					source_gap = rt.pos(e.parent).distance_to(e.pos)
					owner_gap = w.caster.distance_to(e.pos)
					target_gap = w.foes[3].pos.distance_to(e.pos)
					w.add(4,e.pos+Vector2.DOWN,500)
			print("EMISSION ",actor," ",when," ",[launches,birth,source_gap,owner_gap,target_gap,rt.stats.slow])
			t.check(birth>17 and launches>=1 and (paid or launches==1),"no early warning on still foe or duplicate on contact")
			t.check(owner_gap<0.01 and source_gap>25 if paid else owner_gap>25 and source_gap<7,
				"world launch point stays with its trigger, paid-hit hero follow-up stays separate")
			t.check(not warning or target_gap>48,"approach fires before contact")
			t.check(rt.stats.slow>0 and w.foes.has(4) and w.foes[4].slow==0,"late decoy cannot take the original foe's effect")
			rt.stop()
