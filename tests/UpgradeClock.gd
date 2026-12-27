extends RefCounted
## An earlier signal and extra field time cost a real credit. Each needs a
## payoff and must leave the rest of a functioning spell intact.
const F := preload("res://tests/Fixtures.gd")
const A := preload("res://tests/ArenaCase.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const HOP := {"field":"hop","id":2}
const LIFE := {"field":"life","id":1}

static func relay(age: int, delay := 0, animate_only := false) -> Dictionary:
	var post := {"kind":"point","life":58,"art":1}
	var send := {"kind":"travel","group":1,"hops":1,"fan":1,"visits":2,"delay":14}
	var rules := [F.cast([F.launch(),F.launch(2,{"offset":96}),F.edge(3,"out1","out2")]),
		F.rule(0,"timer",F.members(1),[send],1,F.repeat_at(9)),
		F.rule(1,"spawn",F.near(220),[F.apply()]),
		F.rule(2,"timer",F.SELF,[{"kind":"phase","ref":"source","value":1}],1,F.repeat_at(age))]
	if not animate_only:
		rules.append(F.rule(2,"arrival",F.near(160),[F.apply()],1,
			{"tests":[{"kind":"phase","value":1}],"delay":delay}))
	# Deliberately reuse the same packet before and after transit.
	return F.definition([post.duplicate(),post,F.EDGE],[F.packet([F.damage(4)])],rules,{"cooldown":90})

static func field(cutoff: int) -> Dictionary:
	var zone := F.mobile(F.ZONE,24,{"kind":"fixed"})
	return F.definition([zone],[F.packet([{"kind":"slow","amount":10,"duration":12}]),F.packet([F.damage(2)])],[
		F.cast([F.launch()]),
		F.rule(1,"stay",F.SUBJECT,[F.apply()],2,{"each":2,"policy":"interval","rehit":24}),
		F.rule(1,"expire",F.near(220),[F.apply(2,"impact")],1,{"tests":[{"kind":"before","age":cutoff}]})],
		{"cooldown":90})

static func trial(t,spell) -> Dictionary:
	var world := World.new()
	world.add(1,world.caster+Vector2(48,0),1000)
	var rt := Runtime.new(spell,world)
	rt.receipts = Runtime.Payments.new()
	rt.receipts.begin()
	var log := []
	for tick in 110:
		rt.step(tick==0)
		for e in rt.events:
			if e.kind=="payment": log.append([tick,e.amount])
	t.check(rt.stats.casts==1 and rt.fault=="" and rt.roots.is_empty(),"one complete timing control")
	var out := {"paid":rt.receipts.totals,"damage":rt.stats.damage,"slow":rt.stats.slow,"seen":{1:true},
		"control":0,"useful":rt.stats.damage,"displacement":0,"horizon":110,"rolls":"","ok":true,"casts":1,"log":log}
	rt.stop()
	return out

func run(t):
	for row in [[23,0,0,false],[22,0,0,true],[22,0,1,false],[23,6,0,true],[29,6,0,false]]:
		var start:=A.compile(relay(row[0],row[1]))
		if not start.ok:
			t.check(false,"relay "+str(start.get("feedback")))
			return false
		var previous := [HOP] if row[2] else []
		var before := C.compile(start.spell.data.source,true,{},previous)
		var after := C.compile(start.spell.data.source,true,{},previous+[HOP])
		var a:=trial(t,before.spell)
		var b:=trial(t,after.spell)
		t.check(a.log.size()==2 and b.log.size()==1+int(row[3]),"actual payments "+str(row))
		t.check(Draft._blocked_clock(before.spell.data,HOP)!=row[3],"phase boundary "+str(row))
		t.check(Draft._useful(HOP,a,b)==row[3],"paid receiver on current binding "+str(row))
	var decor:=A.compile(relay(12,0,true))
	t.check(decor.ok and Draft._blocked_clock(decor.spell.data,HOP),"no upgrade for transit alone")
	for cutoff in [30,31]:
		var current:=A.compile(field(cutoff))
		var next:=C.compile(current.spell.data.source,true,{},[LIFE])
		var a:=trial(t,current.spell)
		var b:=trial(t,next.spell)
		t.check(b.slow>a.slow and b.log.size()==int(cutoff>30),"strict expiry ages")
		t.check(Draft._blocked_clock(current.spell.data,LIFE)==(cutoff==30) and
			Draft._useful(LIFE,a,b)==(cutoff==31),"must keep expiry operation despite extra control")
	return true
