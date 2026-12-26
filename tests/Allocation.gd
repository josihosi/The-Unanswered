extends "res://tests/Audience.gd"
## Resolve complete proposals through the player UI as well as the exact
## integer allocator. Only the model's transport is scripted.
const V := preload("res://tests/Weaving.gd")
const Edit := preload("res://tests/Edits.gd")
const Design := preload("res://scripts/prayer/DesignTools.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	_packets()
	for volley in [false,true]:
		if not await _complete(volley): return false
	return true

func _packets() -> void:
	var packets := [F.packet([F.damage(8)])]
	var rules := [F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()])]
	for i in range(2,11):
		packets.append(F.packet([F.damage(8)]))
		rules.append(F.rule(-1,"hit",F.SUBJECT,[F.apply(i)],1,{"delay":i*2}))
	for cd in [60,90,120,180,240,300,360]:
		var d := Compiler.blank().merged(F.definition([F.SHOT],packets,rules,{"cooldown":cd}),true).merged({"style":F.STYLE},true).duplicate(true)
		var wanted: int = mini(80,floori(14*cd/60.0))
		var before := d.duplicate(true)
		var suggestion := Compiler.fit(d,{})
		t.check(suggestion==Compiler.fit(d,{}) and before==d,"reproducible proposal without mutation")
		if wanted<80:
			t.check(not suggestion.is_empty(),"fit every non-zero payment")
			if suggestion.is_empty(): continue
			Compiler.Allocation.apply(d,suggestion)
		var built := Compiler.compile(d)
		t.check(built.has("spell") and built.bounds.power==wanted and before.rules==d.rules and before.cast==d.cast,"unmodified ten-payment topology")
		if not built.has("spell"): continue
		var w := World.new()
		w.add(1,w.caster+Vector2(60,0),1000,true)
		var rt := Runtime.new(built.spell,w)
		var amounts := []
		for tick in built.bounds.last+2:
			rt.step(tick==0)
			for event in rt.events:
				if event.kind=="payment":
					amounts.append(event.amount)
					t.check(event.target==1,"ten installments retain their target")
		t.check(amounts.size()==10 and amounts.min()>0 and amounts.max()-amounts.min()<=1 and
			1000-w.foes[1].hp==wanted and rt.fault=="","integer remainders "+str([cd,amounts]))
		rt.stop()

func _complete(volley: bool) -> bool:
	var first := ["damage","slow","absorb_hits"] if volley else ["slow","repel_from_hero","absorb_hits"]
	var left := ["damage","set_alight"] if volley else ["set_alight","stun_on_contact"]
	var right := ["damage","stun_on_contact"] if volley else ["enemies_flee_hero","pull_toward_object"]
	var score := V.idea(V.part("disk","on_hero",first),[
		V.after("independent_cast",V.part("disk","on_hero",["damage","poison","heal_hero_at_birth"])),
		V.after("independent_cast",V.part("shot","left",left)),
		V.after("independent_cast",V.part("shot","right",right))])
	var blocked := V.W.start(score,"Pair",Compiler.blank(),{"avoid":["damage"]},0,{})
	t.check(not blocked.ok and blocked.feedback.code=="FORBIDDEN_EFFECT","integer fitting preserves an explicit prohibition "+str(blocked.feedback.get("code","accepted")))
	var quote := V.W.start(score,"Pair",Compiler.blank(),{},0,{})
	t.check(quote.ok and quote.plan.assigned==[1,2,3,4] and quote.feedback.counteroffer.reason=="INTEGER_FIT","all four assignments priced before compaction")
	if not quote.ok or not quote.plan.has("price_options"): return false
	var menu: Dictionary = quote.plan.price_options.quick
	if not volley: t.check(menu.changes==[[2,"damage",12,10]] and menu.support.is_empty(),"change just two HP")
	var priced := V.W.illustrate(V.art(4,"quick",quote.plan.handle),quote.plan,quote.draft,1,{})
	t.check(priced.ok,"illustrate the priced proposal for follow-up")
	if not priced.ok: return false
	var id: int = priced.plan.handle
	var recolor := Edit.adjust(id,[Edit.set_field(1,"palette","ash")])
	for task in [["adjust_cast",{"proposal":id,"trigger":"auto","cadence":"adaptive"}],recolor]:
		var follow := Design.edit(priced.draft,priced.plan,2,task[0],task[1],{})
		t.check(follow.ok and follow.feedback.reduction==menu and follow.draft.payloads==priced.draft.payloads and
			follow.draft.rules==priced.draft.rules,"narrow edit keeps every previously approved amount "+task[0])
	var rejected := Design.edit(priced.draft,priced.plan,2,"adjust_cast",{"proposal":id,"trigger":"invoke","cadence":"4s"},{})
	t.check(not rejected.ok and rejected.feedback.code=="PRICE_CHANGED" and priced.plan.reduction==menu,
		"timing alone cannot purchase a faster spell by silently reducing the existing budget")
	await _new_visit(8)
	speaker.script_calls = V.calls(score,"quick",["met","reduced","met","met"])
	await _submit("Two auras for slowing and healing. Two shots with different effects in opposite directions.")
	if not await _await_offer("full strength allocation"): return false
	var card: Dictionary = s.current_offer()
	var spell: Dictionary = card.spell.data
	t.check(speaker.handled and speaker.requests==3 and card.quote.power==84 and spell.cooldown==360 and
		card.report.reduction.changes==menu.changes and "scale" in spell.style.omissions and
		"→" in Lines.caution(card.report,true),"offered strengths match the priced selection")
	t.check(spell.effective.bodies.size()==4 and spell.effective.payloads.size()==4 and
		spell.effective.rules.filter(func(r):return r.source==0 and r.event=="cast").size()==4,
		"four simultaneous actors survive the player route")
	surface.find_child("Bind",true,false).pressed.emit()
	await _frame()
	t.check(book.settled and book.identity()==spell.id,"bound proposal retains its proof")
	var w := World.new()
	w.hp = 55
	w.add(1,w.caster+Vector2(48,0),1200)
	w.add(2,w.caster+Vector2(-120,0),1200)
	var rt := Runtime.new(book.equipped,w)
	var hits := {}
	for tick in spell.bounds.last+2:
		rt.step(tick==0)
		if tick==8: w.hp -= rt.absorb(8.0)
		for e in rt.events:
			if e.kind=="hit": hits[e.payload] = e.target
	t.check(hits=={1:1,2:1,3:2,4:1} and rt.stats.blocked==8 and rt.stats.healing==4 and
		# The volley stuns the slowed target for 12 of its 24 ticks.
		rt.stats.slow==(300 if volley else 600) and rt.stats.control==(12 if volley else 48) and rt.stats.damage==(44 if volley else 24) and
		rt.stats.displacement==(0 if volley else 40) and rt.fault=="","all effects paid "+str([hits,rt.stats]))
	print("ALLOCATION power=",card.quote.power," hits=",hits," HP=",rt.stats.damage," amounts=",menu)
	rt.stop()
	return true
