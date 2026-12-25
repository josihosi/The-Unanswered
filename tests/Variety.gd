extends "res://tests/Audience.gd"
## Typed structural controls only. No player utterance is parsed or used to pick
## a response. These are NOT the blind live tests of natural language fidelity.
const V := preload("res://tests/CompositionSamples.gd")
const Arena := preload("res://tests/ArenaCase.gd")
const HOSTILE := preload("res://scenes/EnemyBullet.tscn")
var _designs := {}
var _appearances := {}
var _patterns := {}
var _completed := 0

func _pattern(s: Dictionary) -> String:
	# Ignore art, numerical tuning, trigger and palette. Distinguish weapons
	# by the kinds of bodies, paths, effects and relative event dependencies.
	var d: Dictionary = s.effective
	var forms: Array = d.bodies.map(func(b):return [b.kind,b.get("shape",{}).get("kind"),b.get("path",{}).get("kind")])
	var effects: Array = d.payloads.map(func(p):return p.effects.map(func(e):return e.kind))
	return JSON.stringify([forms,effects,s.topology])

func _workloads() -> Array:
	var damage := V.touch(1,["damage"])
	var ice := V.touch(3,["damage","slow"],"frost")
	var fire := V.touch(2,["burn"],"ember")
	var storm := V.touch(2,["damage","push"],"storm")
	var ring := V.piece("ring","fixed",V.touch(3,["pull","damage"]),{"aim":"radial"})
	var missile := V.piece("projectile","homing",damage)
	var contact := V.piece("projectile","straight",damage)
	var orbit := V.piece("companion","orbit",V.PASSIVE,{"aim":"radial"})
	var mist := V.piece("field","fixed",V.touch(3,["damage","slow"],"venom","repeat"),
		{"aim":"radial","duration":"brief"})
	var guard := V.piece("field","follow_owner",{"kind":"intercept","shots":1},{"aim":"radial"})
	return [
		["straight","invoke","push",V.behavior(V.piece("projectile","straight",storm))],
		["spiral","auto","slow",V.behavior(V.piece("projectile","spiral",ice))],
		["carrier","invoke","release",V.behavior(V.piece("companion","homing",{"kind":"capture"}),
			[V.child("on_release",mist,"ellipse")])],
		["slash","invoke","push",V.behavior(V.piece("sweep","",storm))],
		["thrust","hurt","stun",V.behavior(V.piece("thrust","",V.touch(1,["stun","damage"])))],
		["ring","auto","pull",V.behavior(ring)],
		["reverse","invoke","slow",V.behavior(V.piece("field","reverse_orbit",ice,{"size":"small"}))],
		["bounce","invoke","rebound",V.behavior(V.piece("projectile","homing_bounce",ice))],
		["split","invoke","hit",V.behavior(contact,[V.child("on_touch",missile.merged({"copies":3},true),"diamond")])],
		["wake","invoke","payment",V.behavior(contact,[V.child("on_touch",V.piece("trail","fixed",fire,
			{"aim":"forward","size":"large"}),"taper")])],
		["block","auto","catch",V.behavior(guard,[V.child("on_first_block",missile,"diamond")])],
		["drain","invoke","recovery",V.behavior(V.piece("projectile","return",{"kind":"drain","hits":2,"element":"storm"}))],
		["retrace","invoke","hit",V.behavior(V.piece("projectile","orbit",V.PASSIVE),
			[V.child("on_expiry",V.piece("retrace","",storm),"wedge")])],
		["parallel","auto","pull",V.behavior(missile,[V.child("on_cast",ring,"arc")])],
		["nested","invoke","hit",V.behavior(orbit,[V.child("after_half_second",
			V.piece("companion","fixed",V.PASSIVE,{"aim":"radial"}),"ellipse"),V.child("after_half_second",missile,"taper")])],
		["timed","auto","hit",V.behavior(orbit,[V.child("drop_three",missile,"wedge")])],
		["network","invoke","arrival",V.threads("newest")],
		["moving","hurt","payment",V.behavior(V.piece("field","homing",fire))],
		["return","invoke","return",V.behavior(V.piece("companion","seek_return",damage),[V.child("on_return",ring,"arc")])],
		["spectral","invoke","hit",V.behavior(contact,[V.child("convert_defeat",V.piece("companion","homing",ice),"crescent")])]
	]

func _launch(label: String, cue: String, expected: int) -> bool:
	var a := Arena.new(t)
	var focus := surface.find_child("Bind",true,false) as Button
	if not focus or focus.disabled: return false
	focus.pressed.emit()
	if not book.settled or book.equipped==null or book.design.is_empty(): return false
	var skip := surface.find_child("Skip",true,false) as Button
	if not skip or skip.disabled: return false
	skip.pressed.emit()
	shop.continue_btn.pressed.emit()
	if game.game_state!="fight" or a.wm.magic==null: return false
	a.wm.deadlines.clear()
	game.player_weapons.clear()
	game.player_stats.dodge = 0
	game.player_stats.armor = 0
	main.player._sync_stats()
	a.rt = a.wm.magic
	a.origin = main.player.global_position
	for i in 12:
		var pos := Vector2(48+i*26,0) if i<4 else Vector2.from_angle((i-4)*PI/4)*76
		a.unit(i+1,pos,5 if i==0 else 160)
	# The paired scene includes real ordinary enemies and one hostile volley.
	# Leave room for banking, and exercise the real survived-hit signal.
	if a.rt.spell.trigger=="hurt" or cue=="recovery": main.player.take_damage(12)
	for tick in mini(280,a.rt.spell.bounds.last+5):
		if tick==4:
			var shot := HOSTILE.instantiate()
			main.player.get_parent().add_child(shot)
			shot.global_position = a.origin+Vector2(155,0)
			shot.setup(Vector2.LEFT,600,10)
		if tick>5 and tick<50 and is_instance_valid(a.units.get(11)):
			a.place(11,Vector2(49,60-2*tick))
		await a.step()
	if not a.rt.fault.is_empty() or a.rt.stats.casts==0: return false
	var seen := {}
	for event in a.events("spawn"): seen[event.type] = true
	var stats: Dictionary = a.rt.stats
	var proof: bool = stats.damage>0 or stats.control>0 or stats.displacement>0 or stats.healing>0 or stats.slow>0 or stats.blocked>0
	var witnessed: bool = not a.events(cue).is_empty() and seen.size()==expected and proof
	if label=="spectral":
		witnessed = witnessed and a.events("spawn").any(func(e):return e.credit=="ally")
	elif label=="wake" or label=="moving":
		witnessed = witnessed and a.events("payment").any(func(e):return e.periodic and e.amount>0)
	elif label=="drain":
		witnessed = witnessed and stats.healing>0 and not a.events("bank").is_empty()
	elif label=="split":
		witnessed = witnessed and a.events("spawn").filter(func(e):return e.type==2).size()==3
	print("DESIGN ",label," calls=",speaker.requests," observed=",seen.size(),"/",expected,
		" cue=",cue," count=",a.events(cue).size()," effect=",proof," damage=",stats.damage,
		" packet=",speaker.largest_echo," outgoing=",speaker.transmitted)
	return witnessed

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	main.wave_manager.set_physics_process(false)
	Ui.language = "en"
	var rows := _workloads()
	var index := 0
	for row in rows:
		index += 1
		seed(1800+index)
		await _new_visit(12)
		var art := V.sketch(row[1],["ellipse","diamond","capsule","wedge","arc"][index%5],
			["still","fly","walk","crawl","bank"][index%5],["ice","jade","amber","violet"][index%4],
			[V.detail("wing" if index%2 else "tail","taper","upper_pair" if index%3 else "front","flap"),
			V.detail("eye","ellipse","face","blink","glow")])
		speaker.script_calls = V.steps(art,row[3])
		await _submit("Offline structured demonstration")
		if not await _await_offer("composition "+row[0]):
			print("DESIGN rejected ",row[0]," ",speaker.rejected)
			continue
		var out: Dictionary = s.current_offer().spell.data
		var technical: bool = s.repairs==0 and speaker.requests==3 and speaker.handled and not speaker.capabilities().verified \
			and speaker.valid_request and speaker.script_calls.is_empty() and out.trigger==row[1] \
			and out.bounds.power<=out.bounds.budget and out.bounds.last<=480
		t.check(technical,row[0]+" compact admission and offline protocol evidence")
		_designs[out.mechanics] = true
		_patterns[_pattern(out)] = true
		_appearances[out.art[0]] = true
		var seen: bool = await _launch(row[0],row[2],out.effective.bodies.size())
		t.check(seen,row[0]+" observed every body and the intended combat event")
		if technical and seen: _completed += 1
	if game.game_state=="shop": shop.continue_btn.pressed.emit()
	if game.game_state=="fight": main._leave_fight("gameover")
	main.wave_manager.set_physics_process(true)
	await _frame()
	print("VARIETY synthetic=",_completed,"/",rows.size()," mechanics=",_designs.size(),
		" patterns=",_patterns.size()," art=",_appearances.size()," live=0")
	t.check(_completed==20 and _designs.size()==20 and _patterns.size()==20 and _appearances.size()==20,
		"distinct scripted gameplay controls, not model evaluation")
	return true
