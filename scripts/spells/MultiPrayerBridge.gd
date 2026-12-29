extends "res://scripts/spells/ArenaBridge.gd"
var coordinator
var slot:int
func _init(player:CharacterBody2D,generation:int,group,index:int) -> void:
	coordinator=group
	slot=index
	super(player,generation)
func hit(id:int,damage:int,packet:=0,source:=0,credit:="spell")->Dictionary:
	var candidate:Dictionary={}
	if coordinator!=null and coordinator.resonance!=null:
		candidate=coordinator.resonance.before_hit(slot,id,damage,packet,source,credit,coordinator.control_claims)
	var receipt:=super.hit(id,damage,packet+slot*1000000,source+slot*1000000,credit)
	if coordinator!=null:
		coordinator.note_hit(slot,receipt)
		if coordinator.resonance!=null:coordinator.resonance.after_hit(candidate,receipt)
	return receipt
func displace(id:int,delta:Vector2)->float:
	var observer=coordinator.resonance if coordinator!=null else null
	var enemy=GameManager.enemies.get(id) if observer!=null else null
	var relevant:bool=observer!=null and observer.normal_enemy(enemy)
	var from:Vector2=enemy.global_position if relevant else Vector2.ZERO
	var snapshot:Vector2=_player.global_position if relevant else Vector2.ZERO
	var paid:=super.displace(id,delta)
	if relevant and is_instance_valid(enemy):observer.note_displacement(slot,id,from,enemy.global_position,paid,snapshot)
	return paid

func hide_owner(value:bool)->void:
	concealed=value
	if coordinator==null: return
	coordinator.concealment[slot]=value
	if is_instance_valid(_player): _player.sprite.self_modulate.a=coordinator.base_alpha*(0.26 if coordinator.concealment.values().has(true) else 1.0)
func hold(id:int,held:bool,pos:Vector2)->bool:
	if not GameManager.enemies.has(id): return false
	var enemy=GameManager.enemies[id]
	if held and enemy.held: return false
	if not held and (coordinator.hard_owners.get(id,-1)!=slot or not foes.get(id,{}).get("held",false)): return false
	return super.hold(id,held,pos)
func control(id:int,slow:float,stagger:bool)->void:
	if coordinator==null: return
	var claims:Dictionary=coordinator.control_claims.get(id,{})
	claims[slot]=Vector2(slow,float(stagger))
	coordinator.control_claims[id]=claims
	var actual:=Vector2.ZERO
	for value in claims.values():
		actual.x=maxf(actual.x,value.x)
		actual.y=maxf(actual.y,value.y)
	super.control(id,slow,stagger)
	if GameManager.enemies.has(id):
		var enemy=GameManager.enemies[id]
		enemy.slow_factor=1.0-actual.x/100.0
		enemy.immobilized=actual.y>0
func may_claim_control(id:int,duration:int)->bool:
	if coordinator==null or coordinator.hard_owners.has(id) or coordinator.hard_immunity.get(id,-1)>GameManager.active_tick+1: return false
	var history:Array=coordinator.hard_history.get(id,[])
	while not history.is_empty() and history[0]<=GameManager.active_tick-180: history.pop_front()
	for i in range(1,duration+1):
		var count:=i
		for t in history:
			if t>GameManager.active_tick+i-180: count+=1
		if count>60: return false
	return true
func claim_control(id:int)->void:
	if coordinator!=null: coordinator.hard_owners[id]=slot
func release_control(id:int,immune_until:int)->void:
	if coordinator!=null and coordinator.hard_owners.get(id,-1)==slot:
		coordinator.hard_owners.erase(id)
		coordinator.hard_immunity[id]=GameManager.active_tick+maxi(0,immune_until-coordinator.runtimes[slot].tick)
func move_owner(at:Vector2)->void:
	super.move_owner(_player.global_position+(at-caster))
