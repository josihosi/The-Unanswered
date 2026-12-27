extends RefCounted
## Same scheduled effect, same cast and distinct real payees. Counts are
## independent of serial numbers, the amount paid and the status tick rate.
const F := preload("res://tests/Fixtures.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const T := preload("res://scripts/spells/UpgradeTrace.gd")
const B := preload("res://scripts/spells/SpellBalancer.gd")
const P := preload("res://scripts/spells/UpgradeProof.gd")
const R := preload("res://scripts/spells/SpellRuntime.gd")
var balance := B.new()

# Feed the normal observer positive and zero settlements. Repeated payments
# to an old recipient must never fill the place of a different recipient.
func _settle(rows: Array) -> Dictionary:
	var trace := T.new()
	trace.begin()
	for row in rows:
		var root := {"id":10+row[0],"cast_ordinal":row[0],"slot":1}
		var event := {"type":1,"source":11+row[0],"ordinal":row[1]}
		var cause := trace.delivery(root,event,4,20,0,true)
		for id in row[3]:
			trace.paid(32,cause,row[2],"burn",absi(id),3.0 if id>0 else 0.0)
	return trace.totals

func _scopes(t) -> void:
	var original := _settle([[0,1,1,[1,2]],[0,2,1,[2]],[1,1,1,[2]],[0,1,2,[2]]])
	var moved := _settle([[0,1,1,[7,8]],[0,2,1,[4]],[1,1,1,[3]],[0,1,2,[5]]])
	t.check(T.preserves_firings(original,moved),"payment capacity follows moving victims without pinning serials")
	for extra in [[0,1,1,[1,1,-2]],[0,2,1,[3]],[1,1,1,[3]],[0,1,2,[3]]]:
		var reduced := _settle([[0,1,1,[1]],[0,2,1,[2]],[1,1,1,[2]],[0,1,2,[2]],extra])
		t.check(original.firings==reduced.firings and T.preserved(original,reduced,false),"same paid operations and clock paths")
		t.check(not T.preserves_firings(original,reduced),"no substitution across installments, ordinals, casts or payloads "+str(extra))

# A point tags some enemies now and more later. One variant checks the
# tag on a delayed listener after an unconditional parent. Ties are ordered
# by the graph, so a gate placed just after the attack must miss it.
func _build(n: int, armed: int, reverse: bool, child: bool, radius: int, condition: String) -> Dictionary:
	var tag := {"kind":"mark","amount":1,"channel":1}
	var gate := [{"kind":"mark","channel":1,"min":1}]
	var packets := [F.packet([tag]),F.packet([F.damage(1)])]
	var release := F.rule(1,"timer",F.near(radius,n),[F.apply()],n,F.repeat_at(armed))
	var strikes := F.rule(1,"timer",F.near(radius,n),[F.apply(2)],2*n,F.repeat_at(9,2,20))
	if not child: strikes.tests = gate
	if condition!="": strikes.condition = condition
	var rules := [F.cast([F.launch()]),F.rule(1,"timer",F.near(radius,n-1),[F.apply()],n-1,F.repeat_at(4))]
	rules.append_array([strikes,release] if reverse else [release,strikes])
	if child:
		packets.append(F.packet([F.damage(1)]))
		rules.append(F.rule(-2,"hit",F.SUBJECT,[F.apply(3,"impact")],2*n,{"delay":5,"each":2*n,"tests":gate}))
	var src := F.definition([{"kind":"point","life":45,"art":1}],packets,rules,
		{"cooldown":300,"channels":[F.channel("mark",1,48,"victim")]})
	return C.blank().merged(src,true).merged({"style":F.STYLE},true)

func _paid(t,spell,n: int,radius: int,casts: int) -> Array:
	var w := R.World.new()
	for i in n:
		w.add(i+1,w.caster+Vector2.from_angle(i*TAU/n)*(radius*0.65),1000)
	var rt := R.new(spell,w)
	var paid := [0,0]
	for tick in spell.data.bounds.last+2+spell.data.cooldown*(casts-1):
		rt.step(tick%spell.data.cooldown==0 and rt.stats.casts<casts)
		for e in rt.events:
			if e.kind=="payment": paid[e.payload-2] += int(e.amount)
	t.check(rt.stats.casts==casts and rt.fault=="" and rt.roots.is_empty() and rt.statuses.is_empty(),"all actions drained")
	rt.stop()
	return paid

func _contrast(t,n: int,when: int,reverse := false,child := false,radius := 210,periodic := false) -> void:
	var label := str([n,when,reverse,child,radius,periodic])
	var spell := C.compile(_build(n,when,reverse,child,radius,"every_second_cast" if periodic else ""))
	var change := {"field":"gap","id":3 if reverse else 4}
	if not spell.has("spell"):
		t.check(false,"original "+label+" "+str(spell))
		return
	var edit := C.evolve(spell.spell,{},change)
	if not edit.has("spell"):
		t.check(false,"changed "+label+" "+str(edit))
		return
	var before := _paid(t,spell.spell,n,radius,2 if periodic else 1)
	var after := _paid(t,edit.spell,n,radius,2 if periodic else 1)
	# A delayed hit listener is queued after all same-tick timers. A direct
	# gated attack sees only the marks already dispatched in graph order.
	var keeps := when<23 or (when==23 and (child or not reverse))
	var receipts := 2*n-1
	t.check(before==([2*n,receipts] if child else [receipts,0]),"authored group payment "+label+" "+str(before))
	receipts -= int(not keeps)
	t.check(after==([2*n,receipts] if child else [receipts,0]),"actual group payment "+label+" "+str(after))
	t.check(P._keeps_schedule(spell.spell,edit.spell,change,balance)==keeps,"protect group without rejecting useful timing "+label)

func run(t):
	_scopes(t)
	for age in [22,23,24]:
		for count in [2,4,5,8]: _contrast(t,count,age)
		_contrast(t,3,age,false,true)
		_contrast(t,5,age,false,false,72)
		_contrast(t,4,age,false,false,210,true)
	_contrast(t,3,23,true)
	_contrast(t,4,23,true,true)
	return true
