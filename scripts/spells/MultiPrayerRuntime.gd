extends RefCounted
## Runs the native compiler output separately per slot. Contact IDs are local
## to runtimes, so retain their slot before merging physical-time contacts.
const Runtime := preload("res://scripts/spells/SpellRuntime.gd")
const Bridge := preload("res://scripts/spells/MultiPrayerBridge.gd")
const View := preload("res://scripts/spells/SpellView.gd")
const Grid := preload("res://scripts/spells/SpatialIndex.gd")
const Resonance:=preload("res://scripts/campaign/CampaignResonance.gd")
var resonance:Resonance
var runtimes: Array=[]
var views: Array=[]
var selected := 0
var stopped := false
var player
var hits := []
var control_claims := {} # enemy -> per-slot slow/stagger
var hard_owners := {}
var hard_immunity := {}
var hard_history := {}
var concealment := {}
var base_alpha := 1.0
var world:
	get: return runtimes[selected].world
var stats: Dictionary:
	get:
		var result:={"casts":0,"damage":0,"kills":0,"healing":0,"blocked":0}
		for r in runtimes:
			for key in result: result[key]+=r.stats.get(key,0)
		return result

func _init(spells:Array, actor, wave:int) -> void:
	player=actor
	base_alpha=actor.sprite.self_modulate.a
	for s in spells:
		var r:=Runtime.new(s,Bridge.new(actor,wave,self,runtimes.size()))
		runtimes.append(r)
		var view:=View.new()
		actor.get_parent().add_child(view)
		view.setup(r,GameManager.reduced_motion)
		views.append(view)
	# An independent campaign observer; legacy single-prayer path never
	# constructs it. No generated spell or runtime contract is changed.
	if GameManager.fidelity_mode and runtimes.size()>1:resonance=Resonance.new(actor,wave)

func select_slot(index:int) -> bool:
	if index<0 or index>=runtimes.size(): return false
	selected=index
	return true

func invoke() -> void: runtimes[selected].invoke()
func switch_mode() -> bool: return runtimes[selected].switch_mode()
func clear_input() -> void:
	for r in runtimes: r.clear_input()
func hurt() -> void:
	for r in runtimes: r.hurt()
func collected(serial:int) -> void:
	for r in runtimes: r.collected(serial)
func weapon_hit(_receipt:Dictionary) -> void: pass
func note_hit(origin:int,receipt:Dictionary) -> void:
	if not stopped and receipt.get("accepted",false) and receipt.get("applied",0)>0 and receipt.get("credit")=="spell" and runtimes[origin].spell.trigger!="weapon_hit":
		hits.append([origin,receipt.duplicate()])
func absorb(amount:float) -> float:
	for r in runtimes:
		if not r.stopped and amount>0: amount=r.absorb(amount)
	return amount
func before_movement() -> void:
	if resonance!=null:resonance.begin_frame(GameManager.active_tick)
	for entry in hits:
		for i in runtimes.size():
			if i!=entry[0]: runtimes[i].prayer_hit(entry[1])
	hits.clear()
	for id in hard_owners:
		var history:Array=hard_history.get(id,[])
		history.append(GameManager.active_tick)
		hard_history[id]=history
	for r in runtimes: r.before_movement()
func move_player() -> void:
	var walked:Vector2=player.global_position
	for r in runtimes:
		r.world.caster=walked
		r.move_player()
	for r in runtimes: r.world.caster=player.global_position
func note_player_motion(from:Vector2,to:Vector2)->void:
	if resonance!=null:resonance.note_owner_motion(from,to)

func note_enemy_motion(enemy,from:Vector2)->void:
	if resonance!=null:resonance.note_motion(enemy,from,control_claims)

func stage(previous:Vector2,contacts:Array) -> void:
	for i in runtimes.size():
		var own:=[]
		runtimes[i].stage(previous,own)
		for item in own:
			item.prayer_slot=i
			contacts.append(item)
		var r=runtimes[i]
		if r.last_launch.get("tick",-2)==r.tick:
			GameManager.book.witness(r.last_launch,GameManager.book.all_spells()[i])
func stage_hostile(shot,before:Vector2,after:Vector2,contacts:Array) -> void:
	for i in runtimes.size():
		var own:=[]
		runtimes[i].stage_hostile(shot,before,after,own)
		for item in own:
			item.prayer_slot=i
			contacts.append(item)
func resolve(item:Dictionary) -> void:
	if item.has("prayer_slot"): runtimes[item.prayer_slot].resolve(item)
func finish() -> void:
	for i in runtimes.size():
		if stopped: return
		runtimes[i].finish()
		if is_instance_valid(views[i]): views[i].consume()
	# Settle only after all original root timers, contacts and payments.
	if not stopped and resonance!=null:resonance.finish(runtimes)
func stop() -> void:
	if stopped: return
	stopped=true
	if resonance!=null:resonance.stop()
	for r in runtimes:
		r.stop()
		r.world.coordinator=null
	for v in views:
		if is_instance_valid(v): v.queue_free()
	if is_instance_valid(player): player.sprite.self_modulate.a=base_alpha
	hits.clear()
