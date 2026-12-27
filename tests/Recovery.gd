extends RefCounted
## Independent damage pressure in the comparison package drives whole
## waves. These smaller controls exercise exact ledger and input edges.
const Arena := preload("res://tests/ArenaCase.gd")
const C := preload("res://scripts/spells/SpellCompiler.gd")
const X := preload("res://tests/Expressions.gd")
const V := preload("res://tests/CompositionSamples.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Weave := preload("res://scripts/prayer/Weave.gd")
var t

func _field(hp: int, kind := "restore") -> Dictionary:
	return V.piece("field","follow_owner",V.PASSIVE,{"aim":"radial","options":[{"kind":kind,"hp":hp}]})

func _edges() -> void:
	for offset in [179,180,181]:
		var world := World.new()
		world.hp = 30
		world.stamp = 49
		var ally := {"gone":false,"hp":2.0,"def":{"vitality":12}}
		t.check(world.rolling_heal(40,ally)==4 and world.rolling_heal(80)==4,"same tick heals share credit")
		t.check(world.recovery_room(180)==8 and world.recovery_room()==0 and world.recovery.size()==2,"projections spend nothing")
		world.stamp += offset
		var expected := 0 if offset<180 else 6
		t.check(world.rolling_heal(80,ally)==expected and ally.hp==6+expected and world.hp==34,"helper "+str(offset))
		t.check(world.rolling_heal(80)==(2 if expected else 0),"only actual missing HP is charged")
		ally.gone = true
		world.stamp += 180
		t.check(world.rolling_heal(80,ally)==0 and world.rolling_heal(80)==8,"gone helper cannot divert recovery")

func _cadence() -> void:
	for row in [[2,90,12],[4,90,24],[6,108,22],[8,180,24]]:
		var plan := X.compose(_field(row[0]))
		t.check(plan.ok and plan.review.data.cooldown==row[1],"adaptive clock "+str(row))
		if not plan.ok: continue
		var field := World.new()
		field.hp = 20
		var rt := Runtime.new(plan.review,field)
		for tick in 540: rt.step(true)
		t.check(rt.stats.healing==row[2] and field.hp==20+row[2],"continuous injury "+str(row))
		rt.stop()
	var second := [V.child("on_cast",_field(4,"sanctuary"))]
	var pair := X.compose(_field(4),second)
	t.check(pair.ok and pair.review.data.cooldown==180 and pair.review.data.bounds.recovery.latest==12,"two staggered claims")
	var plan := X.compose(_field(8))
	var d: Dictionary = plan.draft.duplicate(true)
	d.cast.cooldown = 144
	var fixed := C.compile(d)
	t.check(fixed.has("spell") and fixed.spell.data.cooldown==144 and fixed.bounds.recovery.wait_ticks==180,"precision clock is explicit")
	var field := World.new()
	field.hp = 20
	var rt := Runtime.new(fixed.spell,field)
	for tick in 181:
		rt.step(true)
		if tick==179:
			t.check(rt.ready_at==144 and rt.stats.casts==1 and rt.unavailable_reason=="recovery_window","no empty-credit cast or extra cooldown")
	t.check(rt.stats.casts==2 and rt.stats.healing==16 and rt.last_launch.tick==180,"exact release")
	rt.stop()
	var slow := V.piece("field","follow_owner",V.touch(1,["slow"]),{"aim":"radial"})
	var mixed := X.compose(slow,[V.child("on_cast",_field(4)),second[0]])
	t.check(mixed.ok and mixed.review.data.cooldown==162 and not mixed.review.data.bounds.recovery.only and
		mixed.review.data.bounds.recovery.wait_ticks==180 and "space casts" in Lines.limits(mixed.review.data),"mixed spell advises without removing offense")
	if mixed.ok:
		var advice := Weave.compact("illustrate",mixed.feedback)
		t.check("180 ticks" in advice.get("recovery",""),"the compact wire keeps the mixed-action recovery advice")
		field = World.new()
		field.hp = 10
		field.add(1,field.caster+Vector2(20,0))
		rt = Runtime.new(mixed.review,field)
		var pulses := []
		for tick in 180:
			rt.step(true)
			for e in rt.events:
				if e.kind=="slow": pulses.append(tick)
		t.check(pulses==[1,163] and rt.stats.healing==8 and rt.stats.casts==2,"second attack delivered with empty healing credit")
		rt.stop()
	# Credit need only be available on the scheduled payment, not at launch.
	field = World.new()
	field.hp = 20
	field.recovery.append({"time":-167,"amount":8})
	rt = Runtime.new(X.compose(_field(4,"sanctuary")).review,field)
	for tick in 13: rt.step(tick==0)
	t.check(rt.stats.casts==1 and rt.stats.healing==4,"stationary claim at tick 12 uses restored credit")
	rt.stop()

func _low_health() -> void:
	var first := _field(4)
	var later := _field(4,"sanctuary")
	for p in [first,later]: p.options.append({"kind":"only_if","on":"create","test":"half_hp"})
	var pair := [V.child("on_cast",later)]
	var auto := X.compose(first,pair,[],"auto")
	t.check(auto.ok and auto.review.data.cooldown==180,"one low-health gate, complete automatic cadence")
	if not auto.ok: return
	for child in [pair,[V.child("on_cast",first)],[V.child("on_spawn",_field(4))]]:
		var plan := X.compose(first,child,[],"auto")
		t.check(plan.ok and plan.review.data.cooldown==180,"common eligibility can include an unconditional child")
		if not plan.ok: continue
		var w := World.new()
		w.hp = 20
		var rt := Runtime.new(plan.review,w)
		var casts := []
		for tick in 540:
			rt.step()
			for e in rt.events:
				if e.kind=="cast": casts.append(tick)
			if tick in [179,180,181]:
				var expected := 8 if tick==179 else (12 if child==pair else 16)
				t.check(rt.stats.healing==expected,"payment boundary "+str(tick))
		t.check(rt.fault=="" and casts==[0,180,360] and rt.stats.healing==24 and w.hp==44,"sustainable low-health payments "+str(casts))
		rt.stop()
	for trigger in ["invoke","hurt"]:
		var prompted := X.compose(first,pair,[],trigger)
		t.check(prompted.ok and prompted.review.data.cooldown==150,"preserve requested control "+trigger)
	var explicit: Dictionary = auto.draft.duplicate(true)
	explicit.cast.cooldown = 150
	var fixed := C.compile(explicit)
	t.check(fixed.has("spell") and fixed.spell.data.cooldown==150,"preserve precise automatic clock")
	var ungated := X.compose(first,[V.child("on_cast",_field(4,"sanctuary"))],[],"auto")
	t.check(ungated.ok and ungated.review.data.cooldown==150,"an unconditional opportunity has a different clock")
	var other := _field(4,"sanctuary")
	other.options.append({"kind":"only_if","on":"create","test":"injured"})
	var distinct := X.compose(first,[V.child("on_cast",other)],[],"auto")
	t.check(distinct.ok and distinct.review.data.cooldown==150,"injured and low health can open independently")
	var attack := V.piece("field","follow_owner",V.touch(1,["slow"]),{"aim":"radial"})
	var mixed := X.compose(first,pair+[V.child("on_cast",attack)],[],"auto")
	t.check(mixed.ok and mixed.review.data.cooldown<180 and not mixed.review.data.bounds.recovery.only,"do not delay a mixed attack")
	var small := _field(2)
	small.options.append({"kind":"only_if","on":"create","test":"half_hp"})
	var quick := X.compose(small,[V.child("on_cast",small)],[],"auto")
	t.check(quick.ok and quick.review.data.cooldown==90,"no unnecessary wait when the original cadence already pays")
	# Eligibility is checked at launch. Leave a brief opportunity at the
	# exact boundary, then interrupt automatic recovery until a new wound.
	var field := World.new()
	var rt := Runtime.new(auto.review,field)
	var markers := []
	for tick in 400:
		if tick==6 or tick==216: field.hp = 50
		if tick==7: field.hp = 90
		rt.step()
		for e in rt.events:
			if e.kind=="cast": markers.append(tick)
	t.check(rt.fault=="" and markers==[6,216],"interrupted eligibility "+str(markers))
	rt.stop()
	field = World.new()
	field.hp = 25
	field.recovery.append({"time":-30,"amount":7.5})
	rt = Runtime.new(auto.review,field)
	rt.step()
	t.check(rt.stats.casts==1 and rt.stats.healing==0.5 and field.hp==25.5,"spend fractional emergency credit right away")
	rt.stop()

func _eligible_claims() -> void:
	for trigger in ["auto","invoke"]:
		var instant := _field(4)
		var halo := _field(4,"sanctuary")
		for p in [instant,halo]: p.options.append({"kind":"only_if","test":"injured","on":"create"})
		var pair := X.compose(instant,[V.child("on_cast",halo)],[],trigger)
		var chain := X.compose(instant,[V.child("on_spawn",_field(4))],[],trigger)
		for plan in [pair,chain]:
			t.check(plan.ok and plan.review.data.cooldown==180,"adaptive guard and spawn "+trigger)
			if not plan.ok: continue
			var w := World.new()
			w.hp = 12
			var rt := Runtime.new(plan.review,w)
			for tick in 540: rt.step(trigger=="invoke")
			t.check(rt.stats.casts==3 and rt.stats.healing==24 and rt.fault=="","three complete recoveries "+trigger)
			rt.stop()
	# A future opportunity on a currently ineligible cast rule cannot
	# justify an empty earlier cast. An actual other actor can.
	var gated := _field(4,"sanctuary")
	gated.options.append({"kind":"only_if","test":"half_hp","on":"create"})
	var holder := X.compose(_field(4),[V.child("on_cast",gated)])
	t.check(holder.ok,"independently gated opportunities")
	if holder.ok:
		for health in [25,75]:
			var w := World.new()
			w.hp = health
			w.recovery.append({"time":-167,"amount":8})
			var rt := Runtime.new(holder.review,w)
			rt.step(true)
			t.check(rt.stats.casts==int(health==25),"only an eligible delayed dose can spend returning credit")
			for tick in 12: rt.step(health==75)
			t.check(w.hp==health+4 and rt.stats.casts==1,"credit boundary checked at payment")
			rt.stop()
	# Re-check the gate at release, including if the target has recovered
	# during the wait. The manual trigger remains under player control.
	var one := _field(8)
	one.options.append({"kind":"only_if","test":"injured","on":"create"})
	var guarded := X.compose(one)
	var field := World.new()
	field.hp = 20
	field.recovery.append({"time":-178,"amount":8})
	var rt := Runtime.new(guarded.review,field)
	rt.step(true)
	t.check(rt.stats.casts==0 and rt.unavailable_reason=="recovery_window","guarded 179 defers")
	field.hp = field.max_hp
	rt.step(true)
	t.check(rt.stats.casts==0 and rt.ready_at==0,"became ineligible while waiting")
	field.hp -= 4
	rt.step(false)
	t.check(rt.stats.casts==0,"no synthetic input")
	rt.step(true)
	t.check(rt.stats.casts==1 and rt.stats.healing==4,"new injury permits real payment")
	rt.stop()
	var primary := _field(4)
	primary.options.append({"kind":"choice","mode":"manual"})
	var attack := V.piece("field","follow_owner",V.touch(1,["damage"]),{"aim":"radial"})
	var both := X.compose(primary,[V.child("on_cast",attack)])
	t.check(both.ok,"separate recipient ledgers on manual choices")
	if both.ok:
		field = World.new()
		field.hp = 20
		field.add(1,field.caster+Vector2(20,0))
		field.recovery.append({"time":0,"amount":8})
		rt = Runtime.new(both.review,field)
		rt.step(true)
		t.check(rt.stats.casts==0 and rt.switch_mode(),"no mandatory empty healing branch")
		rt.step(true)
		rt.step()
		t.check(rt.stats.casts==1 and rt.stats.damage>0 and rt.stats.healing==0,"offense remains available")
		rt.stop()

func _next_wave() -> bool:
	var a := Arena.new(t)
	if not await a.begin("shared-recovery",X.request(_field(8))): return false
	var game = t.game
	var main = t.main
	game.player_stats.hp = 30
	a.rt.invoke()
	a.wm._physics_process(1.0/60)
	t.check(game.player_stats.hp==38 and game.recovery.size()==1,"first payment on real bridge")
	var first: int = game.active_tick
	main._on_wave_ended()
	main.shop.continue_btn.pressed.emit()
	if game.game_state!="fight" or a.wm.magic==null: return false
	a.wm.deadlines.clear()
	game.player_stats.hp = 30
	for tick in 180:
		a.wm.magic.invoke()
		a.wm._physics_process(1.0/60)
		if tick==178:
			t.check(game.active_tick-first==179 and a.wm.magic.stats.casts==0 and game.player_stats.hp==30,"new wave keeps payment history")
	t.check(a.wm.magic.stats.casts==1 and game.player_stats.hp==38 and game.active_tick-first==180,"world clock restores across visit")
	main._leave_fight("gameover")
	main.start_game()
	t.check(game.recovery.is_empty() and game.active_tick==0,"new run resets credit")
	main._leave_fight("gameover")
	return true

func run(runner):
	t = runner
	_edges()
	_cadence()
	_low_health()
	_eligible_claims()
	return await _next_wave()
