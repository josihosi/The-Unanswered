extends RefCounted
## Distinguish contacts from dose schedules. Every test runs the production
## composer and compiler, then follows target HP through the last payment.
const X := preload("res://tests/Expressions.gd")
const V := preload("res://tests/CompositionSamples.gd")
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
var t

func _draft(copies: int, hits: int, elem := "venom", victim := true, children := []) -> Dictionary:
	var p := V.piece("field","fixed",V.touch(hits,["burn"],elem,"repeat"),{"copies":copies,
		"options":[{"kind":"attach","to":"victim_only" if victim else "victim"}]})
	var plan := X.compose(p,children)
	t.check(plan.ok,"valid timed effect "+str(plan.feedback.get("code","")))
	return plan.draft if plan.ok else {}

func _pay(d: Dictionary, expected: int, contacts: int, periodic: int, pack := false, casts := 1) -> void:
	var q := C.compile(d)
	t.check(q.has("spell"),"priced "+str(q.get("code","")))
	if not q.has("spell"): return
	var w := World.new()
	w.run_seed = 19
	w.add(1,w.caster+Vector2.RIGHT*190,1200,true)
	if pack:
		for i in 4: w.add(2+i,w.caster+Vector2(190,0)+Vector2.from_angle((i-1.5)*PI/4)*40,1200)
	var rt := Runtime.new(q.spell,w)
	var paid := 0
	var touched := 0
	var times := []
	var victims := {}
	var count := 0
	for tick in q.bounds.last+(casts-1)*q.spell.data.cooldown+2:
		rt.step(tick%q.spell.data.cooldown==0 and rt.stats.casts<casts)
		for e in rt.events:
			if e.kind=="hit" and e.payload==1: touched += 1
			if e.kind=="payment":
				paid += e.amount
				if e.periodic:
					times.append(tick)
					victims[e.target] = true
			if e.kind=="spawn": count += 1
	t.check(not rt.stopped and rt.queue.is_empty() and rt.roots.is_empty() and rt.statuses.is_empty() and rt.stats.casts==casts,
		"boundaries drain "+str([rt.fault,rt.stats.casts]))
	t.check(paid==expected and rt.stats.damage==paid and paid<=casts*q.bounds.damage and touched==contacts and times.size()==periodic,
		"contacts, schedules and HP "+str([paid,expected,touched,contacts,times]))
	if d.bodies[0].get("only_victim",false):
		t.check(victims.keys()==[1],"repeat hits never retarget to bypass the lock")
		if times.size()==4: t.check(times==[16,31,46,61],"four paid venom doses from first contact")
	else: t.check(victims.size()>1,"independent recipients can collect separate schedules")
	if d.bodies.size()>1: t.check(count==5,"four independent hit children even with one timed schedule")
	rt.stop()

func _inheritance() -> void:
	var opt := [{"kind":"attach","to":"victim_only"}]
	var child := V.piece("field","fixed",V.touch(1,["burn"],"ember","repeat"),{"options":opt})
	for copies in [1,2]:
		for hits in [1,2]:
			var main := V.piece("field","fixed",V.touch(hits,["burn"],"venom","repeat"),{"copies":copies,"duration":"brief","options":opt})
			var plan := X.compose(main,[V.child("on_hit",child)])
			t.check(plan.ok,"linked timed contacts")
			if not plan.ok: continue
			var d: Dictionary = plan.draft.duplicate(true)
			d.cast.cooldown = 240
			for independent in [false,true]:
				d.channels[1].stack = "source" if independent else "target"
				var q := C.compile(d)
				var count: int = copies*hits
				var clocks := count if independent else 1
				t.check(q.has("spell") and q.bounds.power==copies+count+8+clocks*6 and q.bounds.damage==8+clocks*6 and
					q.bounds.reserved_damage==count*14 and q.bounds.rules.back().schedules==[[2,clocks,3]],"one fire clock per target or per source")
				if not q.has("spell"): continue
				var w := World.new()
				w.add(1,w.caster+Vector2.RIGHT*120,1200)
				w.add(2,w.caster+Vector2.RIGHT*240,1200)
				var rt := Runtime.new(q.spell,w)
				var contacts := []
				var fire := []
				for tick in q.bounds.last+2:
					# An unrelated foe becomes nearer. An existing lock must
					# continue riding the earlier target through this swap.
					w.foes[1].pos.x += 1
					if tick==6: w.foes[2].pos = w.caster+Vector2.RIGHT*30
					rt.step(tick==0)
					for e in rt.events:
						if e.kind=="hit" and e.payload==2: contacts.append(tick)
						if e.kind=="payment" and e.payload==2: fire.append(tick)
				t.check(contacts.size()==count and contacts.front()==2 and contacts.back()==(14 if hits>1 else 2) and
					fire.size()==3*clocks and fire.front()==14 and fire.back()==(50 if independent and hits==2 else 38),
					"paid sequence follows the same foe "+str([contacts,fire]))
				t.check(rt.fault=="" and rt.statuses.is_empty() and rt.roots.is_empty() and w.foes[2].hp==1200 and
					1200-w.foes[1].hp==q.bounds.damage,"moving recipient and separate clocks")
				rt.stop()

func _once() -> void:
	for mode in ["touch","repeat"]:
		for n in [1,4]:
			var p := V.piece("field","fixed",V.touch(n,["damage","burn"],"venom",mode),
				{"duration":"brief","options":[{"kind":"attach","to":"victim_only"}]})
			var plan := X.compose(p)
			t.check(plan.ok,"real composer fixed-victim amount")
			if not plan.ok: continue
			var d: Dictionary = plan.draft.duplicate(true)
			d.cast.cooldown = 240
			var hits: int = n if mode=="repeat" else 1
			var b: Dictionary = C.price_preview(d).bounds
			t.check(d.payloads[0].effects[0].amount*hits==12 and b.damage==20 and b.power==21 and
				b.rules[1].quota==n and b.rules[1].priced==hits and b.applications==5*n,"only physically possible direct amounts")
			_pay(d,20,hits,4,true)
			d.payloads[0].effects[0].amount = 3
			var cost: Dictionary = C.price_preview(d).bounds
			t.check(cost.power==9+3*hits and cost.reserved_damage==11*n,"raw precision keeps chosen direct amount")
			_pay(d,8+3*hits,hits,4,true)

func _retarget() -> void:
	var opt := [{"kind":"attach","to":"victim_only"}]
	var child := V.piece("field","fixed",V.touch(1,["burn"],"ember","repeat"),{"options":opt})
	var parent := V.piece("field","fixed",V.touch(2,["burn"],"venom","repeat"),{"options":opt})
	var plan := X.compose(parent,[V.child("on_hit",child)])
	t.check(plan.ok,"reacquisition control")
	if not plan.ok: return
	for reacquire in [false,true]:
		var d: Dictionary = plan.draft.duplicate(true)
		d.cast.cooldown = 240
		# The delayed child can either follow the original receipt or
		# actually query again when its emission becomes due.
		var r: Dictionary = d.rules[2]
		r.delay = 6
		if reacquire:
			r.select = F.near(180,1,"strongest")
			r.actions[0].frame = "target"
			r.actions[0].at = "target"
			r.actions[0].heading = "toward"
		var q := C.compile(d)
		t.check(q.has("spell") and q.bounds.damage==(20 if reacquire else 14) and
			q.bounds.rules[3].ranked==(2 if reacquire else 0),"different acquisition and clock "+str(q.get("code","")))
		if not q.has("spell"): continue
		var w := World.new()
		w.add(1,w.caster+Vector2.RIGHT*120,100)
		w.add(2,w.caster+Vector2.RIGHT*150,300)
		w.add(3,w.caster+Vector2.RIGHT*410,500)
		var rt := Runtime.new(q.spell,w)
		for tick in q.bounds.last+2:
			if tick==16: w.foes[3].pos = w.caster+Vector2.RIGHT*170
			rt.step(tick==0)
		var hp := [w.foes[1].hp,w.foes[2].hp,w.foes[3].hp]
		t.check(rt.fault=="" and rt.stats.damage==q.bounds.damage and
			hp==([92.0,294.0,494.0] if reacquire else [86.0,300.0,500.0]),"recipient change while queued "+str(hp))
		rt.stop()
	# A gate may skip enough contact steps to let a channel expire.
	var d := _draft(1,4)
	d.cast.cooldown = 240
	d.rules[1].condition = "moving"
	d.channels[0].life = 61
	var q := C.compile(d)
	t.check(q.has("spell") and q.bounds.damage==16,"an interruption reopens the time window")
	if q.has("spell"):
		var w := World.new()
		w.add(1,w.caster+Vector2.RIGHT*120,100)
		var rt := Runtime.new(q.spell,w)
		var hits := []
		for tick in q.bounds.last+2:
			if tick in [1,62]: w.caster.x += 4
			rt.step(tick==0)
			for e in rt.events:
				if e.kind=="hit": hits.append(tick)
		t.check(rt.fault=="" and hits==[1,62] and w.foes[1].hp==84,"a gated late claim really restarts "+str(hits))
		rt.stop()

func _control_test(d: Dictionary, points: int, ticks: int, slow: int) -> void:
	var q := C.compile(d)
	t.check(q.has("spell") and q.bounds.power==points,"control price "+str([points,q.get("bounds",{}).get("power",q.get("code",""))]))
	if not q.has("spell"): return
	var sum := 0
	for line in q.bounds.costs: sum += line[1]
	t.check(sum==points and q.bounds.rules[1].quota==d.rules[1].quota,"itemized power and original work")
	for boss in [false,true]:
		var w := World.new()
		w.add(1,w.caster+Vector2.LEFT*191,1200,boss)
		w.add(2,w.caster+Vector2.LEFT*232,1200)
		var rt := Runtime.new(q.spell,w)
		for tick in q.bounds.last+2:
			w.foes[1].pos.y += 2 if tick%60<30 else -2
			w.foes[2].pos.x = w.caster.x-(232 if tick<4 else 110)
			rt.step(tick==0)
		t.check(rt.fault=="" and rt.roots.is_empty() and rt.holds.is_empty() and w.foes[2].hp==1200 and
			rt.stats.control==(0 if boss else ticks) and rt.stats.slow==(0.5*slow if boss else slow) and
			rt.stats.damage==q.bounds.damage,"one moving target serves one clock "+str([boss,points,rt.stats.control,rt.stats.slow,rt.stats.damage]))
		rt.stop()

func _control() -> void:
	for kind in ["stun","slow"]:
		for copies in [1,3]:
			for hits in [1,4]:
				var p := V.piece("field","fixed",V.touch(hits,["burn",kind],"venom","repeat"),
					{"copies":copies,"options":[{"kind":"attach","to":"victim_only"}]})
				var plan := X.compose(p)
				t.check(plan.ok,"composed timed control "+kind)
				if not plan.ok: continue
				var d: Dictionary = plan.draft.duplicate(true)
				d.cast.cooldown = 240
				var b: Dictionary = C.price_preview(d).bounds
				var price := 4 if kind=="stun" else (5 if hits==4 else 2)
				var covered := 0 if kind=="stun" else (1500 if hits==4 else 600)
				t.check(b.applications==copies*hits*5 and b.statuses==copies*hits*2 and
					b.control+b.slow==copies*hits*(12 if kind=="stun" else 600),"reservation still covers every execution")
				_control_test(d,copies+8+price,12 if kind=="stun" else 0,covered)
				if hits!=4: continue
				if kind=="slow":
					# Equal or longer gaps than the active duration leave
					# separate intervals. Simultaneous sources do not stack.
					for gap in [18,24,27]:
						d.rules[1].rehit = gap
						var active: int = 24+3*mini(24,gap)
						_control_test(d,copies+8+C.C.ceil_div(25*active,300),0,25*active)
				else:
					d.bodies[0].life = 150
					d.channels[0].life = 151
					for gap in [101,102,103]:
						d.rules[1].rehit = gap
						var pays := 2 if gap>=102 else 1
						_control_test(d,copies+8+4*pays,12*pays,0)
		# A search on an unlocked field can pay separately to four foes.
		var open := _draft(1,4,"venom",false)
		open.cast.cooldown = 360
		open.payloads[0].effects.append({"kind":"slow","amount":25,"duration":24} if kind=="slow" else {"kind":"stun","duration":12})
		var q := C.compile(open)
		t.check(q.has("spell") and q.bounds.power==1+4*(4+(2 if kind=="slow" else 4)),"separate targets pay independently")
		if not q.has("spell"): continue
		var w := World.new()
		for i in 4: w.add(i+1,w.caster+Vector2(110+i*12,0),1200)
		var rt := Runtime.new(q.spell,w)
		for tick in q.bounds.last+2: rt.step(tick==0)
		t.check(rt.fault=="" and rt.stats.damage==16 and rt.stats.slow+rt.stats.control==(2400 if kind=="slow" else 48),
			"each of four real recipients pays separately "+kind)
		rt.stop()

func run(runner):
	t = runner
	_once()
	_inheritance()
	_retarget()
	_control()
	for copies in [1,3]:
		for hits in [1,4]:
			var d := _draft(copies,hits)
			if d.is_empty(): return false
			if copies==3 and hits==4:
				d.cast.cooldown = 60
				t.check(C.price_preview(d).get("code")=="OVER_APPLICATIONS","do not spend a price discount on excess overlapping work")
			for cd in [90,240]:
				d.cast.cooldown = cd
				var q := C.price_preview(d)
				t.check(q.has("bounds") and q.bounds.power==copies+8 and q.bounds.damage==8 and
					q.bounds.reserved_damage==copies*hits*8 and q.bounds.rules[1].schedules==[[1,1,4]] and
					q.bounds.applications==5*copies*hits,"reserve every contact and charge one schedule")
				_pay(d,8,copies*hits,4,true)
			if copies==1: continue
			d.channels[0].stack = "source"
			var split := C.price_preview(d)
			t.check(split.bounds.power==27 and split.bounds.damage==24,"per-source independent doses")
			_pay(d,24,copies*hits,12)
	var staged := _draft(3,4)
	t.check(staged.cast.cooldown==90 and Lines._action(staged,staged.rules[1].actions[0]).contains("refresh"),"accurate compact price and detail")
	_pay(staged,16,24,8,true,2)
	staged.cast.cooldown = 240
	staged.channels[0].life = 61
	# Shortening a 91-tick clock alone cannot produce a late hit.
	# A fixed, unconditional disk already spent its last claim at 37.
	t.check(C.price_preview(staged).bounds.damage==8,"all overlapping refreshes precede expiry")
	_pay(staged,8,12,4)
	staged.channels[0].loss = "source"
	t.check(C.price_preview(staged).get("code")=="OVER_POWER","no sharing discount if the channel may be revoked")
	staged.channels[0].loss = "time"
	for age in [60,61,62]:
		staged.rules[1].rehit = age
		var clocks := 1 if age==60 else 2
		var q := C.price_preview(staged)
		t.check(q.bounds.damage==clocks*8 and q.bounds.rules[1].priced==6 and q.bounds.rules[1].quota==12,
			"before, at and after expiry "+str(age))
		_pay(staged,clocks*8,6,clocks*4)
	var fire := _draft(3,4,"ember")
	_pay(fire,6,12,3,true)
	var open := _draft(1,4,"venom",false)
	t.check(C.price_preview(open).bounds.damage==16,"a field without a recipient lock reserves every potential foe")
	_pay(open,16,4,16,true)
	var rider := V.piece("field","fixed",V.touch(1,["damage"]),{"aim":"radial"})
	var child := _draft(1,4,"venom",true,[V.child("on_hit",rider)])
	_pay(child,20,4,4)
	var ticked := _draft(1,4)
	ticked.cast.cooldown = 120
	ticked.payloads.append(F.packet([F.damage(1)]))
	ticked.rules.append(F.rule(-1,"tick",F.SUBJECT,[F.apply(2)],12,{"each":6}))
	var bill := C.price_preview(ticked)
	t.check(bill.has("bounds") and bill.bounds.rules.back().priced==4 and bill.bounds.rules.back().quota==12,"only paid ticks trigger periodic children")
	_pay(ticked,12,4,4)
	return true
