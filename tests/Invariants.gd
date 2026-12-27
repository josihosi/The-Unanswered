extends RefCounted
## Shared boundary probes for the same six arena arrangements.
const A := preload("res://tests/ArenaCase.gd")
const F := preload("res://tests/Fixtures.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Contract := preload("res://scripts/spells/SpellContract.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Effects := preload("res://scripts/spells/SpellEffects.gd")
const Upgrades := preload("res://scripts/spells/UpgradeDraft.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Draft := preload("res://scripts/spells/Grimoire.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")

func _bounds(t) -> void:
	for pair in [[59,60,61,359,360,361],[0,1,2,39,40,41],[0,1,2,7,8,9]]:
		for value in pair:
			var lhs: Dictionary
			match pair[4]:
				360: lhs = Contract.validate("set_cast",F.mesh().cast.merged({"cooldown":value},true))
				40: lhs = Contract.validate("define_payloads",{"payloads":[F.packet([F.damage(value)])]})
				_: lhs = Contract.validate("add_rules",{"rules":[F.rule(1,"timer",F.near(40,value),[F.apply()])],"channels":[]})
			t.check(lhs.is_empty()==(value>=pair[1] and value<=pair[4]),"range check "+str(pair[4])+" "+str(value))
	var draft := F.mesh()
	var c := A.compile(draft)
	t.check(c.ok and c.bounds.power==55 and c.bounds.min_cooldown==240,"P11 first legal grid tick")
	for cd in [216,234,240,246]:
		draft.cast.cooldown = cd
		var r := A.compile(draft)
		t.check(r.ok==(cd>=240),"P11 cooldown boundary "+str(cd))
		if not r.ok:
			t.check(r.feedback.code=="OVER_POWER" and r.feedback.min_cooldown==240 and r.feedback.used==55,"honest shortest fit")
	var gains := []
	for i in 3:
		gains.append({"id":0,"field":"cadence"})
		var result := Compiler.compile(c.draft,true,{},gains)
		t.check(result.spell.data.cooldown==[295,289,284][i] and result.bounds.overlap==[1,2,2][i],"upgrade rechecks overlap "+str(i))
	for n in [119,120,121]:
		var request := F.hourglass()
		for b in request.bodies: b.life = n
		var result := A.compile(request)
		t.check(result.ok==(n<=120),"stored path capacity "+str(n))
		if n==120 and result.ok:
			var runtime := Runtime.new(result.spell,World.new())
			for i in 121: runtime.step(i==0)
			t.check(runtime.roots[1].tracks[1].sealed and runtime.roots[1].tracks[1].points.size()==121,"last stored point retained")
			for i in 127: runtime.step()
			t.check(runtime.roots.is_empty() and runtime.fault=="","track reader released")
	var loop := F.definition([F.ACTOR],[F.packet([F.damage(3)])],
		[F.cast([F.make(1)]),F.rule(1,"spawn",F.SELF,[F.make(1)]),F.rule(1,"timer",F.near(60),[F.apply()],1,{"at":1})])
	t.check(not A.compile(loop).ok,"unbounded recursion rejected")
	loop.rules[1].delay = 1
	t.check(not A.compile(loop).ok,"delay alone does not prove termination")
	var changed := F.tortoise()
	changed.rules[2].actions[0].amount = 2
	t.check(not A.compile(changed).ok,"one threshold consumes its full price")
	changed = F.lantern()
	changed.rules[2].actions = [F.make(2)]
	t.check(not A.compile(changed).ok,"phase listener needs a reachable phase writer")
	changed = F.lantern()
	changed.rules[3].actions.append({"kind":"phase","ref":"source","value":2})
	t.check(not A.compile(changed).ok,"phase changes cannot feed an unbounded reaction")
	changed = F.tortoise()
	changed.rules[1].tests[2] = {"kind":"exists","ref":"slot8"}
	t.check(not A.compile(changed).ok,"an existence guard cannot read an undeclared channel")
	changed = F.portal()
	changed.rules[4].actions[0].group = 2
	t.check(not A.compile(changed).ok,"transit needs a pair in its own group")
	var chain := F.lightning()
	chain.rules[1].quota = 4
	chain.rules[1].each = 4
	chain.rules[1].tests[0].max = 0
	var limited := A.compile(chain)
	t.check(limited.ok,"a charged delayed edge is finite")
	if limited.ok:
		var world := World.new()
		for i in 5: world.add(i+1,world.caster+Vector2(50+i*40,0))
		var rt := Runtime.new(limited.spell,world)
		for step in 32: rt.step(step==0)
		t.check(rt.fault=="" and rt.stats.hits==2 and rt.stats.peak_links==1,
			"payload receipt carries the spent generation even when unused quota remains")
	var expensive := F.definition([F.ACTOR],[F.packet([F.damage(8)],{"scale":150})],
		[F.cast([F.make(1)]),F.rule(1,"timer",F.near(140,5),[F.apply()],10,{"at":1,"repeat":2,"gap":8,"each":10})],
		{"cooldown":360})
	var too_large := A.compile(expensive)
	t.check(not too_large.ok and too_large.feedback.code=="OVER_POWER" and too_large.feedback.used==121 and too_large.feedback.min_cooldown==0,
		"two 60-point attacks plus persistent owner cannot fit")
	for n in [7,8,9]:
		var bodies := F.definition([F.ACTOR],[F.packet([F.damage(1)])],
			[F.cast([F.make(1,{"count":5}),F.make(1,{"count":n-5})]),F.rule(1,"timer",F.near(180),[F.apply()],n,{"at":30})])
		t.check(A.compile(bodies).ok==(n<=8),"root actor count "+str(n))
		bodies.bodies[0] = F.ACTOR.merged({"life":300},true)
		bodies.cast.cooldown = 150
		t.check(not A.compile(bodies).ok,"overlap multiplies actors "+str(n))
	for item in [[F.bell(),22],[F.flock(),54],[F.tortoise(),61],[F.mesh(),55],[F.garden(),43]]:
		t.check(A.compile(item[0]).bounds.power==item[1],"hand ledger "+str(item[1]))

func _authority(t) -> void:
	var d := Compiler.blank()
	for forged in [F.mesh().cast.merged({"price":0}),F.mesh().cast.merged({"cooldown":true},true),
		F.mesh().cast.merged({"trigger":"bind"},true)]:
		t.check(not Compiler.edit(d,"set_cast",forged).ok and d==Compiler.blank(),"closed edits leave original revision alone")
	var book := Draft.new()
	book.reset(77,89)
	book.enter(3)
	var c := A.compile(F.bell())
	t.check(book.issue(c.spell,1,{"ok":true,"id":"other"}).is_empty(),"reject proof for another spell")
	t.check(book.issue(c.spell,1,{"ok":true,"id":c.spell.data.mechanics,"samples":12,"casts":3}).is_empty(),
		"an empty proof cannot authorize a binding")
	var offer := book.issue(c.spell,1,Balance.new().evaluate(c.spell))
	t.check(offer.is_read_only() and c.spell.data.effective.rules[1].actions.is_read_only(),"deeply immutable quote and graph")
	t.check(not book.bind(offer.id,2,false) and not book.bind("other",1,false),"forged and stale quote")
	book.close()
	t.check(book.earn_level(2),"a real level funds a hand")
	book.enter(4)
	t.check(not book.bind(offer.id,1,false),"earlier visit cannot bind")
	book.keep()
	var cards := Upgrades.ordinary(book.upgrade_context())
	t.check(book.accept_choices(cards),"ordinary options")
	book.reset(78,89)
	book.enter(1)
	book.keep()
	t.check(not book.accept_choices(cards) and not book.choose(cards.choices[0].id,{}),"old choices invalid after restart")

func _space(t) -> void:
	var ordered := [Vector2(80,0),Vector2(16,0),Vector2(-16,0),Vector2(40,0),Vector2(3,0)]
	for order in [[1,2,3,4,5],[3,2,4,1,5],[5,4,3,2,1]]:
		var world := World.new()
		for id in order: world.add(id,world.caster+ordered[id-1],id*10.0)
		world.prepare()
		t.check(world.pick(world.caster,200,2)==[-5,-2],"nearest two, complete candidates, deterministic tie")
		t.check(world.pick(world.caster,200,2,"strongest")==[-5,-4],"highest HP")
	var dense := World.new()
	for i in 257: dense.add(i+1,dense.caster+Vector2(40,0))
	var aim := F.frost()
	aim.cast.requires_target = true
	var runtime := Runtime.new(A.compile(aim).spell,dense)
	runtime.step(true)
	t.check(not runtime.stopped and runtime.stats.casts==1 and dense.target_tests==257,"charge unique candidates rather than edges")
	runtime.stop()
	for trigger in ["invoke","auto"]:
		dense = World.new()
		for i in range(1,World.Grid.MAX_CANDIDATES+2): dense.add(i,dense.caster+Vector2(40,0))
		aim.cast.trigger = trigger
		runtime = Runtime.new(A.compile(aim).spell,dense)
		runtime.step(true)
		t.check(not runtime.stopped and runtime.fault=="" and runtime.unavailable_reason=="crowd_limit" and runtime.stats.casts==0
			and runtime.ready_at==0 and runtime.bodies.is_empty() and runtime.stats.damage==0,"refuse incomplete nearest set without payment "+trigger)
		t.check(dense.grid_reads<=World.Grid.MAX_BUCKET_READS and dense.target_tests==0 and dense.queries<=World.MAX_REQUESTS,"bounded failed lookup")
		dense.foes.erase(World.Grid.MAX_CANDIDATES+1)
		runtime.step(trigger=="invoke")
		t.check(not dense.dense and runtime.stats.casts==1 and runtime.unavailable_until<0,"retry once on a fresh search "+trigger)
		runtime.stop()
	var grid := World.Grid.new()
	for id in 1100: grid.insert(1100-id,Vector2.ZERO,Vector2.ZERO,16)
	t.check(grid.query(-Vector2.ONE,Vector2.ONE).is_empty() and grid.saturated and grid.reads<=World.Grid.MAX_BUCKET_READS,
		"no partial IDs returned for an oversized bucket")
	grid.clear()
	for i in 512: grid.insert(512-i,Vector2.ZERO,Vector2.ZERO,16)
	t.check(grid.query(-Vector2.ONE,Vector2.ONE)==range(1,513) and grid.reads==2048 and not grid.saturated,"deduplicate and order across cells")
	t.check(grid.query(-Vector2.ONE,Vector2.ONE,true,2000).is_empty() and grid.saturated,"independent membership budget")
	var tests := World.new()
	tests.grid = grid
	for i in 8: tests.candidates(-Vector2.ONE,Vector2.ONE)
	t.check(not tests.dense and tests.grid_reads==World.MAX_READS and tests.target_tests==World.MAX_TESTS,"inclusive aggregate limits")
	t.check(not tests.room_for(1) and tests.candidates(-Vector2.ONE,Vector2.ONE).is_empty() and tests.grid_reads==World.MAX_READS,
		"next action cannot begin a partial volley")
	var spatial := World.new()
	for i in 33: spatial.pick(spatial.caster,30,1)
	t.check(spatial.dense and spatial.queries==World.MAX_REQUESTS,"failed request does not overrun counter")

func _field_limits(t) -> void:
	var spell := F.definition([F.ACTOR,F.ZONE],[F.packet([F.damage(2)])],
		[F.cast([F.make(1)]),F.rule(1,"timer",F.SELF,[F.make(2)],2,{"at":4,"gap":6,"repeat":2}),
		F.rule(2,"contact",F.SUBJECT,[F.apply()],2,{"policy":"once"})])
	var result := A.compile(spell)
	if not result.ok:
		t.check(false,"timer and paired fields "+str(result.feedback))
		return
	var emitter := {"field":"radius","id":1}
	var data: Dictionary = result.spell.data
	t.check(Upgrades._unused_radius(data,emitter) and
		not Upgrades._unused_radius(data,{"field":"radius","id":2}) and
		not Upgrades._unused_radius(data,{"field":"life","id":1}),
		"only the emitter radius is inert, the child still needs its full trials")
	for dependency in ["catch","arena_birth","vitality","pair","one_in","branch"]:
		var dependent := data.duplicate(true)
		match dependency:
			"vitality": dependent.effective.bodies[0].vitality = 6
			"pair": dependent.effective.bodies.append({"relation":"pair"})
			"one_in": dependent.effective.rules[1].one_in = 2
			"branch": dependent.choice = {"mode":"seeded"}
			_: dependent.children[1][dependency] = [3]
		t.check(Upgrades._unused_radius(dependent,emitter)==(dependency in ["one_in","branch"]),
			"only an actual consumer can make a passive radius matter "+dependency)
	var w := World.new()
	w.add(1,w.caster+Vector2.RIGHT*42)
	var rt := Runtime.new(result.spell,w)
	var due := []
	for tick in 17:
		rt.step(tick==0)
		if rt.events.any(func(e):return e.kind=="hit"): due.append(tick)
	t.check(due==[5,11] and w.foes[1].hp==96 and rt.stats.casts==1,
		"each timed child pays once despite continuous contact "+str(due))
	t.check(w.target_tests==2 and rt.fault=="","spent fields still undergo the density limit")
	rt.stop()
	var zone := F.definition([F.ZONE],[F.packet([F.damage(3)]),F.packet([F.damage(5)])],
		[F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,[F.apply()]),
		F.rule(1,"exit",F.SUBJECT,[F.apply(2)])])
	var mixed := A.compile(zone)
	if not mixed.ok:
		t.check(false,"contact then exit "+str(mixed.feedback))
		return
	w = World.new()
	w.add(1,w.caster)
	rt = Runtime.new(mixed.spell,w)
	rt.step(true)
	rt.step()
	rt.step()
	t.check(w.foes[1].hp==97,"a continuous contact has only spent the first rule")
	w.foes[1].pos = w.caster+Vector2.RIGHT*95
	rt.step()
	t.check(w.foes[1].hp==92 and rt.stats.hits==2,"an exit listener still receives the sweep")
	rt.stop()
	for offset in [88.0,88.02,120.0]:
		w = World.new()
		w.add(1,w.caster+Vector2(-120,offset))
		rt = Runtime.new(result.spell,w)
		for i in 5: rt.step(i==0)
		w.foes[1].pos = w.caster+Vector2(120,offset)
		rt.step()
		t.check(w.foes[1].hp==(98 if offset==88 else 100),"only the exact tangent touches "+str(offset))
		rt.stop()

func _rolling_heal(t) -> void:
	var w := World.new()
	w.hp = 10
	var rt := Runtime.new(A.compile(F.flock()).spell,w)
	# Isolate settlement from movement after the real two-trip P14 witness.
	for test in [[66,1,4.0],[138,1,4.0],[242,2,0.0],[246,2,4.0]]:
		var id: int = test[1]
		if not rt.roots.has(id):
			rt.roots.clear()
			rt.roots[id] = {"id":id,"used":{}}
		var source := {"source":5}
		rt.bodies[5] = {"type":1,"bank_open":true,"gone":false,"banks":{1:{"amount":40,"end":test[0]+10}}}
		rt.evidence.clear()
		rt.tick = test[0]
		w.stamp = rt.tick
		var hp := w.hp
		Effects.settle(rt,rt.roots[id],source,1)
		t.check(rt.evidence.has("1.settle")==(test[2]>0),"a capped settlement gives no recovery evidence")
		t.check(w.hp-hp==test[2] and rt.bodies[5].banks.is_empty() and not rt.bodies[5].bank_open,"rolling bank "+str(rt.tick))
		w.stamp += 5
		Effects.settle(rt,rt.roots[id],source,1)
		t.check(w.hp-hp==test[2],"spent return cannot claim later")
	t.check(rt.stats.healing==12 and w.hp==22,"actual rolling payout")

func run(t):
	_bounds(t)
	_authority(t)
	_space(t)
	_field_limits(t)
	_rolling_heal(t)
	if not await _timed_stun(t): return false
	if not await _lethal(t): return false
	return true

func _timed_stun(t) -> bool:
	var a := A.new(t)
	var data := F.definition([F.ACTOR],[F.packet([{"kind":"stun","duration":18}])],[
		F.cast([F.make(1)]),
		F.rule(1,"timer",F.near(160,2),[F.apply()],4,{"at":100,"repeat":2,"gap":10,"each":2})])
	if not await a.begin("C2/window",data): return false
	var enemy = a.unit(1,Vector2(16,0))
	var boss = a.unit(2,Vector2(124,0),100,true)
	for tick in 120:
		if tick==100: enemy.damage_timer = 0.0
		if tick==101: enemy.speed = 30
		var location: Vector2 = enemy.global_position
		var progress: float = enemy.damage_timer
		await a.step()
		if tick==100: t.check(a.ticks("stun")==[100] and not enemy.immobilized,"cue at 100")
		if tick>100 and tick<119:
			t.check(enemy.immobilized and enemy.global_position==location and enemy.damage_timer==progress and not boss.immobilized,"stun tick "+str(tick))
		if tick==119:
			t.check(not enemy.immobilized and enemy.damage_timer>progress and enemy.velocity!=Vector2.ZERO,"movement and contact at 119")
	t.check(a.ticks("stun")==[100] and a.rt.stats.control==18 and a.rt.immunity[enemy.serial]==209,"second stun and boss control both denied")
	await a.finish()
	await t.process_frame
	return true

func _lethal(t) -> bool:
	var a := A.new(t)
	var spec := F.mesh()
	spec.rules[0].actions[0].heading = "radial"
	if not await a.begin("C5/last",spec): return false
	a.game.wave = 20
	for tick in 120: await a.step()
	var point: Vector2 = a.targets(3).front().pos
	a.wm._spawn_boss(point,a.wm._find_boss_def(20))
	var boss = a.game.enemies.values().front()
	boss.speed = 0
	boss.hp = 1
	boss._ability_timer = 999
	var visits: int = a.game.visit_id
	var wallet: int = a.game.player_stats.materials
	var signals := [0]
	a.game.game_won.connect(func():signals[0]+=1,CONNECT_ONE_SHOT)
	await a.step()
	var denial: Dictionary = boss.take_hit(20)
	t.check(a.game.game_state=="win" and signals[0]==1 and a.game.visit_id==visits and not a.game.visit_open,"one direct victory in mid-chain")
	t.check(not denial.accepted and a.game.player_stats.total_kills==1 and a.game.player_stats.total_damage==1 and
		a.game.player_stats.materials-wallet==int(round(80*(1+a.game.player_stats.materials_pct))),"simultaneous lethal packet paid once")
	t.check(a.rt.stopped and a.rt.roots.is_empty() and a.rt.queue.is_empty() and a.rt.bodies.is_empty() and a.wm.magic==null,"all live waves, links and jobs invalidated")
	a.wm.set_physics_process(true)
	await t.process_frame
	return true
