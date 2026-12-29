extends RefCounted
## Campaign-only observer. Existing native slots resolve first; a verified
## discovery moves one existing drop, never a spell, reward or damage packet.
const Gate:=preload("res://scripts/campaign/ResonanceEventGate.gd")
const View:=preload("res://scripts/campaign/ResonanceView.gd")
const SHARED_COOLDOWN:=240
const FERRY_LIMIT:=2
const MIN_MOTION:=0.01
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
var _stopped:=false
var stats:Dictionary={"ferry_reserved":0,"ferry_moved":0,"ferry_collected":0,"ferry_pixels":0.0}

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

func ready()->bool:
	return live() and tick==GameManager.active_tick and tick>=next_ready and int(stats.ferry_reserved)<FERRY_LIMIT and not is_instance_valid(active_drop)

func before_hit(slot:int,id:int,amount:int,packet:int,source:int,credit:String,control_claims:Dictionary)->Dictionary:
	if not ready() or credit!="spell" or amount<=0 or not moving_slow.has(id):return {}
	var enemy=GameManager.enemies.get(id)
	if not normal_enemy(enemy) or amount<enemy.hp or enemy.slow_factor>=0.99999:return {}
	var effective:float=(1.0-enemy.slow_factor)*100.0
	var claims:Dictionary=control_claims.get(id,{})
	for other in moving_slow[id]:
		var state:Vector2=claims.get(other,Vector2.ZERO)
		if other!=slot and state.x>0 and is_equal_approx(state.x,effective):
			return {"slot":slot,"origin_slot":other,"enemy":id,"packet":packet,"source":source,"snapshot":owner.global_position,"tick":tick}
	return {}

func after_hit(candidate:Dictionary,receipt:Dictionary)->void:
	if candidate.is_empty() or not live() or candidate.tick!=tick or not receipt.get("killed",false):return
	var slot:int=candidate.slot
	if candidate.enemy!=receipt.get("serial",0) or candidate.packet+slot*Gate.SLOT_PACKET_OFFSET!=receipt.get("packet",-1) or candidate.source+slot*Gate.SLOT_PACKET_OFFSET!=receipt.get("source",-1):return
	if not gate.capture_payment(generation,tick,slot,receipt):return
	var key:=gate.key(slot,candidate.packet,candidate.enemy)
	pending[key]=candidate.merged({"receipt":receipt.duplicate(true),"proof":false},true)

func finish(runtimes:Array)->void:
	if not live():return
	_observe_ferries()
	if pending.is_empty() or not ready():return
	# Require the already-recorded native primary, nonperiodic paid event
	# corresponding to that exact receipt. Candidate insertion order is the
	# original actual bridge contact order, not the later slot scan order.
	for slot in runtimes.size():
		for event in runtimes[slot].events:
			if event.get("kind","")!="payment":continue
			var key:=gate.key(slot,int(event.get("packet",-1)),int(event.get("target",0)))
			if not pending.has(key) or not gate.direct_payment(generation,tick,slot,event,true):continue
			pending[key].proof=true
	for candidate in pending.values():
		if not candidate.proof:continue
		if _start_ferry(candidate):break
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

func stop()->void:
	_stopped=true
	gate.stop()
	pending.clear()
	moving_slow.clear()
	if is_instance_valid(active_drop):active_drop.cancel_ferry()
	active_drop=null
	tracked_drops.clear()
	if is_instance_valid(view):view.queue_free()
