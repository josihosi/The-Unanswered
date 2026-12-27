extends RefCounted
## Paired clean-room encounters for the atomic edit primitives. The same
## inputs go through the ordinary editor and the runtime used in play.
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")

static func shot(count := 2, legs := 2) -> Dictionary:
	return F.definition([F.mobile(F.SHOT,78,{"kind":"rebound","speed":420,"turn":540,"reach":210,"legs":legs})],
		[F.packet([F.damage(3)])],[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()],count,{"each":count,"policy":"once"})],
		{"cooldown":60})

static func companion(life := 90) -> Dictionary:
	var actor := F.mobile(F.ACTOR,life,{"kind":"orbit","radius":40,"angular":180,"approach":0},{"shape":F.disk(8)})
	var dart := F.mobile(F.SHOT,32,{"kind":"line","speed":420})
	return F.definition([actor,dart],[F.packet([F.damage(3)])],[
		F.cast([F.launch(1,{"frame":"owner"})]),F.rule(1,"timer",F.near(112),[F.make(2,{"heading":"toward"})],2,F.repeat_at(20,2,30)),
		F.rule(2,"contact",F.SUBJECT,[F.apply(),F.RETIRE],2)],{"cooldown":120})

static func orbit_charge(damage := 5, motion := "swing") -> Dictionary:
	var blade := F.mobile(F.ACTOR,24,{"kind":motion},{"kind":"blade",
		"shape":{"kind":"sector","reach":96,"windup":8,"active":12,"recovery":4,"angle":50}})
	return F.definition([blade],[F.packet([F.damage(damage)])],[F.cast([F.launch(1,{"frame":"owner"})]),
		F.rule(1,"contact",F.SUBJECT,[F.apply(1,"owner")],2,{"each":2,"policy":"once"})],{"cooldown":90})

static func arc(origin := "impact") -> Dictionary:
	var burn := {"kind":"burn","amount":2,"ticks":1,"interval":12,"channel":1}
	return F.definition([F.mobile(F.SHOT,36,{"kind":"line","speed":480})],
		[F.packet([F.damage(2),burn],{"element":"ember"}),F.packet([F.damage(2)])],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE]),
		F.rule(-1,"tick",F.near(100,1,"other"),[F.apply(2,origin)])],
		{"cooldown":60,"channels":[F.channel("status",1,18,"victim")]})

static func ring() -> Dictionary:
	return F.definition([F.ring(24,8,96,4)],[F.packet([{"kind":"stun","duration":12}])],
		[F.cast([F.launch()]),F.rule(1,"enter",F.SUBJECT,[F.apply()],2,{"each":2,"policy":"once"})],{"cooldown":60})

static func burst(radius := 48, targets := 2) -> Dictionary:
	var fire := {"kind":"burn","amount":1,"ticks":2,"interval":12,"channel":1}
	var slow := {"kind":"slow","amount":10,"duration":12}
	return F.definition([F.mobile(F.SHOT,36,{"kind":"line","speed":480})],
		[F.packet([F.damage(2)]),F.packet([fire,slow],{"element":"ember"})],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE]),
		F.rule(-1,"hit",F.near(radius,targets,"other"),[F.apply(2,"impact")],targets,{"each":targets})],
		{"cooldown":90,"channels":[F.channel("status",1,25,"victim")]})

static func see(t,spell,offsets: Array,boss := false) -> Dictionary:
	var w := World.new()
	for i in offsets.size(): w.add(i+1,w.caster+offsets[i],1000,boss)
	var rt := Runtime.new(spell,w)
	var hits := []
	for tick in spell.data.bounds.last+2:
		rt.step(tick==0)
		for event in rt.events:
			if event.kind=="payment": hits.append([tick,event.target,event.amount])
	t.check(not rt.stopped and rt.fault=="" and rt.stats.casts==1 and rt.roots.is_empty() and
		rt.stats.damage<=spell.data.bounds.damage,"ledger drained within certified work")
	var result := {"hits":hits,"control":rt.stats.control,"damage":rt.stats.damage,
		"loss":w.foes.values().map(func(f):return int(1000-f.hp))}
	rt.stop()
	return result

func _change(t,spell,field:String,id:int,power:int):
	var choice := {"field":field,"id":id}
	var ed := C.evolve(spell,{},choice)
	var source: Dictionary = spell.data.source
	var full := C.compile(source,true,{},spell.data.upgrades+[choice])
	if power<0:
		t.check(not ed.has("spell") and ed.code==full.code,"both paths reject "+field)
		return null
	t.check(ed.has("spell") and full.has("spell"),"valid edit "+field+" "+str(ed.get("code","")))
	if not ed.has("spell") or not full.has("spell"): return null
	var s: Dictionary = ed.spell.data
	t.check(ed.bounds.power==power and ed.bounds.power<=ed.bounds.budget and ed.bounds.rate==14+mini(10,s.upgrades.size()),
		"one earned quote "+field+" "+str(ed.bounds.power))
	t.check(s==full.spell.data and s.source==source and s.topology==spell.data.topology and s.art==spell.data.art,
		"replay from immutable art and original graph "+field)
	return ed.spell

func _pulse(t):
	var s=A.compile(companion()).spell
	var steady=[Vector2(40,0)]
	var both=steady+[Vector2(-60,0)]
	var far=[Vector2(150,35)]
	var third=_change(t,s,"pulse",2,10)
	var split=_change(t,s,"targets",2,13)
	var sight=_change(t,s,"acquire",2,7)
	t.check(see(t,s,steady).damage==6 and see(t,third,steady).hits.back()==[88,1,3.0],"a paid third attack")
	t.check(see(t,split,steady).damage==6 and see(t,split,both).loss==[6,6],"split only adds distinct victims")
	t.check(see(t,s,far).damage==0 and see(t,sight,far).damage==3,"acquire a new target")
	var a=_change(t,third,"targets",2,19)
	var b=_change(t,split,"pulse",2,19)
	t.check(a.data.effective==b.data.effective and a.data.id!=b.data.id and
		see(t,a,both)==see(t,b,both) and see(t,a,both).loss==[9,9],"ordered history with both causal paths funded")
	_change(t,A.compile(companion(79)).spell,"pulse",2,-1)
	var broken=companion()
	broken.rules[1].repeat=3
	broken.rules[1].quota=3
	t.check(see(t,A.compile(broken).spell,steady).damage==6,"extra timer alone is insufficient")
	_change(t,_change(t,_change(t,a,"damage",1,25),"damage",1,31),"damage",1,37)
	_change(t,third,"pulse",2,-1)

func _hits(t):
	var targets := [Vector2(90,0),Vector2(120,-84),Vector2(204,-132),Vector2(318,-132)]
	var s=A.compile(shot()).spell
	var three=_change(t,s,"legs",1,14)
	t.check(see(t,s,targets).loss==[3,3,0,0] and see(t,three,targets).loss==[3,3,3,0],"paid third leg")
	t.check(see(t,A.compile(shot(2,3)).spell,targets).damage==6 and see(t,three,targets.slice(0,1)).damage==3,"no phantom rebound")
	_change(t,three,"legs",1,-1)
	var blade=A.compile(orbit_charge()).spell
	var wide=_change(t,blade,"sweep",1,15)
	var early=_change(t,blade,"windup",1,10)
	var flank=[-50,-10,20].map(func(n):return Vector2.from_angle(deg_to_rad(n))*95)
	t.check(see(t,blade,flank).loss==[0,5,5] and see(t,wide,flank).loss==[5,5,5],"swing retains both and covers flank")
	t.check(see(t,early,flank).hits[0][0]+4==see(t,blade,flank).hits[0][0] and
		early.data.effective.bodies[0].shape.recovery==8,"windup moves to recovery")
	_change(t,A.compile(orbit_charge(5,"thrust")).spell,"sweep",1,-1)
	_change(t,A.compile(orbit_charge(8)).spell,"sweep",1,-1)

func _area(t):
	var s=A.compile(burst()).spell
	var broad=_change(t,s,"burst",3,8)
	var many=_change(t,broad,"targets",3,11)
	var strong=_change(t,many,"burn",2,17)
	var reversed=_change(t,_change(t,_change(t,s,"burn",2,12),"targets",3,17),"burst",3,17)
	t.check(strong.data.effective==reversed.data.effective,"area and dose commute")
	var points=[Vector2(100,0),Vector2(100,33),Vector2(100,-76),Vector2(102,86)]
	for row in [[s,[2,2,0,0]],[broad,[2,2,2,0]],[many,[2,2,2,2]],[strong,[2,4,4,4]]]:
		t.check(see(t,row[0],points).loss==row[1] and row[0].data.effective.bodies[0].shape.radius==4,"burst does not enlarge the carrier")
	var edge=A.compile(burst(300,3)).spell
	t.check(edge.data.bounds.power==11 and A.compile(burst(301,3)).spell.data.bounds.power==14,"search threshold kept")
	_change(t,edge,"burst",3,14)
	s=A.compile(ring()).spell
	var hold=_change(t,s,"stun",1,13)
	var more=_change(t,_change(t,s,"outer",1,9),"contacts",2,13)
	var cluster=[Vector2(76,0),Vector2(0,86),Vector2(-128,0),Vector2(0,-144)]
	t.check(see(t,s,cluster).control==24 and see(t,hold,cluster).control==36 and see(t,more,cluster).control==36 and
		see(t,more,cluster,true).control==0,"distinct alternatives and boss immunity")
	_change(t,hold,"contacts",2,-1)
	_change(t,more,"stun",1,-1)

func _ticks(t):
	var p=[Vector2(100,0),Vector2(150,-48)]
	var first=A.compile(arc()).spell
	var second=_change(t,first,"burn_ticks",1,10)
	var third=_change(t,second,"burn_ticks",1,14)
	t.check(second.data.effective.channels[0].life==25 and second.data.effective.rules[2].each==2 and
		second.data.effective.rules[2].quota==2,"own source and total execution limits both funded")
	t.check(see(t,first,p).loss==[4,2] and see(t,second,p).loss==[6,4] and see(t,third,p).loss==[8,6],
		"tick and successor at impact")
	_change(t,third,"burn_ticks",1,-1)
	var denied := C.compile(first.data.source,true,{},[{"field":"burn_ticks","id":1,"amount":9}])
	t.check(denied.get("code")=="UPGRADE","typed operation cannot carry an arbitrary magnitude")

func run(t):
	_pulse(t)
	_hits(t)
	_area(t)
	_ticks(t)
	return true
