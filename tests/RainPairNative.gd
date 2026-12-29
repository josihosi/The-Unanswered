extends "res://tests/MoonFerryNative.gd"
## Matched native automatic delivery comparison. Only Rain Bead's compiled
## projectile speed differs; no fake status, receipt, drop or manual invocation.
const SPEEDS:=[600,720,900]
const CASES:=[
	{"distance":45.0,"speed":80.0,"rain_first":true},
	{"distance":65.0,"speed":115.0,"rain_first":false},
	{"distance":100.0,"speed":65.0,"rain_first":true},
	{"distance":160.0,"speed":80.0,"rain_first":false},
	{"distance":220.0,"speed":115.0,"rain_first":true},
	{"distance":280.0,"speed":65.0,"rain_first":false},
	{"distance":340.0,"speed":80.0,"rain_first":true},
	{"distance":400.0,"speed":115.0,"rain_first":false},
	{"distance":440.0,"speed":65.0,"rain_first":true},
	{"distance":240.0,"speed":0.0,"rain_first":true},
]

func pair(rain_speed:int,sample:Dictionary)->Dictionary:
	var rain_name:="rain_"+str(rain_speed)
	var rain_slot:int=0 if sample.rain_first else 1
	var attack_slot:int=1-rain_slot
	var names:Array=[rain_name,"automatic_sun"] if sample.rain_first else ["automatic_sun",rain_name]
	if not await prepare(names):
		check(false,"native bindings rejected for "+str(rain_speed))
		return {}
	var e=spawn(10.0,sample.speed,Vector2(sample.distance,0))
	var id:int=e.serial
	var wallet:int=GameManager.player_stats.materials
	var xp:int=GameManager.player_stats.xp
	var res=group.resonance
	var slow_tick:=-1
	var kill_tick:=-1
	var actual_moving_slow_at_kill:=false
	var lethal_amount:=0.0
	for tick in 180:
		# No invocation whatsoever: both original source triggers are auto.
		sim()
		if slow_tick<0:
			for event in group.runtimes[rain_slot].events:
				if event.get("kind","")=="slow" and event.get("target",0)==id:
					slow_tick=GameManager.active_tick
					break
		for event in group.runtimes[attack_slot].events:
			if event.get("kind","")=="payment" and event.get("target",0)==id and event.get("killed",false):
				kill_tick=GameManager.active_tick
				lethal_amount=float(event.amount)
				actual_moving_slow_at_kill=rain_slot in res.moving_slow.get(id,[])
				break
		if kill_tick>=0 or not GameManager.enemies.has(id):break
	var before_transport:Dictionary={"damage":GameManager.player_stats.total_damage,"xp":GameManager.player_stats.xp-xp,"kills":GameManager.player_stats.total_kills,"wallet":GameManager.player_stats.materials-wallet,"drops":GameManager.material_drops.size()}
	var reserved:int=res.stats.ferry_reserved
	check(kill_tick>=0 and lethal_amount==10.0 and before_transport.damage==10.0 and before_transport.xp==3 and before_transport.kills==1 and before_transport.wallet==2 and before_transport.drops==2,"exact native lethal damage/XP/kill/direct reward/drop births preserved: "+str(rain_speed)+"/"+str(sample.distance))
	check(group.runtimes[rain_slot].spell.trigger=="auto" and group.runtimes[attack_slot].spell.trigger=="auto","automatic-only native pair")
	if reserved>0:
		check(actual_moving_slow_at_kill and slow_tick>=0 and slow_tick<kill_tick,"reserved ferry follows earlier actual slow and pre-hit moving slowdown")
	if sample.speed==0.0:check(reserved==0,"stationary target cannot activate Moon Ferry")
	# Let the original drop travel/claim through its actual native path.
	frames(32)
	var moved:int=res.stats.ferry_moved
	check(reserved in [0,1] and moved in [0,1] and moved<=reserved,"bounded existing-drop physical ferry")
	var result:Dictionary={"speed":rain_speed,"distance":sample.distance,"enemy_speed":sample.speed,"rain_first":sample.rain_first,"slow_tick":slow_tick,"kill_tick":kill_tick,"slow_before_kill":slow_tick>=0 and slow_tick<kill_tick,"moving_slow_at_kill":actual_moving_slow_at_kill,"reserved":reserved,"moved":moved,"ferry_pixels":res.stats.ferry_pixels,"wallet_before_transport":before_transport.wallet,"drops_before_transport":before_transport.drops}
	print("RAIN_PAIR ",result)
	return result

func _run()->void:
	objects=Node2D.new()
	objects.name="GameObjects"
	add_child(objects)
	var sun:Dictionary=Starter.compile("sunshard").spell.data.source.duplicate(true)
	check(Starter.compile("rain_bead").spell.data.source.bodies[0].path.speed==900,"shipped authored utility uses independently verified fast delivery")
	check(fixture("automatic_sun",sun),"unchanged automatic Sunshard actual compile and native 12-sample proof")
	for candidate in SPEEDS:
		var source:Dictionary=Starter.compile("rain_bead").spell.data.source.duplicate(true)
		source.bodies[0].path.speed=candidate
		var name:="rain_"+str(candidate)
		var ok:=fixture(name,source)
		check(ok,"Rain speed "+str(candidate)+" actual compile and native 12-sample proof")
		if ok:
			var proof:Dictionary=fixtures[name].report
			check(proof.get("ok",false) and proof.get("damage",0)==0 and proof.get("slow",0)>0,"Rain speed "+str(candidate)+" positive measured slow, zero damage")
	if fixtures.size()!=4 or failures>0:get_tree().quit(1);return
	var aggregate:Dictionary={}
	for candidate in SPEEDS:
		var counts:={"pairs":0,"slow_before":0,"moving_slow_at_kill":0,"reserved":0,"moved":0,"near_reserved":0,"far_reserved":0,"stationary_reserved":0}
		for sample in CASES:
			var result:=await pair(candidate,sample)
			if result.is_empty():continue
			counts.pairs+=1
			counts.slow_before+=int(result.slow_before_kill)
			counts.moving_slow_at_kill+=int(result.moving_slow_at_kill)
			counts.reserved+=int(result.reserved)
			counts.moved+=int(result.moved)
			if sample.speed==0.0:counts.stationary_reserved+=int(result.reserved)
			elif sample.distance<120.0:counts.near_reserved+=int(result.reserved)
			else:counts.far_reserved+=int(result.reserved)
		aggregate[str(candidate)]=counts
		print("RAIN_SUMMARY ",candidate," ",counts)
		check(counts.pairs==CASES.size(),"all matched cases executed for "+str(candidate))
	check(aggregate["900"].far_reserved>aggregate["600"].far_reserved,"faster native Rain improves qualifying far-pair resonance")
	if group!=null:group.stop()
	for child in objects.get_children():child.queue_free()
	await get_tree().process_frame
	print("RESULT automatic Rain comparison checks=",checks," failures=",failures," aggregate=",aggregate)
	get_tree().quit(1 if failures else 0)
