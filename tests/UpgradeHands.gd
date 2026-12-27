extends RefCounted
## Card selection, issue ownership, repeat policy and atomic payment.
const A := preload("res://tests/ArenaCase.gd")
const F := A.F
const G := preload("res://tests/UpgradeGraph.gd")
const C := A.Compiler
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
const Book := preload("res://scripts/spells/Grimoire.gd")
const B := preload("res://scripts/spells/SpellBalancer.gd")
const CONTACT := {"id":2,"field":"contacts"}
const DAMAGE := {"id":1,"field":"damage"}
var bal := B.new()

func _begin(t,spell,limits: Array,amount: int) -> Book:
	var b := Book.new()
	b.reset(901,179)
	for i in amount: t.check(b.earn_level(2+i),"earned sequential level")
	b.enter(1)
	var report := bal.evaluate(spell).merged({"excluded":limits})
	var grant := b.issue(spell,3,report)
	if grant.is_empty() or not b.bind(grant.id,3,false):
		t.check(false,"base respects original limitations")
		return null
	return b

func _deal(t,b: Book) -> Array:
	var ctx := b.upgrade_context()
	var hand := Draft.generate(ctx,bal)
	var tried := bal.card_cache.size()
	t.check(hand==Draft.generate(ctx,bal) and bal.card_cache.size()==tried,"same credit reuses only immutable proofs")
	t.check(b.accept_choices(hand) and not b.accept_choices(hand),"one issue per credit")
	var items := []
	for item in b.choices:
		items.append(item.change)
		if item.change.id<0: continue
		var approved := C.compile(b.equipped.data.source,true,{},b.equipped.data.upgrades+[item.change])
		t.check(approved.has("spell") and bal.evaluate(approved.spell).ok and
			item.next==approved.spell.data.id and approved.bounds.power==item.cost and
			approved.bounds.budget==item.budget and item.role==C.Edits.binding(b.equipped.data,item.change),
			"actual admission, quote and causal role")
	return items

func _limits(t) -> void:
	var raw := F.definition([F.SHOT],[F.packet([F.damage(2)])],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply()],1,{"policy":"once"})])
	var spell = A.compile(raw).spell
	var open := _begin(t,spell,[],2)
	var locked := _begin(t,spell,["pierce"],2)
	if not open or not locked: return
	var row := {"change":CONTACT,"role":C.Edits.binding(spell.data,CONTACT)}
	var target := Draft._test(open.upgrade_context(),bal,row)
	t.check(not target.is_empty(),"a second paid contact is feasible without the request constraint")
	t.check(Draft._test(locked.upgrade_context(),bal,row).is_empty(),"cached positive may not override a prohibition")
	var first := _deal(t,locked)
	t.check(CONTACT not in first and locked.exclusions==["pierce"],"negative retained on first offer")
	t.check(locked.skip(2),"skip first")
	var next := _deal(t,locked)
	t.check(CONTACT not in next and not locked.skip(2),"negative retained for next credit")
	if not target.is_empty():
		# Same mechanical identity and level, but the other binding has a
		# different promise. Revalidation must still refuse that card.
		var context := open.upgrade_context()
		var packet := Draft._complete(context,[target],Draft.GENERAL)
		var wallet := {"materials":13}
		var original := open.identity()
		t.check(open.accept_choices(packet),"issue legal linked edit")
		var key: String = open.choices[0].id
		t.check(open.choose(key,wallet) and open.pending()==1 and open.identity()!=original and
			open.equipped.data.effective.rules[1].quota==2 and open.last_pick.change==CONTACT,
			"one atomic edit increases per-source and root capacity")
		t.check(not open.choose(key,wallet) and not locked.choose(key,wallet) and wallet.materials==13,"stale card cannot be spent again")
		var twin := _begin(t,spell,["pierce"],1)
		if twin:
			t.check(twin.accept_choices(packet) and not twin.choose(key,wallet) and twin.pending()==1
				and twin.identity()==original,"even a transplanted proposal cannot pierce")
	locked.reset(902,179)
	t.check(locked.exclusions.is_empty() and locked.last_pick.is_empty() and locked.pending()==0,"reset forgets previous run")

func _rotation(t) -> void:
	var spell = A.compile(G.burst()).spell
	var b := _begin(t,spell,[],3)
	if not b: return
	var h1 := _deal(t,b)
	var stale: String = b.choices[0].id
	t.check(b.skip(2),"first backlog item resolved")
	var h2 := _deal(t,b)
	t.check(h2.any(func(c):return c.id>=0 and not h1.has(c)) and not b.choose(stale,{}),"skip exposes another paid role")
	var index := h2.find_custom(func(c):return c.field in ["damage","burn","slow","radius","burst"])
	if index<0:
		t.check(false,"repeatable effect")
		return
	var pick: Dictionary = h2[index]
	var key: String = b.choices[index].id
	t.check(b.choose(key,{}) and b.pending()==1,"take a spell benefit")
	var h3 := _deal(t,b)
	var preview := C.evolve(b.equipped,{},pick)
	if preview.has("spell"):
		var pair := bal.comparison(b.equipped,preview.spell)
		if pair.ok and Draft.Proof.gain(b.equipped,preview.spell,pick,pair,bal):
			t.check(pick in h3,"affordable verified favorite remains available")
	t.check(b.skip(4) and b.pending()==0 and b.skipped==2 and b.upgrades==[pick],"one settlement per level")

func _bounds(t) -> void:
	var source: Dictionary = A.compile(F.definition([F.SHOT],[F.packet([F.damage(1)])],
		[F.cast([F.launch()]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])])).spell.data.source
	var all := []
	for i in 19:
		all.append(DAMAGE)
		var priced := C.compile(source,true,{},all)
		t.check(priced.has("spell") and priced.bounds.rate==14+mini(10,i+1) and
			priced.bounds.budget==(14+mini(10,i+1))*5 and priced.bounds.power==i+2,"earned rate plateau "+str(i+1))
	var current = C.compile(source,true,{},all).spell
	t.check(C.evolve(current,{},DAMAGE).get("code")=="UPGRADE_LIMIT","nineteen edits remain binding")
	var book := Book.new()
	book.reset(42,9)
	book.earn_level(2)
	book.enter(1)
	book.equipped = current
	book.keep()
	var pool := Draft._pool(book.upgrade_context(),RandomNumberGenerator.new())
	t.check(pool.is_empty(),"no twentieth proposal")
	var at_floor: Dictionary = source.duplicate(true)
	at_floor.cast.cooldown = 60
	t.check(C.compile(at_floor,true,{},[Draft.CLOCK]).get("code")=="COOLDOWN_FLOOR","one second minimum")
	var bounds := {"size":60}
	t.check(not C.Edits._step(bounds,"size",6,48) and bounds.size()==1 and bounds["size"]==60,"upper bound never shrinks")
	t.check(not C.Edits._step(bounds,"size",-6,72) and bounds["size"]==60,"lower bound never stretches")
	var blade = A.compile(G.orbit_charge()).spell
	var layout := Draft.Proof._layout(blade.data,{"id":1,"field":"sweep"},100)
	t.check(layout.foes.size()==3,"one extra flank, not one enemy per degree")

func run(t):
	_limits(t)
	_rotation(t)
	_bounds(t)
	return true
