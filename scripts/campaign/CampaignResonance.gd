extends RefCounted
## Campaign-only observer. Existing native slots resolve first; a verified
## discovery moves an existing world actor or drop, never a spell, reward or
## damage packet.
const Gate:=preload("res://scripts/campaign/ResonanceEventGate.gd")
const View:=preload("res://scripts/campaign/ResonanceView.gd")
const SHARED_COOLDOWN:=240
const FERRY_LIMIT:=2
const MIN_MOTION:=0.01
const ADDRESS_LIMIT:=2
const ADDRESS_MARK_TICKS:=60
const ADDRESS_MIN_PUSH:=12.0
const ADDRESS_MIN_RETREAT:=12.0
const ADDRESS_RANGE:=220.0
const MAX_FRAME_SHOVES:=128
var generation:int
var run:int
var owner:Node2D
var gate:Gate
var view:Node2D
var tick:=-1
var moving_slow:Dictionary={}
var pending:Dictionary={}
var active_drop:Node2D
var tracked_drops:Dictionary={}
var next_ready:=0
var marks:Dictionary={}
var shoves:Dictionary={}
var _shove_count:=0
var _walk_from:=Vector2.ZERO
var _walk_to:=Vector2.ZERO
var active_redirect:Node2D
var address_origin:=Vector2.ZERO
var address_distance:=0.0
var address_recorded:=false
var _stopped:=false
var stats:Dictionary={"ferry_reserved":0,"ferry_moved":0,"ferry_collected":0,"ferry_pixels":0.0,"address_reserved":0,"address_moved":0,"address_ticks":0,"address_pixels":0.0}

func _init(actor:Node2D,wave_generation:int)->void:
	owner=actor
	generation=wave_generation
	run=GameManager.run_id
	gate=Gate.new(generation)
	view=View.new()
	actor.get_parent().add_child(view)

func live()->bool:
	return not _stopped and GameManager.fidelity_mode and GameManager.run_id==run and GameManager.live(generation) and is_instance_valid(owner)

func begin_frame(frame_tick:int)->void:
	if not live() or not gate.begin_frame(generation,frame_tick):return
	tick=frame_tick
	moving_slow.clear()
	pending.clear()
	shoves.clear()
	_shove_count=0
	_walk_from=owner.global_position
	_walk_to=_walk_from
	for key in marks.keys():
		if tick-int(marks[key].tick)>ADDRESS_MARK_TICKS or not GameManager.enemies.has(key.x):marks.erase(key)

func note_owner_motion(from:Vector2,to:Vector2)->void:
	if not live() or tick!=GameManager.active_tick:return
	# Walking only, before existing prayer movement/exchanges.
	_walk_from=from
	_walk_to=to if from.distance_to(to)<48.0 else from

func moving_away(site:Vector2)->bool:
	return _walk_to.distance_to(site)>=ADDRESS_MIN_RETREAT and _walk_to.distance_to(site)>_walk_from.distance_to(site)+MIN_MOTION

func normal_enemy(enemy)->bool:
	return is_instance_valid(enemy) and enemy.generation==generation and enemy.targetable() and not enemy.is_boss and not enemy.guardian_summoned and not enemy.held and enemy.order=="" and not enemy.immobilized

func note_motion(enemy,from:Vector2,control_claims:Dictionary)->void:
	if not live() or tick!=GameManager.active_tick or not normal_enemy(enemy):return
	var moved:float=enemy.global_position.distance_squared_to(from)
	if moved<=MIN_MOTION*MIN_MOTION or enemy.slow_factor>=0.99999:return
	var claims:Dictionary=control_claims.get(enemy.serial,{})
	var effective:float=(1.0-enemy.slow_factor)*100.0
	var slots:Array=[]
	for slot in claims:
		var state:Vector2=claims[slot]
		if state.x>0.0 and is_equal_approx(state.x,effective):slots.append(int(slot))
	if slots.is_empty():return
	slots.sort()
	moving_slow[enemy.serial]=slots

func shared_ready()->bool:
	return live() and tick==GameManager.active_tick and tick>=next_ready and not is_instance_valid(active_drop) and not is_instance_valid(active_redirect)

func ready()->bool:
	return shared_ready() and int(stats.ferry_reserved)<FERRY_LIMIT

func address_ready()->bool:
	return shared_ready() and int(stats.address_reserved)<ADDRESS_LIMIT

func note_displacement(slot:int,id:int,from:Vector2,to:Vector2,amount:float,snapshot:Vector2)->void:
	if not live() or tick!=GameManager.active_tick or _shove_count>=MAX_FRAME_SHOVES or amount<ADDRESS_MIN_PUSH:return
	var enemy=GameManager.enemies.get(id)
	if not normal_enemy(enemy) or from.distance_to(to)<ADDRESS_MIN_PUSH or not is_equal_approx(from.distance_to(to),amount):return
	var key:=Vector2i(slot,id)
	var list:Array=shoves.get(key,[])
	list.append({"from":from,"to":to,"amount":amount,"snapshot":snapshot})
	shoves[key]=list
	_shove_count+=1

func _confirm_shoves(runtimes:Array)->void:
	if shoves.is_empty():return
	# Match an actual bridge displacement to the already emitted native
	# push/pull fact. A later tick may use it once; no guessed same-tick order.
	for slot in runtimes.size():
		for event in runtimes[slot].events:
			if event.get("kind","") not in ["push","pull"]:continue
			var id:int=event.get("target",0)
			var key:=Vector2i(slot,id)
			var list:Array=shoves.get(key,[])
			for shove in list.duplicate():
				if not is_equal_approx(float(event.get("amount",0.0)),shove.amount) or event.get("origin",Vector2.INF)!=shove.from or event.get("pos",Vector2.INF)!=shove.to:continue
				marks[Vector2i(id,slot)]={"tick":tick,"snapshot":shove.snapshot,"source":event.get("id",0),"pixels":shove.amount}
				list.erase(shove)
				break

func before_hit(slot:int,id:int,amount:int,packet:int,source:int,credit:String,control_claims:Dictionary)->Dictionary:
	if not shared_ready() or credit!="spell" or amount<=0:return {}
	var enemy=GameManager.enemies.get(id)
	if not normal_enemy(enemy):return {}
	if amount>=enemy.hp:
		if not ready() or not moving_slow.has(id) or enemy.slow_factor>=0.99999:return {}
		var effective:float=(1.0-enemy.slow_factor)*100.0
		var claims:Dictionary=control_claims.get(id,{})
		for other in moving_slow[id]:
			var state:Vector2=claims.get(other,Vector2.ZERO)
			if other!=slot and state.x>0 and is_equal_approx(state.x,effective):
				return {"kind":"ferry","require_kill":true,"slot":slot,"origin_slot":other,"enemy":id,"packet":packet,"source":source,"snapshot":owner.global_position,"tick":tick}
	elif address_ready():
		for other in Gate.MAX_SLOTS:
			if other==slot:continue
			var key:=Vector2i(id,other)
			if not marks.has(key):continue
			var mark:Dictionary=marks[key]
			var age:int=tick-int(mark.tick)
			if age<=0 or age>ADDRESS_MARK_TICKS or not moving_away(mark.snapshot):continue
			return {"kind":"address","require_kill":false,"slot":slot,"origin_slot":other,"enemy":id,"packet":packet,"source":source,"snapshot":mark.snapshot,"tick":tick,"mark":key}
	return {}

func after_hit(candidate:Dictionary,receipt:Dictionary)->void:
	if candidate.is_empty() or not live() or candidate.tick!=tick or receipt.get("killed",not candidate.require_kill)!=candidate.require_kill:return
	var slot:int=candidate.slot
	if candidate.enemy!=receipt.get("serial",0) or candidate.packet+slot*Gate.SLOT_PACKET_OFFSET!=receipt.get("packet",-1) or candidate.source+slot*Gate.SLOT_PACKET_OFFSET!=receipt.get("source",-1):return
	if not gate.capture_payment(generation,tick,slot,receipt):return
	var key:=gate.key(slot,candidate.packet,candidate.enemy)
	pending[key]=candidate.merged({"receipt":receipt.duplicate(true),"proof":false},true)

func finish(runtimes:Array)->void:
	if not live():return
	_observe_ferries()
	_observe_address()
	_confirm_shoves(runtimes)
	if pending.is_empty() or not shared_ready():return
	# Require the already-recorded native primary, nonperiodic paid event
	# corresponding to that exact receipt. Candidate insertion order is the
	# original actual bridge contact order, not the later slot scan order.
	for slot in runtimes.size():
		for event in runtimes[slot].events:
			if event.get("kind","")!="payment":continue
			var key:=gate.key(slot,int(event.get("packet",-1)),int(event.get("target",0)))
			if not pending.has(key) or not gate.direct_payment(generation,tick,slot,event,pending[key].require_kill):continue
			pending[key].proof=true
	for candidate in pending.values():
		if not candidate.proof:continue
		if candidate.kind=="ferry" and _start_ferry(candidate):break
		if candidate.kind=="address":
			# One measured shove cannot seed repeated later events.
			marks.erase(candidate.mark)
			if _start_address(candidate):break
	pending.clear()

func _start_ferry(candidate:Dictionary)->bool:
	if not ready():return false
	var ids:Array=GameManager.material_drops.keys()
	ids.sort()
	for serial in ids:
		var drop=GameManager.material_drops.get(serial)
		if not is_instance_valid(drop) or drop.generation!=generation or drop.origin_enemy!=candidate.enemy:continue
		if drop.origin_packet!=candidate.receipt.packet or drop.origin_source!=candidate.receipt.source or drop.origin_credit!="spell":continue
		if not drop.begin_ferry(candidate.snapshot,generation):continue
		active_drop=drop
		tracked_drops[serial]={"node":drop,"moved":0.0,"recorded":false,"origin":drop.global_position,"target":candidate.snapshot}
		stats.ferry_reserved+=1
		next_ready=tick+SHARED_COOLDOWN
		return true
	return false

func _observe_ferries()->void:
	for serial in tracked_drops.keys():
		var info:Dictionary=tracked_drops[serial]
		var drop=info.node
		if not is_instance_valid(drop):
			tracked_drops.erase(serial)
			continue
		var distance:float=drop.ferry_travelled-info.moved
		if distance>0.0:
			stats.ferry_pixels+=distance
			info.moved=drop.ferry_travelled
			if not info.recorded:
				info.recorded=true
				stats.ferry_moved+=1
				GameManager.record_resonance("moon_ferry",run,generation)
				AudioBus.play_feedback("resonance_ferry",SHARED_COOLDOWN)
			if drop==active_drop and is_instance_valid(view):view.show_ferry(info.origin,drop.global_position,info.target,GameManager.reduced_motion)
		if drop.claimed:
			if info.recorded:stats.ferry_collected+=1
			tracked_drops.erase(serial)
		elif drop.is_queued_for_deletion() or drop.remaining<=0:
			tracked_drops.erase(serial)
	if is_instance_valid(active_drop) and (active_drop.ferry_ticks<=0 or active_drop.claimed or active_drop.is_queued_for_deletion()):
		active_drop=null
	if not is_instance_valid(active_drop) and is_instance_valid(view):view.clear_ferry()

func _start_address(candidate:Dictionary)->bool:
	if not address_ready() or not moving_away(candidate.snapshot) or not normal_enemy(GameManager.enemies.get(candidate.enemy)):return false
	var options:Array=[]
	for e in GameManager.enemies.values():
		if not normal_enemy(e) or e.realm_ai!=null:continue
		var d:float=e.global_position.distance_to(candidate.snapshot)
		if d<=12.0 or d>ADDRESS_RANGE:continue
		# Original foe first if it is an eligible ordinary pursuer; other
		# choices deterministic distance then serial, never a protected order.
		options.append({"enemy":e,"priority":0 if e.serial==candidate.enemy else 1,"distance":d,"serial":e.serial})
	options.sort_custom(func(a,b):
		if a.priority!=b.priority:return a.priority<b.priority
		if not is_equal_approx(a.distance,b.distance):return a.distance<b.distance
		return a.serial<b.serial)
	for item in options:
		var e=item.enemy
		if not e.begin_address(candidate.snapshot,owner.global_position,generation):continue
		active_redirect=e
		address_origin=candidate.snapshot
		address_distance=0.0
		address_recorded=false
		stats.address_reserved+=1
		next_ready=tick+SHARED_COOLDOWN
		return true
	return false

func _observe_address()->void:
	if not is_instance_valid(active_redirect):
		if is_instance_valid(view):view.clear_address()
		return
	var enemy=active_redirect
	var delta:float=enemy.address_travelled-address_distance
	if delta>0.0:
		stats.address_pixels+=delta
		stats.address_ticks+=1
		address_distance=enemy.address_travelled
		if not address_recorded:
			address_recorded=true
			stats.address_moved+=1
			GameManager.record_resonance("last_address",run,generation)
			AudioBus.play_feedback("resonance_address",SHARED_COOLDOWN)
		if is_instance_valid(view):view.show_address(address_origin,enemy.global_position,GameManager.reduced_motion)
	if enemy.address_until<0 or tick>=enemy.address_until or not enemy.targetable():
		enemy.cancel_address()
		active_redirect=null
		if is_instance_valid(view):view.clear_address()

func stop()->void:
	_stopped=true
	gate.stop()
	pending.clear()
	moving_slow.clear()
	if is_instance_valid(active_drop):active_drop.cancel_ferry()
	active_drop=null
	tracked_drops.clear()
	marks.clear()
	shoves.clear()
	if is_instance_valid(active_redirect):active_redirect.cancel_address()
	active_redirect=null
	if is_instance_valid(view):view.queue_free()
