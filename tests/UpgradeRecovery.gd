extends RefCounted
## A shorter automatic recovery interval must buy actual credit. Invoked
## casts and combined attacks still leave the timing decision to the player.
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Book := preload("res://scripts/spells/Grimoire.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const CLOCK := {"id":0,"field":"cadence"}

func _area(hp: int, action: String, gate: bool) -> Dictionary:
	var options := [{"kind":action,"hp":hp}]
	if gate: options.append({"kind":"only_if","on":"create","test":"half_hp"})
	return V.piece("field","follow_owner",V.PASSIVE,{"aim":"radial","options":options})

func _split(t,balance: Balance) -> void:
	# A partial launch at tick 531 can beat the old endpoint and still
	# leave the player short at the next real payment.
	for row in [[4,2,6,false],[2,4,6,false],[4,2,30,false],[2,2,6,true]]:
		var second := _area(row[1],"restore",false)
		second.options.append({"kind":"delay","ticks":row[2]})
		var plan := X.compose(_area(row[0],"restore",false),[V.child("on_cast",second)],[],"auto")
		t.check(plan.ok,"two automatic doses")
		if not plan.ok: continue
		var d: Dictionary = plan.draft.duplicate(true)
		d.cast.cooldown = 180
		var base := Compiler.compile(d)
		var edit := Compiler.compile(d,true,{},[CLOCK])
		t.check(base.has("spell") and edit.has("spell") and edit.spell.data.cooldown==177,"legal shorter interval")
		if not (base.has("spell") and edit.has("spell")): continue
		var pair := balance.comparison(base.spell,edit.spell)
		t.check(pair.ok and pair.result.has("cadence_check"),"observation of real credits")
		if not pair.ok or not pair.result.has("cadence_check"): continue
		var proof: Dictionary = pair.result.cadence_check
		t.check(proof.ticks>540+row[2] and proof.first_advance==177,"include trailing payment and early payment")
		if row[2]==6 and not row[3]:
			t.check(pair.base.sustained.paid==18 and pair.result.sustained.paid==20 and
				pair.result.sustained.area<pair.base.sustained.area and pair.result.healing>pair.base.healing and
				pair.result.recovery_time<pair.base.recovery_time,"both old totals hid a real loss")
		var deficit := -1 if row[3] else (180 if row[0]==4 else 180+int(row[2]))
		t.check(proof.first_deficit==deficit and Draft._useful(CLOCK,pair.base,pair.result)==row[3],
			"first shortfall decides the split dose "+str(row))
		t.check(pair.result.id=="" and not balance.evaluate(edit.spell).has("cadence_check"),
			"paired evidence is separate from ordinary approval")
		var book := Book.new()
		book.reset(1,6461)
		book.earn_level(2)
		book.enter(1)
		var offer := book.issue(base.spell,1,balance.evaluate(base.spell))
		t.check(not offer.is_empty() and book.bind(offer.id,1,false) and book.accept_choices(
			Draft.generate(book.upgrade_context(),balance)) and book.choices.size()==3 and
			book.choices.any(func(c):return c.change==CLOCK)==row[3],"actual earned cards "+str(row))

func _pattern(amounts: Array, delays: Array, duration := "brief") -> Dictionary:
	var sketch := V.sketch("auto")
	sketch.cadence = "3s"
	var parts := []
	for i in amounts.size():
		var piece := _area(amounts[i],"restore",false)
		piece.duration = duration
		if not i: piece.options.append({"kind":"choice","mode":"sequence"})
		if delays[i]: piece.options.append({"kind":"delay","ticks":delays[i]})
		parts.append(piece if not i else V.child("on_cast",piece))
	var drawing := X.D.edit(Compiler.blank(),{},0,"sketch",sketch,{})
	var result := X.D.edit(drawing.draft,drawing.plan,1,"compose",V.behavior(parts[0],parts.slice(1)),{})
	return result.review.data.source.duplicate(true) if result.ok else {}

func _rotations(t, balance: Balance) -> void:
	# Amounts, delays, duration, first tick short, second actual return.
	# The last two rotations include waits for a prior dose to expire.
	for row in [
		[[8,2,4,6],[6,12,0,6],"brief",726,1440],
		[[8,2,4,4],[0,6,12,0],"brief",720,1440],
		[[6,8,2,4],[6,6,12,0],"brief",186,1440],
		[[6,2,2,4],[0,6,12,0],"brief",720,1440],
		[[6,2,2,4],[0,6,12,0],"lasting",720,1440],
		[[6,2,4,2],[6,12,0,6],"brief",-1,1440],
		[[4,8,2,6],[0,60,12,0],"brief",768,1536],
		[[2,2,2,8],[0,12,18,36],"brief",-1,1512]]:
		var source := _pattern(row[0],row[1],row[2])
		var left := Compiler.compile(source)
		var right := Compiler.compile(source,true,{},[CLOCK])
		t.check(left.has("spell") and right.has("spell"),"affordable rotation "+str(row))
		if not (left.has("spell") and right.has("spell")): return
		var pair := balance.comparison(left.spell,right.spell)
		t.check(pair.ok and pair.result.has("cadence_check"),"paired rotation")
		if not pair.ok or not pair.result.has("cadence_check"): return
		var proof: Dictionary = pair.result.cadence_check
		t.check(proof.first_deficit==row[3] and proof.first_advance>=0,"rotation deficit "+str(row))
		t.check(proof.rotation.casts==9 and proof.rotation.returned==row[4] and
			proof.ticks==row[4]+left.bounds.last+181,"two actual returns, tail and credit expiry")
		t.check(pair.result.id=="" and not balance.evaluate(right.spell).has("cadence_check"),"proof stays separate")
		var book := Book.new()
		book.reset(1,6461)
		book.earn_level(2)
		book.enter(1)
		var offered := book.issue(left.spell,1,balance.evaluate(left.spell))
		t.check(not offered.is_empty() and book.bind(offered.id,1,false) and book.accept_choices(
			Draft.generate(book.upgrade_context(),balance)) and book.choices.size()==3 and
			book.choices.any(func(c):return c.change==CLOCK)==(row[3]<0),"useful clock or normal alternatives")

func _repeat(t, balance: Balance) -> void:
	# Two earlier deliveries. A third edit would lose six HP.
	var source := _pattern([2,2,2,8],[0,6,12,18])
	var book := Book.new()
	book.reset(1,6461)
	for level in [2,3,4]: book.earn_level(level)
	book.enter(1)
	var spell = Compiler.compile(source).spell
	var offered := book.issue(spell,1,balance.evaluate(spell))
	t.check(book.bind(offered.id,1,false),"bind rotation with three earned levels")
	for i in 3:
		var current := book.equipped
		var next := Compiler.compile(source,true,{},current.data.upgrades+[CLOCK])
		t.check(current.data.cooldown==[180,177,174][i] and next.has("spell"),"reprice current rotation")
		var choices := Draft.generate(book.upgrade_context(),balance)
		t.check(book.accept_choices(choices),"another earned hand")
		var clocks := book.choices.filter(func(card):return card.change==CLOCK)
		if i<2:
			t.check(clocks.size()==1 and book.choose(clocks[0].id,{}) and book.identity()==next.spell.data.id,
				"take earlier healing")
		else:
			var pair := balance.comparison(current,next.spell)
			t.check(pair.result.cadence_check.first_deficit==540 and clocks.is_empty() and
				book.skip(4) and book.identity()==current.data.id,"omit the adverse third clock")
		t.check(book.pending()==2-i and not book.accept_choices(choices),"one payment per credit")

func _limits(t) -> void:
	# Four alternatives, with a follow-up on every third cast. Slot one
	# gets the follow-up on cast nine, so the combined period is twelve.
	var d := _pattern([2,2,4,2],[0,6,0,18])
	d.cast.cooldown = 360
	d.rules[3].delay = 120
	d.bodies[3].life = 360
	var rule: Dictionary = d.rules[0].duplicate(true)
	rule.event = "spawn"
	rule.source = 1
	rule.condition = "every_third_cast"
	rule.delay = 6
	rule.actions[0].body = 5
	d.rules.append(rule)
	d.bodies.append(d.bodies[0].duplicate(true))
	var base := Compiler.compile(d)
	var edit := Compiler.compile(d,true,{},[CLOCK])
	t.check(base.has("spell") and edit.has("spell") and base.bounds.last==480,"maximum legal tail")
	if not (base.has("spell") and edit.has("spell")): return
	var balance := Balance.new()
	var proof := balance._cadence_check(base.spell,edit.spell,base.bounds.last)
	t.check(proof.rotation=={"period":12,"casts":25,"returned":8640,"limit":17161} and
		proof.ticks==9301 and proof.first_deficit<0,"bounded full ordinal cycle")
	balance.token.cancel()
	t.check(balance._cadence_check(base.spell,edit.spell,480).get("code")=="CANCELLED","cancel longer probe")
	d.rules[0].condition = "moving"
	base = Compiler.compile(d)
	edit = Compiler.compile(d,true,{},[CLOCK])
	t.check(base.has("spell") and edit.has("spell") and Balance.new()._cadence_check(
		base.spell,edit.spell,480).get("code")=="INCOMPLETE_CYCLE","a stalled gate proves no complete cycle")

func run(t):
	var balance := Balance.new()
	_split(t,balance)
	_rotations(t,balance)
	_repeat(t,balance)
	_limits(t)
	for row in [[4,true,true,216,168,false],[8,true,false,264,264,false],
			[4,true,false,244,248,true],[2,true,false,122,128,true],
			[4,false,true,334,302,false],[4,true,true,152,156,true,"invoke"]]:
		var parts := [V.child("on_cast",_area(4,"sanctuary",row[1]))] if row[2] else []
		var cast := "invoke" if row.size()==7 else "auto"
		var request := X.compose(_area(row[0],"restore",row[1]),parts,[],cast)
		t.check(request.ok,"usable healing graph")
		if not request.ok: return false
		var spell = request.review
		var priced := Compiler.compile(spell.data.source,true,{},[CLOCK])
		t.check(priced.has("spell") and priced.spell.data.cooldown<spell.data.cooldown,"affordable shorter clock")
		if not priced.has("spell"): return false
		var pair := balance.comparison(spell,priced.spell)
		t.check(pair.ok and pair.base.healing==row[3] and pair.result.healing==row[4],"real shared ledger and eligibility "+str(row))
		if not pair.ok: return false
		if cast=="invoke":
			t.check(not pair.base.has("sustained"),"respect manual timing")
		else:
			t.check("space casts" not in Lines.limits(priced.spell.data),"no manual instruction for automatic recovery")
			var old: Dictionary = pair.base.sustained
			var candidate: Dictionary = pair.result.sustained
			if row[2]: t.check(old.paid==24 and candidate.paid==20,"the staggered dose would lose credit")
			elif row[0]==8: t.check(old==candidate,"relaunch blocked until credit returns")
			elif row[0]==4: t.check(old.paid==24 and candidate.paid==24 and candidate.area>old.area,"same HP sooner")
			else: t.check(old.paid==12 and candidate.paid==14,"real additional payment")
		var book := Book.new()
		book.reset(17,6461)
		book.earn_level(2)
		book.enter(1)
		var issued := book.issue(spell,1,balance.evaluate(spell))
		t.check(not issued.is_empty() and book.bind(issued.id,1,false) and book.accept_choices(
			Draft.generate(book.upgrade_context(),balance)),"earned hand")
		var clocks := book.choices.filter(func(card):return card.change==CLOCK)
		t.check((clocks.size()==1)==row[5],"offer only a useful cadence "+str(row))
		if not clocks.is_empty():
			t.check(book.choose(clocks[0].id,{}) and book.identity()==priced.spell.data.id,"apply the authorized cadence")
		else:
			t.check(book.skip(2) and book.identity()==spell.data.id,"retain original healing")
	var other := V.piece("field","follow_owner",V.touch(1,["slow"]),{"aim":"radial"})
	var mixed := X.compose(other,[V.child("on_cast",_area(4,"restore",false)),V.child("on_cast",_area(4,"sanctuary",false))],[],"auto")
	t.check(mixed.ok and not Balance._only_automatic_healing(mixed.review.data),"do not suppress independent offense")
	return true
