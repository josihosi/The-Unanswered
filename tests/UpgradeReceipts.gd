extends RefCounted
## Compare independent origins, real target payments and the stated
## maximum. The global safety reservation remains unmodified.
const C := preload("res://scripts/spells/SpellCompiler.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
const F := preload("res://tests/Fixtures.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const HIT := {"field":"contacts","id":2}
const DOSE := {"field":"burn_ticks","id":1}
const FAN := {"field":"targets","id":3}

func _make(copies: int, hits: int, doses: int, local: int, total: int, delay := 0, fan := 1) -> Dictionary:
	var projectile := F.mobile(F.SHOT,42,{"kind":"line","speed":420})
	var effect := {"kind":"burn","amount":1,"interval":12,"channel":1,"ticks":doses}
	var d := F.definition([projectile],[F.packet([F.damage(2),effect],{"element":"ember"}),F.packet([F.damage(2)],{"element":"storm"})],
		[F.cast([F.launch(1,{"count":copies})]),
		F.rule(1,"contact",F.SUBJECT,[F.apply()],copies*hits,{"each":hits,"policy":"once"}),
		F.rule(-1,"tick",F.near(80,fan,"other"),[F.apply(2,"impact")],total,{"each":local,"delay":delay})],
		{"channels":[F.channel("status",1,12*doses+1,"victim")]})
	return C.blank().merged(d,true).merged({"style":F.STYLE},true)

func _fight(t,s,copies: int,arcs: int,empty := false) -> Dictionary:
	var w := R.World.new()
	w.aim = Vector2.RIGHT
	for direction in [1,-1]:
		for x in [92,220]:
			for y in ([0] if empty else [0,-51,51]):
				w.add(w.foes.size()+1,w.caster+Vector2(direction*x,y),1000)
	var r := R.new(s,w)
	var counts := {}
	var events := []
	for i in s.data.bounds.last+2:
		r.step(i==0)
		for e in r.events:
			if e.kind!="payment": continue
			events.append([i,e.id,e.payload,e.target,e.amount])
			if e.payload==2: counts[e.id] = counts.get(e.id,0)+1
	t.check(r.fault=="" and not r.stopped and r.stats.casts==1 and not r.roots and not r.queue,"complete paid cast")
	var n := 0
	for value in counts.values(): n+=value
	t.check(n==arcs and (not arcs or counts.size()==copies),"origin / executions "+str([counts,arcs,copies]))
	var damage := 0
	for enemy in w.foes.values(): damage+=int(1000-enemy.hp)
	t.check(damage==r.stats.damage and damage<=s.data.bounds.damage,"payments equal opposing HP loss "+str([damage,s.data.bounds.damage]))
	r.stop()
	return {"damage":damage,"events":events,"counts":counts}

func _check(t,d: Dictionary,edits: Array,local: int,total: int,arcs: int) -> Dictionary:
	var result := C.compile(d,true,{},edits)
	var label := str([edits,local,total,arcs])
	t.check(result.has("spell"),"legal linked proposal "+label+" "+str(result.get("code")))
	if not result.has("spell"): return {}
	var s = result.spell
	var data: Dictionary = s.data
	var effective: Dictionary = data.effective
	var listener: Dictionary = effective.rules[2]
	var usage: Dictionary = data.bounds.rules[2]
	t.check(listener.each==local and listener.quota==total and usage.quota==total and usage.priced==arcs,"two independent caps "+label+" "+str(usage))
	var copies: int = effective.rules[0].actions[0].count
	var strikes: int = copies*effective.rules[1].each
	var loadout: int = strikes*(2+effective.payloads[0].effects[1].ticks)
	var pay := _fight(t,s,copies,arcs)
	t.check(pay.damage==loadout+2*arcs and pay.damage==data.bounds.damage,"reachable upper bound "+label)
	t.check(data.bounds.reserved_damage==loadout+2*total,"unchanged safety reservation "+label)
	t.check(_fight(t,s,copies,0,true).damage==loadout,"absent secondary targets")
	t.check(data.source==d and data.bounds.budget>=data.bounds.power,"original spec and earned budget")
	t.check(("up to %d per cast"%arcs) in Lines.timeline(data)[-1],"attainable Details limit "+label)
	return {"price":data.bounds.power,"plan":effective,"pay":pay}

func _branch(t) -> void:
	# A timer and a multi-instance contact weapon can coexist without
	# inheriting each other's local or global demand.
	var d := _make(2,1,1,1,2)
	for r in d.rules: r.branch={"mode":"manual","slot":1}
	d.bodies.append({"kind":"point","life":96,"art":1})
	var burn := {"kind":"burn","amount":1,"interval":12,"channel":2,"ticks":1}
	d.channels.append(F.channel("status",1,13,"victim"))
	d.payloads.append_array([F.packet([F.damage(2),burn],{"element":"ember"}),F.packet([F.damage(3)])])
	for r in [F.cast([F.launch(2)]),F.rule(2,"timer",F.near(160),[F.apply(3)],2,F.repeat_at(6,2,24)),
			F.rule(-3,"tick",F.near(80,1,"other"),[F.apply(4,"impact")],2,{"each":2,"delay":4})]:
		r.branch={"mode":"manual","slot":2}
		d.rules.append(r)
	var orders := [[{"id":5,"field":"pulse"},HIT],[HIT,{"id":5,"field":"pulse"}]]
	var prior := {}
	for order in orders:
		var c := C.compile(d,true,{},order)
		t.check(c.has("spell"),"manual timer and two origins "+str(c.get("code")))
		if not c.has("spell"): return
		var def: Dictionary = c.spell.data.effective
		t.check((not prior or prior==def) and def.rules[5].each==3 and def.rules[5].quota==3 and
				def.rules[2].each==2 and def.rules[2].quota==4,"branch-local budgets")
		prior = def
		for slot in [1,2]:
			var w := R.World.new()
			for side in [-1,1]:
				for x in [92,220]:
					for y in [0,50]: w.add(w.foes.size()+1,w.caster+Vector2(x*side,y),1000)
			var rt := R.new(c.spell,w)
			rt.manual = slot
			var paid := []
			for i in c.spell.data.bounds.last+2:
				rt.step(i==0)
				for e in rt.events:
					if e.kind=="payment" and e.payload==slot*2: paid.append(i)
			t.check(rt.stats.casts==1 and rt.fault=="" and not rt.stopped and not rt.roots and not rt.queue,"branch cleanup")
			t.check((slot==1 and paid.size()==4 and rt.stats.damage==20) or
					(slot==2 and paid==[22,46,70] and rt.stats.damage==18),"independently payable branches "+str([slot,paid,rt.stats.damage]))
			rt.stop()

func run(t):
	_branch(t)
	var lang = Lines.Ui.language
	Lines.Ui.language = "en"
	for count in [1,2]:
		var base := _make(count,1,1,1,count,3)
		var a := _check(t,base,[HIT,DOSE],4,count*4,count*4)
		var b := _check(t,base,[DOSE,HIT],4,count*4,count*4)
		t.check(a==b and not a.is_empty(),"both edit orders, no changes to draw")
		var narrow := _check(t,_make(count,2,2,2,4*count),[],2,4*count,2*count)
		var same := _check(t,_make(count,2,2,2,2*count),[],2,2*count,2*count)
		t.check(narrow and same and narrow.pay==same.pay and narrow.price==same.price,"unused global reservation has no price")
		_check(t,_make(count,2,2,2,2*count),[DOSE],2,2*count,2*count)
		_check(t,_make(count,2,2,4,2*count),[DOSE],6,2*count,2*count)
		_check(t,base,[FAN,DOSE],2,count*4,count*4)
		_check(t,base,[DOSE,FAN],2,count*4,count*4)
	var four := _check(t,_make(1,2,4,4,8),[],4,8,4)
	var all := _check(t,_make(1,2,4,8,8),[],8,8,8)
	t.check(four and all and four.price==21 and all.price==29 and four.pay.damage==20 and all.pay.damage==28,"real extra reach has a price")
	Lines.Ui.language = lang
	return true
