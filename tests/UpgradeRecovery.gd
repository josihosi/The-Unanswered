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

func run(t):
	var balance := Balance.new()
	_split(t,balance)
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
