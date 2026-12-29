extends "res://tests/MoonFerryNative.gd"
## Controlled native physical route. Both comparison arms execute the
## same compiled spells, input and enemy motion; only observer enabled
## versus stopped differs. No fabricated receipt, shove or movement.
func sim()->void:
	GameManager.active_tick+=1
	var before:Vector2=player.global_position
	group.before_movement()
	player.advance(1.0/60.0)
	group.note_player_motion(before,player.global_position)
	group.move_player()
	for d in get_tree().get_nodes_in_group("drops"):
		if d.advance(1.0/60.0,player):group.collected(d.serial)
	GameManager.grid.clear()
	for e in GameManager.enemies.values():
		var from:Vector2=e.global_position
		e.advance(1.0/60.0,player)
		group.note_enemy_motion(e,from)
		if e.targetable():GameManager.grid.insert(e.serial,e.previous,e.global_position,16)
	var contacts:=[]
	group.stage(before,contacts)
	contacts.sort_custom(func(a,b):
		if Grid.order(a,b):return true
		if Grid.order(b,a):return false
		return a.get("prayer_slot",-1)<b.get("prayer_slot",-1))
	for item in contacts:group.resolve(item)
	for e in GameManager.enemies.values():e.previous=e.global_position
	group.finish()
	GameManager.arena_facts.clear()

func walk(active:bool)->void:
	if active:Input.action_press("move_down")
	else:Input.action_release("move_down")

func ready_case(names:Array=["knell","strike"])->bool:
	walk(false)
	if not await prepare(names):return false
	GameManager.player_stats.speed=200.0
	return true

func shove(e,slot:=0)->Dictionary:
	group.select_slot(slot)
	group.invoke()
	for i in 45:
		sim()
		for event in group.runtimes[slot].events:
			if event.get("kind","")=="push" and event.get("target",0)==e.serial:
				return event.duplicate(true)
	return {}

func pay(e,slot:=1)->Dictionary:
	group.select_slot(slot)
	group.invoke()
	for i in 50:
		sim()
		for event in group.runtimes[slot].events:
			if event.get("kind","")=="payment" and event.get("target",0)==e.serial and event.get("amount",0)>0:
				return event.duplicate(true)
	return {}

func matched(enabled:bool)->Dictionary:
	if not await ready_case():return {}
	if not enabled:group.resonance.stop()
	var res=group.resonance
	var start:Vector2=player.global_position
	var e=spawn(100.0,80.0,Vector2(70,0))
	var wallet:int=GameManager.player_stats.materials
	var xp:int=GameManager.player_stats.xp
	var pushed:=shove(e)
	if pushed.is_empty():check(false,"native Knell shove found");return {}
	check(pushed.amount>=12 and pushed.origin.distance_to(pushed.pos)>=12,"native Knell actually displaces same living normal enemy by at least 12px")
	if enabled:
		check(res.marks.has(Vector2i(e.serial,0)) and res.marks[Vector2i(e.serial,0)].snapshot==start,"actual displacement joined to native push fact and captured original player address")
	walk(true)
	frames(12)
	check(player.global_position.distance_to(start)>=12,"actual Input and Player.advance retreat from original address")
	var payment:=pay(e)
	check(not payment.is_empty() and not payment.get("killed",true) and e.hp<100.0 and e.hp>0.0,"distinct manual Sunshard commits a positive nonlethal payment")
	if enabled:
		check(res.stats.address_reserved==1 and res.stats.address_moved==0 and not GameManager.resonance_discoveries.has("last_address"),"address reserved only on exact paid contact; no discovery before movement")
		check(res.active_redirect==e and e.address_site==start,"living original ordinary pursuer gets fixed original address")
	var initial_pos:Vector2=e.global_position
	var reserved_until:int=e.address_until
	var real_diversion:=false
	for i in 28:
		var old:Vector2=e.global_position
		sim()
		var actual:Vector2=e.global_position-old
		var goal:=old.direction_to(start)
		var normal:=old.direction_to(player.global_position)
		if actual.length()>0.01 and actual.dot(goal)>0.0 and actual.normalized().dot(normal)<0.985 and e.address_travelled>0:
			real_diversion=true
	walk(false)
	if enabled:
		check(real_diversion and res.stats.address_moved==1 and res.stats.address_pixels>0,"actual native enemy steps toward address, not actual player")
		check(res.stats.address_ticks>0 and res.stats.address_ticks<=24 and e.address_until==-1 and reserved_until>0,"redirect physically lasts at most 24 ticks and expires")
		check(GameManager.resonance_discoveries.has("last_address") and GameManager.resonance_counts.get("last_address",0)==1,"one discovery only following physical diversion")
	else:
		check(res.stats.address_reserved==0 and e.address_travelled==0.0 and not GameManager.resonance_discoveries.has("last_address"),"disabled matched observer does not redirect")
	return {"damage":GameManager.player_stats.total_damage,"hp":e.hp,"xp":GameManager.player_stats.xp-xp,"kills":GameManager.player_stats.total_kills,"wallet":GameManager.player_stats.materials-wallet,"drops":GameManager.material_drops.size(),"player_hp":GameManager.player_stats.hp,"enemy_position":e.global_position,"enemy_at_contact":initial_pos,"player_position":player.global_position}

func negatives()->void:
	check(await ready_case(),"stationary-player negative fixture")
	var e=spawn(100.0,80.0,Vector2(70,0))
	var p:=shove(e)
	check(not p.is_empty() and p.amount>=12,"stationary condition still has actual shove")
	var hit:=pay(e)
	check(not hit.is_empty() and not hit.killed and group.resonance.stats.address_reserved==0,"stationary player cannot start address despite real nonlethal payment")

	check(await ready_case(),"expired-shove negative fixture")
	e=spawn(100.0,20.0,Vector2(70,0))
	p=shove(e)
	check(not p.is_empty(),"actual shove before expiry")
	frames(61)
	check(group.resonance.marks.is_empty(),"mark expires after actual frame progression")
	walk(true)
	frames(12)
	hit=pay(e)
	walk(false)
	check(not hit.is_empty() and not hit.killed and group.resonance.stats.address_reserved==0,"expired mark cannot redirect later paid retreat hit")

	check(await ready_case(["same","strike"]),"same-slot push and delayed payment fixture")
	e=spawn(100.0,55.0,Vector2(70,0))
	p=shove(e)
	check(not p.is_empty() and p.amount>=12,"same-slot spell actually pushes at least 12")
	walk(true)
	var paid:=false
	for i in 50:
		sim()
		for event in group.runtimes[0].events:
			if event.get("kind","")=="payment" and event.get("target",0)==e.serial and not event.get("killed",true):paid=true
		if paid:break
	walk(false)
	check(paid and player.global_position.distance_to(p.get("at",player.global_position))>=12 and group.resonance.stats.address_reserved==0,"same-slot delayed real payment while retreating cannot start address")

	check(await ready_case(),"arena-edge low-displacement fixture")
	player.global_position=Vector2(1200,390)
	e=spawn(100.0,0.0,Vector2(71,0))
	p=shove(e)
	check(not p.is_empty() and p.amount>0 and p.amount<12,"wall-clamped actual native shove pays less than 12 pixels")
	walk(true)
	frames(12)
	hit=pay(e)
	walk(false)
	check(not hit.is_empty() and not hit.killed and group.resonance.stats.address_reserved==0,"wall-limited shove cannot redirect")

	check(await ready_case(),"lethal-payment negative fixture")
	e=spawn(10.0,60.0,Vector2(70,0))
	p=shove(e)
	check(not p.is_empty() and p.amount>=12,"lethal condition still has genuine shove")
	walk(true)
	frames(12)
	hit=pay(e)
	walk(false)
	check(not hit.is_empty() and hit.killed and group.resonance.stats.address_reserved==0 and GameManager.player_stats.total_kills==1,"actual lethal primary payment cannot start nonlethal address")

	check(await ready_case(),"protected target negative fixture")
	e=spawn(100.0,60.0,Vector2(70,0))
	p=shove(e)
	e.apply_order("charm",Vector2.ZERO)
	walk(true)
	frames(12)
	hit=pay(e)
	walk(false)
	check(not p.is_empty() and hit.is_empty() and e.hp==100.0 and group.resonance.stats.address_reserved==0,"protected charmed target cannot pay qualifying hit or redirect")

	check(await ready_case(),"guardian echo negative fixture")
	e=spawn(100.0,60.0,Vector2(70,0))
	e.guardian_summoned=true
	p=shove(e)
	walk(true)
	frames(12)
	hit=pay(e)
	walk(false)
	check(not p.is_empty() and not hit.is_empty() and not hit.killed and group.resonance.stats.address_reserved==0,"actual echoed foe displacement and damage cannot create redirect")

	check(await ready_case(),"stationary-pursuer negative fixture")
	e=spawn(100.0,0.0,Vector2(70,0))
	p=shove(e)
	walk(true)
	frames(12)
	hit=pay(e)
	frames(28)
	walk(false)
	check(not p.is_empty() and not hit.is_empty() and group.resonance.stats.address_reserved==0 and group.resonance.stats.address_moved==0 and not GameManager.resonance_discoveries.has("last_address"),"stationary foe cannot be reserved as a pursuer or produce discovery")

	check(await ready_case(),"actual redirect cancellation fixture")
	e=spawn(100.0,80.0,Vector2(70,0))
	p=shove(e)
	walk(true)
	frames(12)
	hit=pay(e)
	frames(4)
	var travelled:float=e.address_travelled
	var res=group.resonance
	check(not p.is_empty() and not hit.is_empty() and travelled>0 and not res.shared_ready(),"actual diversion starts, and shared cooldown excludes another discovery")
	walk(false)
	frames(2)
	check(e.address_until==-1 and e.address_travelled==travelled and not is_instance_valid(res.active_redirect),"stationary player cancels active diversion without lasting pursuit order")
	check(e.order=="" and e.targetable() and e.hp==88.0,"cancellation preserves surviving foe allegiance, targetability and paid HP")

	check(await ready_case(),"protected order cancellation fixture")
	e=spawn(100.0,80.0,Vector2(70,0))
	p=shove(e)
	walk(true)
	frames(12)
	hit=pay(e)
	frames(4)
	travelled=e.address_travelled
	e.apply_order("fear",Vector2.LEFT)
	frames(2)
	walk(false)
	check(travelled>0 and e.address_until==-1 and e.address_travelled==travelled and e.order=="fear","existing protected order cancels actual diversion and remains authoritative")

func _run()->void:
	objects=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	var knell:Dictionary=Starter.compile("knell").spell.data.source.duplicate(true)
	knell.cast.trigger="invoke"
	var strike:Dictionary=Starter.compile("sunshard").spell.data.source.duplicate(true)
	strike.cast.trigger="invoke"
	var same:Dictionary=knell.duplicate(true)
	same.cast.cooldown=180
	same.drawings.append(strike.drawings[0].duplicate(true))
	var shot:Dictionary=strike.bodies[0].duplicate(true)
	shot.art=2
	same.bodies.append(shot)
	var damage:Dictionary=strike.payloads[0].duplicate(true)
	damage.effects[0].amount=4
	same.payloads.append(damage)
	var delayed:Dictionary=strike.rules[0].duplicate(true)
	delayed.event="timer"
	delayed.at=30
	delayed.actions[0].body=2
	same.rules.append(delayed)
	var contact:Dictionary=strike.rules[1].duplicate(true)
	contact.source=2
	contact.actions[0].payload=2
	same.rules.append(contact)
	for item in [["knell",knell],["strike",strike],["same",same]]:
		check(fixture(item[0],item[1]),"actual native compile + measured proof: "+str(item[0]))
	if fixtures.size()!=3:get_tree().quit(1);return
	var baseline:Dictionary=await matched(false)
	var candidate:Dictionary=await matched(true)
	print("MATCHED ADDRESS ",baseline," vs ",candidate)
	check(not baseline.is_empty() and not candidate.is_empty() and baseline.damage==candidate.damage and baseline.hp==candidate.hp and baseline.xp==candidate.xp and baseline.kills==candidate.kills and baseline.wallet==candidate.wallet and baseline.drops==candidate.drops and baseline.player_hp==candidate.player_hp,"matched native route preserves HP loss, player HP, XP, kills, offerings and drop count")
	check(not baseline.is_empty() and not candidate.is_empty() and baseline.player_position.is_equal_approx(candidate.player_position) and baseline.enemy_position.distance_to(candidate.enemy_position)>1,"matched player input identical; enemy physical route diverges")
	await negatives()
	walk(false)
	if group!=null:group.stop()
	for child in objects.get_children():child.queue_free()
	await get_tree().process_frame
	print("RESULT last address native checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
