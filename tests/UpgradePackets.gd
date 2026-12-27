extends RefCounted
## Check the charged packet against what actually reaches the target.
const C := preload("res://scripts/spells/SpellCompiler.gd")
const F := preload("res://tests/Fixtures.gd")
const A := preload("res://tests/ArenaCase.gd")
const X := preload("res://tests/Expressions.gd")
const V := preload("res://tests/CompositionSamples.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Book := preload("res://scripts/spells/Grimoire.gd")
const HIT := {"id":1,"field":"damage"}
const DOSE := {"id":1,"field":"burn"}
var balance := Balance.new()

func _take(t,spell,change: Dictionary,seed_value := 77):
	var book := Book.new()
	book.reset(34,seed_value)
	book.earn_level(2)
	book.enter(1)
	var issue := book.issue(spell,1,balance.evaluate(spell))
	if issue.is_empty() or not book.bind(issue.id,1,false) or not book.accept_choices(Draft.generate(book.upgrade_context(),balance)):
		t.check(false,"no valid paid hand "+str(change))
		return null
	for card in book.choices:
		if card.change!=change: continue
		t.check(Draft.value(spell.data,change)==card.before and book.choose(card.id,{}) and
			Draft.value(book.equipped.data,change)==card.after and book.equipped.data.bounds.rate==15 and
			book.equipped.data.bounds.power==card.cost and book.equipped.data.upgrades==[change],"one repriced step "+str(change))
		return book.equipped
	t.check(false,"missing "+str(change))
	return null

static func _packet(effects: Array,scale := 100,cd := 60):
	var burn := effects.any(func(e):return e.kind=="burn")
	var channels := [F.channel("status",1,96,"victim")] if burn else []
	var shot := F.SHOT.merged({"shape":{"kind":"point"}},true)
	var p := F.packet(effects,{"scale":scale,"element":"ember" if burn else "neutral"})
	return A.compile(F.definition([shot],[p],[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])],
		{"channels":channels,"cooldown":cd})).spell

static func _burn(amount: int,n := 3) -> Dictionary:
	return {"kind":"burn","amount":amount,"ticks":n,"interval":12,"channel":1}

func _rounding(t) -> void:
	for row in [[4,25,1,8,2],[7,150,10,8,12],[5,150,7,6,9],[6,33,1,7,2]]:
		var spell = _packet([F.damage(row[0])],row[1])
		var next = _take(t,spell,HIT)
		if next==null: return
		t.check(spell.data.bounds.damage==row[2] and next.data.bounds.damage==row[4] and
			next.data.effective.payloads[0].effects[0].amount==row[3] and Draft.value(next.data,HIT)==row[4],
			"take smallest actual step "+str(row))
		for s in [spell,next]:
			var w := World.new()
			w.add(1,w.caster+Vector2(80,0))
			var rt := Runtime.new(s,w)
			for tick in 240: rt.step(true)
			t.check(rt.fault=="" and rt.stats.casts==4 and rt.stats.damage==4*s.data.bounds.damage and
				w.foes[1].hp==100-rt.stats.damage,"four real payments "+str(row))
			rt.stop()
	var capped = _packet([F.damage(40)],25)
	t.check(C.compile(capped.data.source,true,{},[HIT]).get("code")=="UPGRADE","raw ceiling still applies")

func _ticks(t) -> void:
	var base = _packet([_burn(2)])
	var hot = _take(t,base,DOSE)
	if hot==null: return
	t.check(base.data.bounds.power==6 and hot.data.bounds.power==9 and hot.data.cooldown==60,"independent burn at cooldown floor")
	for boss in [false,true]:
		for sample in [base,hot]:
			var w := World.new()
			w.add(1,w.caster+Vector2(100,0),100,boss)
			var rt := Runtime.new(sample,w)
			var at := -1
			var offsets := []
			for tick in 90:
				rt.step(tick==0)
				for e in rt.events:
					if e.kind=="hit": at = tick
					if e.kind=="payment" and e.periodic: offsets.append(tick-at)
			t.check(rt.fault=="" and offsets==[12,24,36] and w.foes[1].hp==(94 if sample==base else 91),"unchanged schedule and recipients")
			rt.stop()
	var capped = _packet([_burn(8,1)])
	var costly = _packet([_burn(3,4)])
	t.check(C.compile(capped.data.source,true,{},[DOSE]).get("code")=="UPGRADE","dose ceiling")
	t.check(C.compile(costly.data.source,true,{},[DOSE]).get("code")=="OVER_POWER","all doses repriced before approval")
	for stack in ["target","source"]:
		var form := V.piece("field","fixed",V.touch(4,["burn"],"venom","repeat"),{"copies":3,
			"options":[{"kind":"attach","to":"victim_only"}]})
		var src: Dictionary = X.compose(form).draft.duplicate(true)
		src.cast.cooldown = 240
		src.channels[0].stack = stack
		var spell = C.compile(src,true,{},[DOSE]).spell
		var amount := 12 if stack=="target" else 36
		var w := World.new()
		w.add(1,w.caster+Vector2.RIGHT*190,1200,true)
		var rt := Runtime.new(spell,w)
		for tick in spell.data.bounds.last+2: rt.step(tick==0)
		t.check(rt.fault=="" and rt.stats.damage==amount and 1200-w.foes[1].hp==amount and
			spell.data.bounds.power==3+amount and spell.data.bounds.reserved_damage==12*12,
			"venom charge and safety reserve "+stack)
		rt.stop()

func _blast(t) -> void:
	var p := F.packet([F.damage(4),_burn(2)],{"element":"ember"})
	var field := F.ZONE.merged({"life":12,"shape":F.disk(40)},true)
	var spell = A.compile(F.definition([F.SHOT,field],[F.packet([F.damage(2)]),p],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE]),F.rule(-1,"hit",F.SELF,[F.make(2,{"at":"subject"})]),
		F.rule(2,"enter",F.SUBJECT,[F.apply(2)],4,{"policy":"once","each":4})],{"channels":[F.channel("status",1,48,"victim")]})).spell
	var seen := {}
	for seed_value in range(1,32):
		var book := Book.new()
		book.reset(1,seed_value)
		book.earn_level(2)
		book.enter(1)
		var proposal := book.issue(spell,1,balance.evaluate(spell))
		if not book.bind(proposal.id,1,false) or not book.accept_choices(Draft.generate(book.upgrade_context(),balance)):
			t.check(false,"blast hand")
			return
		for c in book.choices:
			if c.change.id==2 and c.change.field in ["damage","burn","radius"]: seen[c.change.field] = seed_value
		if seen.size()==3: break
	t.check(seen.size()==3,"all three independent edits reachable")
	for row in [["skip",43,[88,90,100,100]],["radius",43,[88,90,90,100]],["damage",47,[87,89,100,100]],["burn",55,[85,87,100,100]]]:
		var current = spell if row[0]=="skip" else _take(t,spell,{"field":row[0],"id":2},seen.get(row[0],0))
		if current==null: return
		var w := World.new()
		for n in 4: w.add(n+1,w.caster+Vector2(100,[0,50,60,68][n]))
		var rt := Runtime.new(current,w)
		var paid := []
		for tick in 80:
			rt.step(tick==0)
			for e in rt.events:
				if e.kind=="payment" and e.periodic and e.target==1: paid.append([tick,int(e.amount)])
		var hp := w.foes.values().map(func(f):return int(f.hp))
		t.check(current.data.bounds.power==row[1] and hp==row[2] and rt.fault=="","blast outcomes "+str([row,hp]))
		var dose := 3 if row[0]=="burn" else 2
		t.check(paid.size()==3 and paid[1][0]==paid[0][0]+12 and paid[2][0]==paid[0][0]+24 and paid.all(func(e):return e[1]==dose),
			"preserve entry schedule "+str(paid))
		rt.stop()

func run(t):
	_rounding(t)
	_ticks(t)
	_blast(t)
	return true
