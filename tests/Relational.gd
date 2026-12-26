extends "res://tests/DirectPairs.gd"
## Contrast actual effects in the same arena before checking the run's own
## evidence. All choices are supplied in these tests.
func run(runner) -> bool:
	t = runner
	_rank()
	return true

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
