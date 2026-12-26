extends RefCounted
const A := preload("res://tests/ArenaCase.gd")
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Branch := preload("res://tests/Choices.gd")
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const World := preload("res://scripts/spells/Battlefield.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Bullet := preload("res://scenes/EnemyBullet.tscn")
const Drop := preload("res://scenes/Drop.tscn")

static func part(action: Dictionary, extra := []) -> Dictionary:
	return V.piece("field","follow_owner",V.PASSIVE,{"options":[action]+extra,"aim":"radial","duration":"brief"})

static func shoot(a, amount: float) -> void:
	var b := Bullet.instantiate()
	a.main.player.get_parent().add_child(b)
	b.global_position = a.main.player.global_position+Vector2(30,0)
	b.setup(Vector2.LEFT,600,amount)

static func drop(a, x: int):
	var item := Drop.instantiate()
	item.position = a.origin+Vector2(x,0)
	a.main.player.get_parent().add_child(item)
	return item

func _bounds(t) -> void:
	var evade := X.compose(part({"kind":"evade","distance":120}))
	for count in [128,129,501]:
		var arena := World.new()
		arena.add(1,arena.caster+Vector2(50,0))
		for i in range(2,count+1): arena.add(i,arena.caster+Vector2(540,540))
		var move := Runtime.new(evade.review,arena)
		for i in 8: move.step(i==0)
		t.check(move.stats.casts==1 and is_equal_approx(move.stats.travel,120.0) and not move.stopped,
			"remote enemies never crowd out a real local threat "+str(count))
		move.stop()
	var crowded := World.new()
	for i in 129: crowded.add(i+1,crowded.caster+Vector2(40,0))
	var waiting := Runtime.new(evade.review,crowded)
	waiting.step(true)
	t.check(waiting.unavailable_reason=="crowd_limit" and waiting.ready_at==0 and waiting.stats.casts==0 and not waiting.stopped,
		"too many actual hazards explicitly blocks before launch")
	crowded.foes.erase(129)
	for i in 8: waiting.step(i==0)
	t.check(waiting.stats.casts==1 and is_equal_approx(waiting.stats.travel,120.0),"real hazard limit recovers")
	waiting.stop()
	waiting = Runtime.new(evade.review,World.new())
	waiting.step(true)
	t.check(waiting.unavailable_reason=="no_route" and waiting.stats.casts==0 and waiting.ready_at==0,"empty evade never spends a cooldown")
	waiting.stop()
	for distance in [60,90,120,150]:
		var plan := X.compose(part({"kind":"dash","distance":distance}))
		t.check(plan.ok and plan.review.data.cooldown*35>=distance*60,"bounded average travel "+str(distance))
		t.check("dash up to %d px"%distance in Lines.summary(plan.review.data),"details include actual dash distance")
	for option in [{"kind":"dash","distance":160},{"kind":"barrier","hp":13},
			{"kind":"exchange","reach":10000},{"kind":"restore","hp":10},
			{"kind":"retrieve","limit":4,"radius":240}]:
		t.check(not X.compose(part(option)).ok,"bounded option "+option.kind)
	for option in [{"kind":"dash","distance":120},{"kind":"barrier","hp":12},{"kind":"exchange","reach":180},{"kind":"restore","hp":6}]:
		var too_many := part(option)
		too_many.copies = 2
		t.check(not X.compose(too_many).ok,"copy count charges "+option.kind)
	var offer := X.compose(part({"kind":"restore","hp":6}))
	var w := World.new()
	w.hp = 12
	var rt := Runtime.new(offer.review,w)
	for i in offer.review.data.cooldown+2: rt.step(true)
	t.check(rt.stats.casts==2 and rt.stats.healing==8 and w.hp==20,"second root shares rolling recovery cap")
	rt.stop()
	var check := X.compose(part({"kind":"exchange","reach":180}))
	t.check("swap with a non-boss within 180 px" in Lines.summary(check.review.data),"swap details include exclusions")
	w = World.new()
	w.add(1,w.caster+Vector2(25,0),100,true)
	w.add(2,w.caster+Vector2(220,0),100)
	rt = Runtime.new(check.review,w)
	rt.step(true)
	t.check(rt.stats.swaps==0 and w.caster==World.ARENA.get_center(),"no exchange with boss or distant foe")
	rt.stop()
	var ward := X.compose(part({"kind":"barrier","hp":8}))
	t.check("absorb up to 8 damage" in Lines.summary(ward.review.data),"utility-only details have a result")
	w = World.new()
	rt = Runtime.new(ward.review,w)
	for i in 50: rt.step(i==0)
	t.check(rt.absorb(6.0)==6.0 and rt.stats.blocked==0,"unspent barrier expires")
	rt.stop()

func _refill(t) -> bool:
	var action := {"kind":"refill_barrier","hp":8,"radius":240,"limit":2}
	var form := part(action)
	form.duration = "medium"
	var plan := X.compose(form)
	if not plan.ok:
		t.check(false,"recharge plan "+str(plan.feedback))
		return false
	t.check(plan.review.data.bounds.barrier==16 and plan.review.data.bounds.retrievals==2 and
		not X.compose(form.merged({"copies":2},true)).ok,"pay for every possible refill before casting")
	for supply in [true,false]:
		var a := A.new(t)
		if not await a.begin("R03/ward-"+str(supply),X.request(form)): return false
		a.game.player_stats.dodge = 0
		var wallet: int = a.game.player_stats.materials
		var spare = drop(a,176) if supply else null
		await a.step()
		var ward: Dictionary = a.targets(1)[0]
		t.check(ward.barrier==8 and a.rt.stats.retrieved==0,"no collection while full")
		shoot(a,6)
		await a.step()
		t.check(ward.barrier==2 and a.rt.stats.blocked==6,"finite shield loses exactly what it absorbed")
		if supply: drop(a,4)
		await a.step()
		t.check(ward.barrier==(6 if supply else 2) and a.rt.stats.retrieved==0,"ordinary pickup can restore charge without another payment")
		for n in 12: await a.step()
		var records := a.events("refill")
		t.check(ward.barrier==(8 if supply else 2) and a.game.player_stats.materials==wallet+(2 if supply else 0) and
			a.rt.stats.retrieved==(1 if supply else 0) and a.rt.evidence.has("1.refill")==supply,"only actual pickups restore protection")
		if supply:
			t.check(records.size()==2 and records[0].serial!=records[1].serial and records[1].amount==2 and not spare.claim(),
				"two distinct receipts, no overfill or duplicate currency")
		shoot(a,8)
		await a.step()
		drop(a,182)
		for n in 12: await a.step()
		t.check(a.rt.stats.blocked==(14 if supply else 8) and (not supply or ward.barrier==0) and
			a.rt.stats.blocked<=a.rt.spell.bounds.barrier,"restored charge changes later incoming damage and expires at cap")
		await a.finish()
		await t.process_frame
	return true

func _drives(t) -> bool:
	for mode in ["glide","recoil","dash"]:
		var a := A.new(t)
		var p := V.piece("projectile","straight",V.touch(1,["damage"]),{"aim":"cursor","options":[{"kind":mode,"distance":120}]})
		var request := X.request(p)
		if mode!="dash": request.compact[0][1].signature = [{"part":1,"rule":mode}]
		if not await a.begin("drive/"+mode,request): return false
		var foe = a.unit(1,Vector2(140,0))
		for tick in 50:
			await a.step()
			if tick==6:
				var d: float = a.main.player.global_position.x-a.origin.x
				t.check(is_equal_approx(d,{"dash":120.0,"glide":15.0,"recoil":-120.0}[mode]),
					"motion sampled midway "+mode+" "+str(d))
		t.check(a.ticks(mode).size()==(48 if mode=="glide" else 6) and foe.hp<100 and
			a.rt.spell.bounds.travel==120 and is_equal_approx(a.rt.stats.travel,120.0) and
			a.rt.absorb(1.0)==1.0 and a.rt.evidence.has("1."+mode),
			"attack travels forward during paid displacement without immunity "+mode)
		await a.finish()
	return true

func _veil(t) -> bool:
	var utility := {"kind":"veil","ticks":36,"limit":2}
	var layer := V.piece("field","fixed",V.PASSIVE,{"aim":"radial","options":[utility]})
	var cost := X.compose(layer)
	if not cost.ok:
		t.check(false,"veil compile "+str(cost.feedback))
		return false
	t.check(cost.review.data.bounds.control==72 and cost.review.data.bounds.statuses==2 and
		not X.compose(V.piece("projectile","straight",V.PASSIVE,{"options":[utility]})).ok,
		"finite diversion paid at full hard-control cost")
	for leave in [true,false]:
		var a := A.new(t)
		if not await a.begin("visibility/leave-"+str(leave),X.request(layer)): return false
		var boss = a.unit(1,Vector2(55,0),200,true)
		var near = a.unit(2,Vector2(114,0))
		var next = a.unit(3,Vector2(162,0))
		var extra = a.unit(4,Vector2(228,0))
		for enemy in [near,next,extra]: enemy.speed = 60
		await a.step()
		t.check(a.events("hide").size()==2 and a.events("divert").is_empty() and boss.order=="" and
			extra.order=="" and a.main.player.sprite.self_modulate.a<0.5,"no credit for field creation or hiding alone")
		Input.action_press("move_up")
		for i in 10: await a.step()
		Input.action_release("move_up")
		t.check(a.events("divert").size()==2 and near.global_position.y==a.origin.y and
			extra.global_position.y<a.origin.y and a.rt.evidence.has("1.veil"),
			"two foes pursue the old location, an unselected foe still tracks the player")
		var hp: float = a.game.player_stats.hp
		a.place(3,a.main.player.global_position-a.origin+Vector2(12,0),false)
		next.damage = 3.0
		next.damage_timer = 0.49
		for mode in ["lure","","veil"]:
			next.apply_order(mode,Vector2.ZERO)
			t.check(is_equal_approx(next.damage_timer,0.49),"attack remains due across "+mode)
		near.damage_timer = 0.49
		near.apply_order("panic",Vector2.ZERO)
		near.apply_order("veil",Vector2.ZERO)
		t.check(near.damage_timer==0,"actual attack interruption restarts clock")
		await a.step()
		t.check(a.game.player_stats.hp<hp,"a misdirected foe can still deal contact damage")
		if leave: Input.action_press("move_up")
		for i in 27: await a.step()
		if leave: Input.action_release("move_up")
		t.check(not a.rt.world.concealed and a.main.player.sprite.self_modulate.a==1 and near.order=="" and
			a.events("release").size()==2 and (a.ticks("release")[0]<37)==leave and a.rt.stats.control<=72,
			"cover ends on leaving or timeout with original visibility and pursuit")
		await a.finish()
	return true

func run(t):
	if not await _veil(t): return false
	if not await _drives(t): return false
	if not await _refill(t): return false
	_bounds(t)
	var a := A.new(t)
	var ward := part({"kind":"barrier","hp":8},[X.cue("absorb","rays")])
	if not await a.begin("X07/barrier",X.request(ward)): return false
	var stats: Dictionary = a.game.player_stats
	stats.dodge = 0
	stats.armor = 2
	var start: float = stats.hp
	await a.step()
	shoot(a,7)
	await a.step()
	t.check(stats.hp==start and a.rt.stats.blocked==5 and a.rt._hurt<0,"shield pays post-armor loss before HP or hurt event")
	shoot(a,10)
	await a.step()
	t.check(stats.hp==start-5 and a.rt.stats.blocked==8 and a.ticks("absorb")==[1,2] and a.rt._hurt>0,
		"partial block lets remaining damage through")
	shoot(a,6)
	await a.step()
	t.check(stats.hp==start-9 and a.rt.stats.healing==0 and a.rt.stats.damage==0,"no invulnerability, healing or substitute damage")
	await a.finish()
	await t.process_frame
	var first := Branch.pulse(["damage"],[Branch.mode("manual")])
	var aid := part({"kind":"restore","hp":6})
	if not await a.begin("X08/restore",X.request(first,[V.child("on_cast",aid,"ellipse")])): return false
	a.unit(1,Vector2(35,0))
	stats = a.game.player_stats
	stats.hp = stats.max_hp-3.0
	a.press(KEY_E)
	await a.step()
	t.check(stats.hp==stats.max_hp and a.rt.stats.healing==3 and a.units[1].hp==100 and
		a.rt.spell.bounds.branch_power==[13,25] and a.rt.spell.bounds.power==25,"mode B restores only missing HP and pays worst branch")
	t.check("8 HP" in Lines.limits(a.rt.spell) and "successful return" not in Lines.limits(a.rt.spell),"healing condition is accurate")
	var summary := Lines.summary(a.rt.spell)
	t.check("Shared cooldown" in summary and "A · deal damage" in summary and "B · restore up to 6 HP" in summary,
		"details distinguish the two alternatives and shared cost")
	a.press(KEY_E)
	a.press()
	await a.step()
	t.check(a.rt.manual==1 and a.rt.stats.casts==1 and a.units[1].hp==100,"switching cannot spend the heal cooldown twice")
	await a.finish()
	await t.process_frame
	var dash := part({"kind":"dash","distance":120})
	var collision := V.child("on_blocked",Branch.pulse(["push"]))
	for blocked in [true,false]:
		if not await a.begin("X09/dash-"+str(blocked),X.request(dash,[collision])): return false
		a.origin = Vector2(1240,390) if blocked else Vector2(640,390)
		a.main.player.global_position = a.origin
		a.game.player_stats.dodge = 0.0
		a.unit(1,Vector2(0,36))
		start = a.game.player_stats.hp
		for j in 10:
			if j==1: shoot(a,5)
			await a.step()
		var distance := 32 if blocked else 120
		t.check(a.rt.stats.travel==distance and a.main.player.global_position==a.origin+Vector2.RIGHT*distance,
			"actual bounded player dash "+str(a.main.player.global_position))
		t.check(a.ticks("blocked").size()==int(blocked) and a.ticks("push").size()==int(blocked) and
			a.ticks("dash").size()==(2 if blocked else 6),"one real blocking event or full unobstructed path")
		t.check(a.game.player_stats.hp==start-5,"dash grants no bullet immunity")
		await a.finish()
		await t.process_frame
	if not await a.begin("X10/exchange",X.request(part({"kind":"exchange","reach":180}))): return false
	a.unit(1,Vector2(50,0),100,true)
	a.unit(2,Vector2(140,0))
	a.unit(3,Vector2(-160,0))
	await a.step()
	t.check(a.rt.stats.swaps==1 and a.main.player.global_position==a.origin+Vector2(140,0) and
		a.units[2].global_position==a.origin and a.units[2].previous==a.origin,"exchange two existing positions with no phantom path")
	t.check(a.units[1].global_position==a.origin+Vector2(50,0) and a.units[3].global_position==a.origin-Vector2(160,0) and
		a.rt.stats.damage==0,"nearest ordinary foe only, preserving HP and boss")
	await a.finish()
	await t.process_frame
	var collector := part({"kind":"retrieve","limit":2,"radius":240})
	collector.copies = 2
	if not await a.begin("X11/collect",X.request(collector)): return false
	var wallet: int = a.game.player_stats.materials
	var items := [drop(a,4),drop(a,165),drop(a,175),drop(a,200),drop(a,420)]
	var old: int = items[1].serial
	await a.step()
	var serials := a.events("retrieve").map(func(e):return e.serial)
	t.check(a.game.player_stats.materials==wallet+4 and a.rt.stats.retrieved==3 and
		serials.size()==3 and serials.has(old) and not serials.has(items[0].serial),"ordinary pickup and two overlapping collectors pay each crystal once")
	t.check(not items[1].claim() and a.rt.world.claim_material(old,a.origin,240).is_empty(),"cannot claim removed serial")
	drop(a,180)
	for tick in 13: await a.step()
	t.check(a.rt.stats.retrieved==4 and a.game.player_stats.materials==wallet+5 and
		a.game.material_positions.size()==1,"later sample retrieves one more, excludes distant crystal")
	await a.finish()
	a.main._on_wave_ended()
	t.check(a.game.material_drops.is_empty() and a.game.material_positions.is_empty() and
		a.main.player.defense==null and a.rt.stopped,"wave transition revokes owner effects and serials")
	a.main.shop.continue_btn.pressed.emit()
	return true
