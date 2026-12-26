extends "res://tests/Audience.gd"
const V := preload("res://tests/CompositionSamples.gd")
const X := preload("res://tests/Expressions.gd")
const Branch := preload("res://tests/Choices.gd")
const Contract := preload("res://scripts/spells/SpellContract.gd")
const Room := preload("res://scripts/prayer/SpellTrial.gd")

func _run_stamp() -> String:
	return Contract.fingerprint([game.player_stats,game.player_weapons,game.wave,game.wave_id,book.visit,
		book.revision,book.identity(),book.history,book.design,book.choices,book.chosen,book.settled,book.upgrades,
		book.last_wave,shop._weapon_offers,s.revision,s.selected,s.current_offer().id,speaker.requests])

func _enter() -> bool:
	var open = surface.find_child("TrySpell",true,false)
	if not open: return false
	open.grab_focus()
	await _key(KEY_ENTER)
	return shop.trial!=null

func _practice() -> bool:
	await _new_visit(10)
	var main_mode := V.piece("projectile","straight",V.touch(2,["damage"]),
		{"aim":"nearest","options":[Branch.mode("manual")]})
	var guard := V.piece("field","follow_owner",V.PASSIVE,{"aim":"radial","duration":"lasting",
		"options":[{"kind":"barrier","hp":8}]})
	speaker.script_calls = V.steps(V.sketch(),V.behavior(main_mode,[V.child("on_cast",guard,"arc")]))
	await _submit("Two modes. Shoot or shield.")
	if not await _await_offer("trial offer"): return false
	_field("a change I haven't sent")
	var saved := _run_stamp()
	shop._try_spell("stale")
	t.check(shop.trial==null,"stale try ignored")
	if not await _enter(): return false
	var room: Room = shop.trial
	room.set_physics_process(false)
	t.check(not shop.get_node("Panel").visible and not shop.deity.visible and room.runtime.spell.id==s.current_offer().spell.data.id,
		"practice fight uses the actual compiled offer")
	await _key(KEY_Q)
	for i in 50: room.advance_tick(Vector2.ZERO,Vector2.RIGHT)
	t.check(room.runtime.stats.damage>0 and room.runtime.stats.casts==1,"manual press lands an actual hit")
	await _key(KEY_E)
	t.check(room.runtime.manual==2,"manual mode key works")
	var prior = room.runtime
	room.find_child("ChangeSetup",true,false).pressed.emit()
	t.check(prior.stopped and prior.bodies.is_empty() and not prior.world.active and room.layout==1,"switching layout disposes runtime")
	await _key(KEY_E)
	await _key(KEY_Q)
	for i in 72: room.advance_tick(Vector2.ZERO,Vector2.RIGHT)
	t.check(room.runtime.stats.blocked==8 and room.world.hp==72 and room.runtime.stats.damage==0,
		"second branch absorbs a live incoming practice shot")
	for setup in [2,3,0]:
		room.advance()
		t.check(room.layout==setup and room.world.hp==72 and room.runtime.stats.casts==0,"fresh practice scenario")
		var start := room.world.caster
		room.advance_tick(Vector2.LEFT,Vector2.UP)
		t.check(room.world.caster.x<start.x and room.world.aim==Vector2.UP,"isolated movement and aim")
	await _key(KEY_F1)
	await _key(KEY_N,true)
	await _key(KEY_ENTER,true)
	t.check(shop.trial==room and _run_stamp()==saved,"shop shortcuts cannot bind, buy, send or advance during practice")
	var active := room.runtime
	await _key(KEY_ESCAPE)
	t.check(shop.trial==null and active.stopped and not active.world.active and _run_stamp()==saved and
		prayer.editor.text=="a change I haven't sent" and t.root.gui_get_focus_owner()==surface.find_child("TrySpell",true,false),
		"escape restores untouched chat, quote, input and focus")
	if not await _enter(): return false
	active = shop.trial.runtime
	shop.close_shop()
	t.check(shop.trial==null and active.stopped and s.phase=="closed" and not book.settled,"visit teardown owns practice")
	return true

func _contact(room: Room) -> void:
	var world := room.world
	for order in ["","lure","veil","charm","panic","transfigure"]:
		world.foes.clear()
		world.add(1,world.caster+Vector2.RIGHT*29)
		var hp := world.hp
		room._foes()
		var hits := []
		for tick in 40:
			world.direct(1,order,Vector2.ZERO)
			var before := world.hp
			room._foes()
			if world.hp!=before: hits.append(tick+1)
		var expected := [30] if order in ["","veil","lure"] else []
		t.check(hits==expected and world.hp==hp-4*expected.size(),order+" continuous contact and order transition")
	for switch in ["lure","panic","away","held"]:
		world.foes.clear()
		world.add(1,world.caster+Vector2.RIGHT*24)
		var hp := world.hp
		for tick in 20: room._foes()
		if switch=="away":
			world.foes[1].pos.x += 60
		elif switch=="held":
			world.hold(1,true,world.foes[1].pos)
		else: world.direct(1,switch,Vector2.ZERO)
		room._foes()
		if switch=="held": world.hold(1,false,world.foes[1].pos)
		world.foes[1].pos = world.caster+Vector2.RIGHT*24
		world.direct(1,"veil",Vector2.ZERO)
		for tick in 5: room._foes()
		world.direct(1,"",Vector2.ZERO)
		for tick in 5: room._foes()
		t.check(world.hp==hp-(4 if switch=="lure" else 0),"only uninterrupted reach preserves the attack clock "+switch)
	for boss in [true,false]:
		var reach := 60 if boss else 30
		world.foes.clear()
		world.add(1,world.caster+Vector2.RIGHT*(reach-1),100,boss)
		var hp := world.hp
		for tick in 26: room._foes()
		world.foes[1].pos.x += 1
		room._foes()
		world.foes[1].pos.x -= 1
		for tick in 30: room._foes()
		t.check(world.hp==hp,"leaving reach resets time")
		room._foes()
		t.check(world.hp==hp-4,"contact restarts inside boss or normal threshold")

func _controls() -> void:
	for trigger in ["hurt","auto","weapon_hit"]:
		var pickup := V.piece("field","follow_owner",V.PASSIVE,{"aim":"radial",
			"options":[{"kind":"retrieve","limit":2,"radius":160}]})
		var plan := X.compose(pickup,[],[],trigger)
		var room := Room.new()
		t.root.add_child(room)
		room.start(plan.review,40,150,true)
		room.set_physics_process(false)
		room.advance()
		for i in 85:
			room.advance_tick(Vector2.ZERO,Vector2.RIGHT)
			if trigger=="weapon_hit" and i==11:
				t.check(room.runtime.last_launch.get("tick")==11 and room.runtime.last_launch.target==-1
					and not room.world.foes.has(1),"practice shot actually defeated the first target before reacting")
		t.check(room.runtime.stats.casts==1 and room.world.wallet==2 and room.world.hp==64,
			trigger+" actual health loss and test-only collection")
		room.restart()
		t.check(room.world.wallet==0 and room.world.materials.size()==6 and room.runtime.tick==-1,"reset test state")
		if trigger=="auto": _contact(room)
		room.stop()
		room.queue_free()
	await _frame()

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	Ui.language = "en"
	await _controls()
	var ok := await _practice()
	if game.game_state=="shop": main._leave_fight("gameover")
	await _frame()
	return ok
