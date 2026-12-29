extends RefCounted
## Pure native pacing rules. Existing WaveManager owns clocks, generations,
## caps, birth warnings, and combat. These are desired births, never overrides.
const CHAPTERS := ["Initiation","Trials","Ordeal","Ascendance"]
const PHASES := ["Opening","Pursuit","MEGAWAVE","Onslaught","Guardian"]
const TICKS_PER_SECOND := 60
const BIRTH_WARNING_TICKS := 51
const PULSE_WARNING_TICKS := 3*TICKS_PER_SECOND

static func chapter(wave:int) -> int:
	return clampi(floori(float(maxi(0,wave-1))/5.0),0,3)

static func chapter_name(wave:int) -> String:
	return CHAPTERS[chapter(wave)]

static func _phase_index(wave:int) -> int:
	return posmod(clampi(wave,1,20)-1,5)

static func phase_name(wave:int) -> String:
	return PHASES[_phase_index(wave)]

static func phase_hint(wave:int, hard:=false) -> String:
	match _phase_index(wave):
		0: return "Establish your vigil · learn the realm"
		1: return "Pursuers converge · keep moving"
		2: return "Three warned surges · watch both flanks" if hard else "Two warned surges · clear a path"
		3: return "Armored ranks and realm specialists · read their warnings"
		_: return "Guardian · reinforcements thin when it appears"

static func ordinary_interval_factor(wave:int,hard:=false,guardian_warning:=false) -> float:
	var p:=_phase_index(wave)
	# Exact inherited normal guardian timing. No extra hard pulses on a guardian.
	if p==4: return 2.2 if guardian_warning else 1.15
	if p==2: return 1.23 if hard else 1.20
	# Hard pursuit/onslaught are pattern changes, with only a mild cadence nudge.
	if hard and p in [1,3]: return 0.94
	return 1.0

static func ordinary_batch(wave:int,hard:=false,guardian_warning:=false) -> int:
	# Preserve the legacy campaign's normal batch and guardian reserve.
	# Hard additional pressure is supplied by pulses/ecology, not a doubled batch.
	var batch:=1+floori(float(clampi(wave,1,20))/7.0)
	var p:=_phase_index(wave)
	if p==2: batch+=1
	if p==4: return 1 if guardian_warning else mini(batch,2)
	return batch

static func burst_schedule(wave:int,hard:=false) -> Array:
	if _phase_index(wave)!=2: return []
	var ch:=chapter(wave)
	# Relative 60Hz wave tick schedule. At release, call the ordinary native
	# spawn-preparation path, including its 51-tick birth warning. WaveManager
	# must clip desired count to remaining room (including pending births), omit
	# overdue/skipped waves, and never reserve a pulse beyond the actual deadline.
	# "west"/"east" are opposing arena-edge sectors, not literal coordinates;
	# "pincer" alternates those sectors for successive pending births.
	var first:="west" if ch%2==0 else "east"
	var second:="east" if first=="west" else "west"
	var release_seconds:Array=[7,17,27] if hard else [8,20]
	var patterns:Array=[first,"pincer",second] if hard else [first,second]
	var result:=[]
	for i in release_seconds.size():
		var release:int=release_seconds[i]*TICKS_PER_SECOND
		result.append({"warning_tick":release-PULSE_WARNING_TICKS,
			"release_tick":release,"count":(5 if hard else 4)+ch*2,
			"pattern":patterns[i]})
	return result

static func pulse_status(wave:int,age:int,hard:=false) -> String:
	var schedule:=burst_schedule(wave,hard)
	if schedule.is_empty(): return ""
	for i in schedule.size():
		var pulse:Dictionary=schedule[i]
		var direction:String="both flanks" if pulse.pattern=="pincer" else pulse.pattern+" flank"
		if age<pulse.warning_tick:
			return "Surge %d/%d in %ds · %s"%[i+1,schedule.size(),ceili(float(pulse.release_tick-age)/TICKS_PER_SECOND),direction]
		if age<pulse.release_tick:
			return "MEGAWAVE %d/%d · %s in %.1fs"%[i+1,schedule.size(),direction,float(pulse.release_tick-age)/TICKS_PER_SECOND]
		if age<pulse.release_tick+BIRTH_WARNING_TICKS:
			return "MEGAWAVE %d/%d · %s arriving!"%[i+1,schedule.size(),direction]
	return "Surge waves released · survive"
