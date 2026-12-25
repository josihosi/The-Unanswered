extends "res://tests/Audience.gd"
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const D := preload("res://scripts/prayer/DesignTools.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Proof := preload("res://scripts/spells/SpellEvidence.gd")

func _orders() -> void:
	var actor := F.ACTOR.merged({"life":30},true)
	for delay in [0,6,12]:
		var timed := F.definition([actor],[F.packet([F.damage(2)])],
			[F.cast([F.launch()]),F.rule(1,"timer",F.near(200),[F.apply()],1,{"at":24,"delay":delay})])
		var c := A.compile(timed)
		t.check(c.ok==(delay<=6),"delivery must fit the lifetime including delay")
		if not c.ok:
			t.check(c.feedback.code=="TIMER_LIFE","repair the timer before any trial")
			continue
		var w := World.new()
		w.add(1,w.caster+Vector2.RIGHT*40)
		var rt := Runtime.new(c.spell,w)
		for tick in 32: rt.step(tick==0)
		t.check(w.foes[1].hp==98 and rt.fault=="","last live tick is inclusive")
	var raw := F.definition([F.SHOT],[F.packet([{"kind":"streak","channel":1,"threshold":3}])],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()])],{"channels":[F.channel("streak",3,48,"victim")]})
	t.check(A.compile(raw).feedback.get("code")=="NO_PAYOFF","unconsumed state cannot be a weapon")
	var bank := F.definition([F.SHOT],[F.packet([F.damage(12)],{"leech":25,"bank":1})],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()])],
		{"channels":[F.channel("bank",40,60,"instance"),F.channel("bank",40,60,"instance")]})
	t.check(A.compile(bank).feedback.get("code")=="BANK_SETTLEMENT" and not Proof.features(bank).has("heal"),
		"an unpaid bank cannot certify healing")
	bank.bodies[0] = F.mobile(F.SHOT,60,{"kind":"return","age":18,"speed":600})
	bank.rules.append(F.rule(1,"return",F.SELF,[{"kind":"settle","channel":2}]))
	t.check(A.compile(bank).feedback.get("code")=="BANK_SETTLEMENT","wrong bank cannot settle a different balance")
	bank.rules.back().actions[0].channel = 1
	var world := World.new()
	world.hp = 80
	world.add(1,world.caster+Vector2.RIGHT*65)
	var returning := Runtime.new(A.compile(bank).spell,world)
	for i in 64: returning.step(i==0)
	t.check(world.hp==83 and returning.stats.healing==3 and returning.evidence.has("1.settle_1"),
		"one physical return of the funded bank paid three HP")

func _through() -> void:
	for exclusive in [true,false]:
		var intent := V.sketch()
		intent.essentials = ["pierce","damage"]
		var sk := D.edit(Compiler.blank(),{},0,"sketch",intent,{})
		var part := V.piece("projectile","straight",V.touch(3,["damage"]),
			{"options":[X.attach("victim_only" if exclusive else "victim")]})
		var c := D.edit(sk.draft,sk.plan,1,"compose",V.behavior(part),{})
		var offer := D.edit(c.draft,c.plan,2,"offer",V.offer(),{})
		var w := World.new()
		for i in 3: w.add(i+1,w.caster+Vector2.RIGHT*(35+50*i))
		var rt := Runtime.new(offer.spell,w)
		for tick in 35: rt.step(tick==0)
		t.check((offer.spell.data.style.fit=="approximate")==exclusive and
			rt.evidence.has("1.pierce")!=exclusive and rt.stats.hits==(1 if exclusive else 3),
			"distinct targets must be possible and observed on one shot "+str(exclusive))
		if not exclusive:
			w = World.new()
			w.add(1,w.caster+Vector2.RIGHT*35)
			rt = Runtime.new(offer.spell,w)
			for tick in 35: rt.step(tick==0)
			t.check(Proof.unobserved(c.draft,{"seen":{1:true},"evidence":rt.evidence}).has([1,"pierce"]),
				"capacity and a single foe cannot establish a second piercing hit")

func _entry() -> bool:
	await _new_visit(20)
	var broken := F.definition([F.SHOT],[F.packet([F.damage(2)])],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE,{"kind":"turn"}])])
	var calls := Scripted.precision(broken)
	calls.pop_back()
	calls.append(["ask",{"axis":"timing"}])
	speaker.script_calls = calls
	await _submit("Send it back after impact")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.offers.is_empty() and not book.equipped and
		speaker.rejected.back().code=="RETIRED_REFERENCE" and speaker.rejected.back().has("hint"),
		"invalid action sequence gets a repair before any card or payment")
	await _new_visit(16)
	var inert := F.definition([F.SHOT],[F.packet([F.damage(2)])],
		[F.cast([F.launch()]),F.rule(1,"spawn",F.SELF,[F.RETIRE]),F.rule(1,"contact",F.SUBJECT,[F.apply()])])
	speaker.script_calls = Scripted.precision(inert)+[["ask",{"axis":"target"}]]
	await _submit("Make a short ranged dart")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.offers.is_empty() and book.identity()=="" and
		speaker.rejected.back().code=="NO_PAYOFF","a disappearing dart is caught by precision preflight")
	var repaired := F.rule(1,"spawn",F.SELF,[{"kind":"role","ref":"source","value":1}])
	speaker.script_calls = [["replace_node",{"changes":[{"kind":"rule","id":2,"record":repaired}]}],["present",F.STYLE]]
	await _submit("The closest monster.")
	if not await _await_offer("repaired dart"): return false
	t.check(s.current_offer().report.damage>0 and s.bind(false) and s.skip(),"only the nonempty repair binds")
	shop.continue_btn.pressed.emit()
	await _frame()
	return game.game_state=="fight"

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	_orders()
	_through()
	return await _entry()
