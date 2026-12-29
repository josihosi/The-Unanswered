extends RefCounted
## Pure run-local optional shrine challenge. The caller supplies authoritative
## native generation, tick, location, warning and player state. This module
## never reads or mutates gameplay, wallet, ordinary shrine or spell state.
const RADIUS:=72.0
const DURATION:=360
const SWEEP_TICKS:=[120,240]
const DEADBAND:=5.0
const DAMAGE:=7
const XP:=6

var state:="available"
var run_id:=-1
var wave_id:=-1
var shrine_index:=-1
var site:=Vector2.ZERO
var start_tick:=-1
var last_tick:=-1
var sweeps_safe:=0
var reason:=""

func reset(next_run:int)->bool:
	# Restarting a view or interlude cannot refresh the same run's vow.
	if next_run<0 or next_run<=run_id:return false
	run_id=next_run
	wave_id=-1
	shrine_index=-1
	site=Vector2.ZERO
	start_tick=-1
	last_tick=-1
	sweeps_safe=0
	reason=""
	state="available"
	return true

func can_arm(run:int,wave:int,tick:int,index:int,world_site:Vector2,position:Vector2,warning:bool,alive:bool)->bool:
	return state=="available" and run_id>=0 and run==run_id and wave>=0 and tick>=0 and index>=0 and index<3 and warning and alive and world_site.is_finite() and position.is_finite() and position.distance_to(world_site)<=RADIUS

func arm(run:int,wave:int,tick:int,index:int,world_site:Vector2,position:Vector2,warning:bool,alive:bool)->bool:
	if not can_arm(run,wave,tick,index,world_site,position,warning,alive):return false
	wave_id=wave
	shrine_index=index
	site=world_site
	start_tick=tick
	last_tick=tick
	sweeps_safe=0
	reason=""
	state="active"
	return true

func elapsed(tick:int)->int:
	return 0 if start_tick<0 else clampi(tick-start_tick,0,DURATION)

func remaining(tick:int)->int:
	return DURATION-elapsed(tick)

func safe_side(tick:int)->int:
	# +1 east / -1 west. At the exact pulse tick the pre-impact side
	# remains visible; after the second sweep both halves are safe.
	if state!="active":return 0
	var age:=elapsed(tick)
	if age<=SWEEP_TICKS[0]:return 1
	if age<=SWEEP_TICKS[1]:return -1
	return 0

func sweep_remaining(tick:int)->int:
	if state!="active":return 0
	var age:=elapsed(tick)
	for pulse in SWEEP_TICKS:
		if age<=pulse:return int(pulse)-age
	return 0

func _event(kind:String,why:String,damage:=0,xp:=0)->Dictionary:
	return {"kind":kind,"reason":why,"damage":damage,"xp":xp,"sweeps_safe":sweeps_safe}

func _fail(why:String,damage:=0)->Dictionary:
	if state!="active":return {}
	# Terminal state first: a caller may synchronously process this
	# damage intent and trigger death, a transition or another signal.
	state="failed"
	reason=why
	return _event("failed",reason,damage)

func cancel(why:="transition")->Dictionary:
	return _fail(why)

func advance(run:int,wave:int,tick:int,position:Vector2,alive:bool,in_fight:=true)->Dictionary:
	if state!="active":return {}
	if run!=run_id or wave!=wave_id:return _fail("stale_generation")
	if not alive:return _fail("death")
	if not in_fight:return _fail("transition")
	if not position.is_finite() or position.distance_to(site)>RADIUS:return _fail("left_well")
	# The same native tick may be observed twice due to node ordering;
	# it cannot progress the clock or repeat a sweep.
	if tick<=last_tick:return {}
	if tick!=last_tick+1:return _fail("clock_gap")
	last_tick=tick
	var age:=tick-start_tick
	if age in SWEEP_TICKS:
		var side:=1 if age==SWEEP_TICKS[0] else -1
		# The exact center deadband (including its edges) is unsafe.
		if float(side)*(position.x-site.x)<=DEADBAND:return _fail("unsafe_sweep",DAMAGE)
		sweeps_safe+=1
		return _event("sweep_safe","")
	if age==DURATION:
		if sweeps_safe!=SWEEP_TICKS.size():return _fail("missing_sweep")
		# Single XP intent, with completion already committed.
		state="completed"
		reason=""
		return _event("completed","",0,XP)
	return {}
