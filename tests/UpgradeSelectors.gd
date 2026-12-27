extends RefCounted
## Foes here are independent of the upgrade check's generated layouts.
## Compare settled HP and receipt times on either side of one clock edit.
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
const P := preload("res://scripts/spells/UpgradeProof.gd")
const B := preload("res://scripts/spells/SpellBalancer.gd")
const W := preload("res://scripts/spells/UpgradeWitness.gd")
const ORDERS := ["nearest","strongest","largest","smallest"]
const HEALTH := [1500.0,2100.0,1700.0,1800.0]
const DISTANCE := [61,97.5,133,162]
var balance := B.new()

func _plan(early: Dictionary, late: Dictionary, read: Dictionary, gate: int, mode: String) -> Dictionary:
	var tag := {"kind":"mark","channel":1,"amount":2}
	var test := [{"kind":"mark","channel":1,"min":1}]
	var packets := [F.packet([tag]),F.packet([F.damage(1)])]
	var channel := F.channel("mark",2,64,"victim")
	var first := F.rule(1,"timer",early,[F.apply()],early.limit,F.repeat_at(4))
	var last := F.rule(1,"timer",late,[F.apply()],late.limit,F.repeat_at(gate))
	var clock := F.rule(1,"timer",read,[F.apply(2)],read.limit*2,F.repeat_at(10,2,22,{"tests":test}))
	var rules := [F.cast([F.launch()]),first,last,clock]
	match mode:
		"reverse": rules = [rules[0],first,clock,last]
		"distance": first.tests = [{"kind":"distance","reach":79}]
		"ordinary": first.tests = [{"kind":"ordinary"}]
		"overlap": rules.append(F.rule(1,"timer",F.near(144),[F.apply()],1,F.repeat_at(5)))
		"count":
			channel = F.channel("count",2,64,"victim")
			for rule in [first,last]: rule.actions = [{"kind":"add","channel":1,"amount":1}]
			clock.tests = [{"kind":"amount","channel":1,"min":1}]
			clock.actions = [F.apply()]
			packets = [F.packet([F.damage(1)])]
		"spend":
			clock.tests = []
			packets[1].effects.append({"kind":"consume","channel":1,"amount":1})
		"subject","area":
			clock.tests = []
			var receiver := F.SUBJECT if mode=="subject" else F.near(380,4)
			var quota: int = 2*read.limit if mode=="subject" else 8
			rules.append(F.rule(-2,"hit",receiver,[F.apply(3,"impact")],quota,{"delay":5,"each":quota,"tests":test}))
			packets.append(F.packet([F.damage(1)]))
		"several":
			# A late writer must find a target missed by *both* earlier ones.
			rules.append(F.rule(1,"timer",F.near(200,1,"largest"),[F.apply()],1,F.repeat_at(5)))
	var raw := F.definition([{"kind":"point","life":52,"art":1}],packets,rules,{"channels":[channel]})
	return C.blank().merged(raw,true).merged({"style":F.STYLE},true)

func _paid(t,spell,rotate: bool,even := false,overlap := false) -> Dictionary:
	var world := R.World.new()
	for i in 4:
		world.add(i+1,world.caster+Vector2.RIGHT*DISTANCE[i],HEALTH[0 if even else i],i==2)
	world.direct(4,"shrink",Vector2.ZERO)
	if overlap: world.direct(1,"shrink",Vector2.ZERO)
	var rt := R.new(spell,world)
	var taps := []
	for tick in spell.data.bounds.last+2:
		if rotate:
			for i in 4:
				var f: Dictionary = world.foes[i+1]
				f.previous = f.pos
				f.pos = world.caster+Vector2.from_angle(i*TAU/4+tick*0.03)*DISTANCE[i]
		rt.step(tick==0)
		for e in rt.events:
			if e.kind=="payment": taps.append([tick,e.payload,e.target])
	var loss := []
	for i in 4: loss.append(HEALTH[0 if even else i]-world.foes[i+1].hp)
	t.check(rt.stats.casts==1 and rt.fault=="" and not rt.stopped and not rt.roots and not rt.queue and not rt.statuses,"selector episode drains")
	rt.stop()
	return {"hp":loss,"pays":taps}

func _compare(t,early: Dictionary,late: Dictionary,read: Dictionary,gate: int,mode: String,keep: bool) -> void:
	var label := str([early,late,read,gate,mode])
	var change := {"field":"gap","id":3 if mode=="reverse" else 4}
	var old := C.compile(_plan(early,late,read,gate,mode))
	if not old.has("spell"):
		t.check(false,label+" original "+old.get("code",""))
		return
	var next := C.evolve(old.spell,{},change)
	if not next.has("spell"):
		t.check(false,label+" edit "+next.get("code",""))
		return
	for moving in [false,true]:
		var a := _paid(t,old.spell,moving,false,mode=="overlap")
		var b := _paid(t,next.spell,moving,false,mode=="overlap")
		t.check(a.pays.size()>0 and (a.hp==b.hp)==keep,label+" actual "+str([a,b]))
		if mode in ["subject","area"]:
			var parent: int = 2*read.limit
			t.check(a.pays.filter(func(v):return v[1]==2).size()==parent and b.pays.filter(func(v):return v[1]==2).size()==parent,"unconditional parent preserved")
			t.check(a.pays.filter(func(v):return v[1]==3).size()==3 and b.pays.filter(func(v):return v[1]==3).size()==(3 if keep else 2),"delayed descendant paid its own recipients")
		elif keep: t.check(a.pays.back()[0]==32 and b.pays.back()[0]==26,label+" earlier final payoff")
	# Two strongest searches may be redundant in the ranked layout,
	# yet differ when a hit knocks the first foe out of a health tie.
	if early==late and early.order=="strongest" and gate==27:
		var a := _paid(t,old.spell,false,true)
		var b := _paid(t,next.spell,false,true)
		t.check(a.hp==[2.0,1.0,0.0,0.0] and b.hp==[2.0,0.0,0.0,0.0],"a payment changes the strongest role")
		keep = false
	t.check(P._keeps_schedule(old.spell,next.spell,change,balance)==keep,"selector timing "+label)

func run(t):
	var all := F.near(200,4)
	var near := F.near(200)
	var strong := F.near(200,1,"strongest")
	for first in ORDERS:
		for second in ORDERS:
			for gate in [26,27]:
				_compare(t,F.near(200,1,first),F.near(200,1,second),all,gate,"",gate==26 or first==second)
	for gate in [26,27]:
		_compare(t,F.near(97,4),F.near(98,4),all,gate,"",gate==26)
		_compare(t,all,all,all,gate,"distance",gate==26)
		_compare(t,all,all,all,gate,"ordinary",gate==26)
		# The nearest and the largest foes already have marks. Only
		# the later narrow search can include the middle-sized one.
		_compare(t,F.near(196,1,"largest"),F.near(110,1,"largest"),all,gate,"overlap",gate==26)
		_compare(t,near,strong,all,gate,"count",gate==26)
		_compare(t,strong,near,all,gate,"spend",gate==26)
		_compare(t,near,F.near(200,1,"smallest"),all,gate,"several",gate==26)
		# Identical order. A wider search fills up on an outer rival.
		_compare(t,strong,F.near(84,1,"strongest"),F.near(160,3,"strongest"),gate,"",gate==26)
	_compare(t,strong,near,all,26,"reverse",false)
	# A subject listener must qualify on the incoming hit too. A deferred
	# nearby search sees the mark placed in the intervening five ticks.
	for gate in [26,27,31,32]:
		_compare(t,strong,near,all,gate,"subject",gate==26)
		_compare(t,strong,near,near,gate,"area",gate<=31)
	var plain := _plan(near,near,all,27,"")
	plain.rules[3].tests = []
	t.check(W.layouts(plain,0).is_empty(),"ungated attacks add no state-dependent trials")
	return true
