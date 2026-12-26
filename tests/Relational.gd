extends "res://tests/DirectPairs.gd"
## Contrast actual effects in the same arena before checking the run's own
## evidence. All choices are supplied in these tests.
func run(runner) -> bool:
	t = runner
	_rank()
	_edges()
	_homes()
	return true

func _homes() -> void:
	for destination in ["hero","launch"]:
		var pick := _compile(V.part("shot","chase_hit_then_return_to_"+destination,["damage"]))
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
				t.check(hit>0 and turn==hit and returned>turn and outward>120,"outbound hit causes the turn "+str([hit,turn,returned,outward]))
				t.check(value.get(destination,INF)<0.01 and value.get("hero" if destination=="launch" else "launch",0)>55,
					"moving player separates destinations "+str(value))
				_take("home/"+destination,pick,rt,{"range":outward,"hit":hit,"arrival":returned,"distances":value})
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
