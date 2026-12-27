extends RefCounted
## Compare the complete report and every private receipt with an exhaustive
## run. Two fixed spawn maps may share work, never a random or manual arm.
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const Parts := preload("res://tests/Choices.gd")
const Compose := preload("res://tests/Expressions.gd")
const Actions := preload("res://tests/ActionFlow.gd")
const Clock := preload("res://tests/UpgradeClock.gd")
const Branch := preload("res://tests/UpgradeOrdinals.gd")
const X := preload("res://scripts/spells/SpellCompiler.gd")
const Trace := preload("res://scripts/spells/UpgradeTrace.gd")

class Counter extends "res://scripts/spells/SpellBalancer.gd":
	var separate := false
	var spells := []
	var guns := 0
	func _same_trial(layout: String, spell: Compiler.Compiled) -> bool:
		return not separate and super._same_trial(layout,spell)
	func _trial(layout: String, seed_value: int, spell: Compiler.Compiled, extra: bool, horizon: int, setting := "", receipts: Runtime.Payments = null) -> Dictionary:
		if spell: spells.append([layout,seed_value])
		else: guns += 1
		return super._trial(layout,seed_value,spell,extra,horizon,setting,receipts)

func _observed(t,spell,share: bool,label: String) -> void:
	var old := Counter.new()
	old.separate = true
	var fast := Counter.new()
	var a := old.evaluate(spell)
	var b := fast.evaluate(spell)
	var all := old.spells.filter(func(row):return not share or row[0] not in ["boss","wounded"] or row[1]==old.SEEDS[0])
	t.check(a.ok and a.samples==12 and old.spells.size()==12 and old.guns==24,"all control battles "+label)
	t.check(all==fast.spells and fast.guns==20 and fast.token.completed()==12,"identical inputs only "+label)
	t.check(var_to_bytes(a)==var_to_bytes(b) and var_to_bytes(old._receipts)==var_to_bytes(fast._receipts),
		"exact layout, score, identity, events and receipts "+label)
	var n := fast.spells.size()
	t.check(fast.evaluate(spell)==b and fast.spells.size()==n,"immutable reuse "+label)

func _sample(trace) -> void:
	trace.begin(false)
	for n in range(3):
		var root := {"id":10+n,"cast_ordinal":n,"slot":1}
		var event := {"type":1,"source":20+n,"ordinal":2,"signal_rule":4,"signal_depth":2}
		var chain: Dictionary = trace.delivery(root,event,7,9,-2,true)
		trace.paid(9,chain,2,"push",2,1.0/3.0)
		trace.paid(10,chain,2,"push",2,0.011)
		trace.paid(12,chain,2,"burn",2,3.0)
		trace.created({"root":root.id,"type":3,"id":30+n},{"cause_chain":chain})
		trace.transfer(30+n,30+n)

func run(t):
	# Cross a two-digit sample ID. Keep both signal keys and integer
	# transfers separate from fractional ordered payment accumulation.
	var a := Trace.new()
	var b := Trace.new()
	for i in 10: _sample(a)
	for i in 8: _sample(b)
	b.remember_next = true
	_sample(b)
	b.repeat_sample()
	t.check(var_to_bytes(a.totals)==var_to_bytes(b.totals) and a.totals.transfers[3]==60,"exact additive and first-event replay")
	t.check(not b.remember_next and b._additions.is_empty() and b._moments.is_empty(),"sample buffers released")
	_observed(t,A.compile(Clock.relay(22)).spell,true,"delayed receiver")
	var maker := Branch.new()
	for mode in ["sequence","manual","seeded"]:
		var test := X.compile(maker._example(30,true,false,mode))
		_observed(t,test.spell,mode=="sequence",mode)
	var toss := Actions.build(Actions.sketch(Actions.act("area","stay_here",["fling_randomly"])),"wide")
	var field := V.piece("field","fixed",V.touch(4,["slow"],"frost","repeat"),{"aim":"radial","options":[Parts.guard("ordinary","hit")]})
	var push := Parts.pulse(["push"],[{"kind":"delay","ticks":6}])
	var hit := Compose.compose(field,[V.child("sometimes_on_hit",push)])
	for pair in [[toss,"scatter"],[hit,"roll on hit"]]:
		t.check(pair[0].ok,"admitted "+pair[1])
		if pair[0].ok: _observed(t,pair[0].review,false,pair[1])
	return true
