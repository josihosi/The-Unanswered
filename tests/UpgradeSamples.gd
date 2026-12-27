extends RefCounted
## Graph construction and sensory controls. IDs are source indices.
## Independent spell inputs. No production code reads these examples.
const F=preload("res://tests/Fixtures.gd")
const G=preload("res://tests/UpgradeGraph.gd")

static func active():
	var d=F.definition([F.mobile(F.SHOT,84,{"kind":"seek","speed":240,"reach":80,"turn":570})],
		[F.packet([F.damage(2)])],[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])])
	return d

static func repeated(operator: String):
	var d=F.flock()
	d.rules[0].select.limit=1
	d.rules[0].quota=1
	d.rules[1].each=2
	d.rules[1].quota=2
	d.rules[2].quota=2
	d.rules[3].quota=1
	d.payloads[0].effects[0].amount=2
	d.payloads[0].leech=25
	if operator=="short": d.bodies[0].life=68
	return d

static func net():
	# A -- B -- C. The initial contact fires a separate packet along
	# connected routes. The farther target becomes reachable in two steps.
	var d=F.network(true)
	d.payloads=[F.packet([F.damage(2)]),F.packet([F.damage(3)])]
	d.rules[-1].actions=[F.edge(2,"slot2","target")]
	d.rules.append(F.rule(-1,"hit",{"kind":"connected","group":1,"hops":1,"limit":2},[F.apply(2,"impact")],2))
	return d

static func nodes():
	var point={"kind":"point","life":100,"art":1}
	var wave={"kind":"travel","group":1,"hops":1,"visits":2,"fan":1,"delay":10}
	return F.definition([point,F.EDGE],[F.packet([F.damage(2)])],[
		F.cast([F.launch(),F.launch(1,{"offset":72}),F.edge(2,"out1","out2")]),
		F.rule(1,"spawn",F.near(100,1,"nonadjacent",1),[F.edge(2,"source","target")],1),
		F.rule(0,"timer",F.SELF,[F.launch(1,{"offset":144})],1,F.repeat_at(2)),
		F.rule(0,"timer",F.members(1),[wave],1,F.repeat_at(8)),
		F.rule(1,"arrival",F.near(192),[F.apply()],2)])

static func gates():
	var d=F.portal(false)
	d.bodies[2]=d.bodies[2].merged({"span":152},true)
	d.rules[4].quota=1
	return d

static func marks():
	var d=F.boomerang()
	d.channels[0].cap=2
	d.rules[2].tests[-1].min=2
	d.payloads[1].effects[0].amount=2
	d.payloads[0].effects.append(F.damage(1))
	return d

static func pair_edge():
	var post={"kind":"point","life":90,"art":1}
	var line=F.EDGE.merged({"sense_until":12},true)
	return F.definition([post,line],[F.packet([F.damage(2)])],[F.cast([F.launch(),F.launch(1,{"offset":128}),F.edge(2,"out1","out2")]),
			F.rule(2,"cross",F.SUBJECT,[F.apply()],3,{"policy":"once","each":3})])

static func charge():
	var d=F.tortoise()
	d.rules[1].each=2
	d.rules[1].quota=2
	d.rules[1].tests[0].max_hp=8
	d.rules[2].actions[0].amount=2
	d.rules[2].tests[0].min=2
	return d

static func intercept():
	var d=F.tortoise()
	d.rules[1].each=1
	d.rules[1].quota=1
	d.rules[1].tests[0].max_hp=8
	return d

static func timed():
	return F.definition([F.SHOT],[F.packet([F.damage(2)])],[F.cast([F.launch()]),
		F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE],1,{"tests":[{"kind":"before","age":9}]})])

static func distance():
	return F.definition([F.ACTOR],[F.packet([F.damage(2)])],[F.cast([F.launch()]),F.rule(1,"timer",F.near(184),[F.apply()],1,F.repeat_at(18,1,0,
		{"tests":[{"kind":"distance","reach":100}]}))])

static func utility(options):
	var b=F.ZONE if options.kind=="veil" else F.ACTOR
	return F.definition([b.merged({"utility":options})],[],[F.cast([F.launch()])])

static func active_edge():
	var d=F.network()
	d.bodies[1]=d.bodies[1].merged({"span":68},true)
	d.payloads=[F.packet([F.damage(2)]),F.packet([F.damage(3)])]
	d.rules.append(F.rule(-1,"hit",{"kind":"connected","group":1,"hops":1,"limit":2},[F.apply(2,"impact")],2))
	return d

static func ailments(kind):
	var times={"panic":24,"fear":24,"charm":30,"shrink":24,"transfigure":30,"hold":12,"stun":6}
	var p=F.packet([{"kind":kind,"duration":times[kind]},F.damage(1)])
	return F.definition([F.ACTOR],[p],[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()],1,{"policy":"once"})])

static func resistant():
	return F.definition([F.ACTOR.merged({"vitality":8})],[F.packet([F.damage(2)])],[F.cast([F.launch()]),
			F.rule(1,"timer",F.near(180),[F.apply()],3,F.repeat_at(6,3,30))])

static func samples():
	return {"lock":[active(),"seek_range",1],"flights":[repeated("working"),"trips",4],"fresh_turn":[F.boomerang(),"outbound",1],
		"network":[net(),"network",6],"link":[active_edge(),"span",2],"transfer":[gates(),"span",3],"radio":[nodes(),"relay",4],
		"late":[timed(),"window",2],"gate":[distance(),"proximity",2],"crossing":[pair_edge(),"sense",2],"charges":[charge(),"threshold",3],
		"block":[intercept(),"intercept",2],"notes":[marks(),"marks",1],
		"carry":[utility({"kind":"retrieve","radius":96,"limit":1}),"capacity",1],
		"range":[utility({"kind":"retrieve","radius":96,"limit":1}),"utility_range",1],
		"exchange":[utility({"kind":"exchange","reach":120}),"utility_range",1],
		"tank":[resistant(),"vitality",1],
		"lure":[utility({"kind":"lure","ticks":24,"limit":1}),"conceal",1],
		"crowd":[utility({"kind":"lure","ticks":24,"limit":1}),"capacity",1],
		"smoke":[utility({"kind":"veil","ticks":24,"limit":1}),"conceal",1],
		"ward":[utility({"kind":"refill_barrier","hp":4,"radius":96,"limit":1}),"capacity",1]}

static func options():
	var table=samples()
	for k in ["panic","fear","charm","shrink","transfigure","hold","stun"]:
		table[k]=[ailments(k),k,1]
	return table

static func encounters():
	var near=Vector2(80,0)
	var mid=Vector2(128,0)
	var far=Vector2(182,0)
	var s={
		"lock":[[Vector2(0,100)],[Vector2(0,210)]],
		"flights":[[near],[Vector2(440,0)]],
		"fresh_turn":[[Vector2(218,0)],[near]],
		"network":[[Vector2(45,0),near,mid],[Vector2(45,0),near]],
		"link":[[Vector2(38,0),mid],[Vector2(38,0),near]],
		"transfer":[[Vector2(330,0)],[Vector2(40,120)]],
		"radio":[[mid],[Vector2(360,0)]],
		"late":[[mid],[near]],"gate":[[mid],[near]],
		"crossing":[{"foes":[Vector2(64,-4)],"cross":18},{"foes":[Vector2(64,-4)],"cross":8}],
		"charges":[{"foes":[far],"shots":[4]},{"foes":[far],"shots":[]}],
		"block":[{"foes":[far],"shots":[4,14]},{"foes":[far],"shots":[4]}],
		"notes":[[near],[Vector2(368,0)]],
		"carry":[{"foes":[],"loot":[near,Vector2(36,0)]},{"foes":[],"loot":[near]}],
		"range":[{"foes":[],"loot":[mid]},{"foes":[],"loot":[far]}],
		"exchange":[[Vector2(150,0)],{"foes":[near],"boss":true}],
		"tank":[[Vector2(22,0)],[mid]],
		"lure":[{"foes":[near],"move_owner":2,"pursuit":true},{"foes":[near],"pursuit":true}],
		"crowd":[{"foes":[near,mid],"move_owner":3,"pursuit":true},{"foes":[near],"move_owner":3,"pursuit":true}],
		"smoke":[{"foes":[near],"move_owner":1,"pursuit":true},{"foes":[near],"pursuit":true}],
		"ward":[{"foes":[],"loot":[near,Vector2(36,0)],"harm":[6,18,30]},{"foes":[],"harm":[6,18,30]}]}
	return s
