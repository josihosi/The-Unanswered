extends Node
## Controlled native scheduler/indicator fixture. No full-run or model claim.
const Pace:=preload("res://scripts/campaign/EncounterPacing.gd")
var main
var waves
var director
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func clear_wave()->void:
	for item in waves.deadlines:
		if item.kind=="birth" and is_instance_valid(item.data.indicator):item.data.indicator.queue_free()
	waves.stop_wave()
	for e in GameManager.enemies.values():
		GameManager.enemies.erase(e.serial)
		e.queue_free()
func setup(wave:int,hard:=false)->void:
	clear_wave()
	GameManager.fidelity_mode=true
	GameManager.completed_maps=["cloister","foundry","observatory"] # control fixture only
	GameManager.selected_map="cloister"
	GameManager.selected_difficulty="hard" if hard else "normal"
	GameManager.reset()
	GameManager.wave=wave
	GameManager.begin_fight()
	main.player.global_position=director.CENTER
	director.start_run()
	director.begin_wave()
	waves.start_wave(Rect2(-10,-260,1300,1300))
	# Actual wave start created the ordinary scheduler too. Isolate pulses for
	# exact controlled time/position checks without faking a completed fight.
	check(waves.deadlines.any(func(d):return d.kind=="spawn"),"normal ordinary birth scheduler still active on wave start")
	waves.deadlines=waves.deadlines.filter(func(d):return d.kind!="spawn")
func at(tick:int)->void:
	waves.age=tick
	waves._deliver()
	director.tick(0.0)
func pending()->Array:
	return waves.deadlines.filter(func(d):return d.kind=="birth" and d.data.get("surge",-1)>=0)
func cues(id:String)->int:
	return AudioBus._fixture_events.filter(func(e):return e.id==id).size()
func pulse(p:Dictionary,hard:bool)->void:
	var before_audio:=cues("surge_warning")
	var before_warnings:int=waves.surge_warnings
	var before_enemies:int=GameManager.enemies.size()
	var before_births:int=waves.surge_birth_count
	at(p.warning_tick-1)
	check(waves.surge_warnings==before_warnings and pending().is_empty(),"not one early surge warning or birth")
	check(cues("surge_warning")==before_audio,"no audio before native warning")
	at(p.warning_tick)
	check(cues("surge_warning")==before_audio+1,"native warning requests distinct danger cue exactly once")
	check(waves.surge_warnings==before_warnings+1 and waves.active_surge_pattern()==p.pattern and GameManager.enemies.size()==before_enemies,"actual warning registered with fixed flank, no instantaneous spawn")
	check("MEGAWAVE" in director.encounter_label.text and ("Hard" if hard else "Normal") in director.chapter_label.text,"actual in-world chapter/difficulty/mega warning visible")
	at(p.release_tick-1)
	check(pending().is_empty(),"no birth indicators before actual three-second warning")
	at(p.release_tick)
	var births:=pending()
	check(births.size()==p.count and GameManager.enemies.size()==before_enemies,"actual release queues requested native birth warnings, not immediate enemies")
	var left:=0
	var right:=0
	for item in births:
		if is_equal_approx(item.data.pos.x,WavesMin()):left+=1
		if is_equal_approx(item.data.pos.x,WavesMax()):right+=1
		check(item.due==p.release_tick+51 and item.data.indicator.surge,"actual indicator carries surge-specific shape and inherited 51 tick warning")
	check((left==p.count if p.pattern=="west" else (right==p.count if p.pattern=="east" else left>0 and right>0 and left+right==p.count)),"actual positional births follow "+p.pattern+" pattern")
	at(p.release_tick+50)
	check(waves.surge_birth_count==before_births and GameManager.enemies.size()==before_enemies,"native birth warning is never shortened")
	at(p.release_tick+51)
	check(waves.surge_birth_count==before_births+p.count and GameManager.enemies.size()==before_enemies+p.count,"real enemies enroll after each surge warning")
	check(waves.active_surge_pattern()=="" and pending().is_empty(),"warning clears after actual native births")
func WavesMin()->float:return waves.ARENA_MIN.x+40.0
func WavesMax()->float:return waves.ARENA_MAX.x-40.0
func _run()->void:
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	waves=main.wave_manager
	director=main.director
	AudioBus.fixture_reset()
	setup(3)
	check(waves.deadlines.filter(func(d):return d.kind=="surge_warning").size()==2 and waves.deadlines.filter(func(d):return d.kind=="surge_batch").size()==2,"Normal actual wave schedules two real megawave pulses")
	check("Chapter 1/4" in director.chapter_label.text,"first actual chapter labeled")
	for p in Pace.burst_schedule(3):pulse(p,false)
	check(waves.surge_birth_count==8 and GameManager.enemies.size()==8,"normal first megawave actually delivers eight surge-born foes")
	setup(8,true)
	check(waves.deadlines.filter(func(d):return d.kind=="surge_warning").size()==3 and waves.deadlines.filter(func(d):return d.kind=="surge_batch").size()==3,"Hard actual wave schedules three distinct pulses")
	check("Chapter 2/4" in director.chapter_label.text,"second actual chapter labeled")
	for p in Pace.burst_schedule(8,true):pulse(p,true)
	check(waves.surge_birth_count==21 and GameManager.enemies.size()==21,"hard second chapter actual 21 surge births and pincer")
	setup(3,true)
	var first:Dictionary=Pace.burst_schedule(3,true)[0]
	for i in 54:waves._do_spawn(director.CENTER,waves.ENEMY_TYPES[0])
	at(first.warning_tick)
	waves.age=first.release_tick-1
	waves._prepare_spawn()
	check(GameManager.enemies.size()==54 and waves._campaign_room_after_pending()==0,"actual pending ordinary birth reserves final slot")
	at(first.release_tick)
	check(waves.surge_releases.back().queued==0 and pending().is_empty() and "arena full" in waves.surge_status(),"full arena clips warned pulse, no phantom births or false arrival claim")
	at(first.release_tick+51)
	check(GameManager.enemies.size()==55 and waves.surge_birth_count==0,"ordinary reserved birth reaches exact native 55 cap, no surge overflow")
	setup(5,true)
	check(waves.deadlines.filter(func(d):return d.kind.begins_with("surge")).is_empty() and waves.deadlines.any(func(d):return d.kind=="boss"),"hard guardian stays actual boss and reserve cadence, not megawave")
	var boss_tick:int=waves.deadlines.filter(func(d):return d.kind=="boss")[0].due
	var boss_audio:=cues("guardian_arrive")
	at(boss_tick-1)
	check(cues("guardian_arrive")==boss_audio,"guardian cue is not premature")
	at(boss_tick)
	check(cues("guardian_arrive")==boss_audio+1,"actual guardian warning requests distinct cue")
	waves.overtime=true
	waves._release_surge({"count":50,"pattern":"pincer","index":0,"release_tick":60})
	check(pending().is_empty() and waves.surge_releases.is_empty(),"no new surge births in guardian overtime")
	setup(3)
	var stale:int=waves._wave_id
	GameManager.begin_fight()
	check(stale!=GameManager.wave_id,"real next generation invalidates stale wave")
	at(1200)
	check(waves.surge_birth_count==0 and GameManager.enemies.is_empty(),"stale-generation surges cannot spawn in new trial")
	clear_wave()
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("RESULT encounter director checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
