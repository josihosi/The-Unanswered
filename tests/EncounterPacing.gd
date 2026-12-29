extends Node
## Native rule fixture only. Scene/spawn integration is a separate test.
const Pace:=preload("res://scripts/campaign/EncounterPacing.gd")
const Maps:=preload("res://scripts/campaign/MapRules.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok:print("PASS ",label)
	else:
		failures+=1
		printerr("FAIL ",label)

func _ready() -> void:
	var phases:=["Opening","Pursuit","MEGAWAVE","Onslaught","Guardian"]
	var chapters:=["Initiation","Trials","Ordeal","Ascendance"]
	for wave in range(1,21):
		var phase:=posmod(wave-1,5)
		var ch:=floori(float(wave-1)/5.0)
		var mega:=phase==2
		var guardian:=phase==4
		var base_batch:=1+floori(float(wave)/7.0)+(1 if mega else 0)
		check(Pace.chapter(wave)==ch and Pace.chapter_name(wave)==chapters[ch],"four chapters exactly: %d"%wave)
		check(Pace.phase_name(wave)==phases[phase],"five-trial phase sequence: %d"%wave)
		check(not Pace.phase_hint(wave).is_empty() and not Pace.phase_hint(wave,true).is_empty(),"phase hints %d"%wave)
		check(Pace.ordinary_batch(wave)==(mini(base_batch,2) if guardian else base_batch),"normal pre-guardian/ordinary batch preserved %d"%wave)
		check(Pace.ordinary_batch(wave,false,true)==(1 if guardian else base_batch),"normal guardian reserve batch preserved %d"%wave)
		check(is_equal_approx(Pace.ordinary_interval_factor(wave),1.15 if guardian else (1.20 if mega else 1.0)),"normal base interval %d"%wave)
		check(is_equal_approx(Pace.ordinary_interval_factor(wave,false,true),2.2 if guardian else (1.20 if mega else 1.0)),"normal guardian warning interval exact %d"%wave)
		check(Pace.ordinary_batch(wave,true)==Pace.ordinary_batch(wave) and Pace.ordinary_batch(wave,true,true)==Pace.ordinary_batch(wave,false,true),"hard retains ordinary batch limits %d"%wave)
		var schedule:=Pace.burst_schedule(wave)
		var hard_schedule:=Pace.burst_schedule(wave,true)
		check(schedule.size()==(2 if mega else 0) and hard_schedule.size()==(3 if mega else 0),"only megawaves receive scheduled pulses %d"%wave)
		if not mega:
			check(Pace.pulse_status(wave,0)=="" and Pace.pulse_status(wave,0,true)=="","nonmega has no pulse display %d"%wave)
			continue
		var shortest:=int(Maps.duration("cloister",wave)*60)
		var baseline_interval:=ceili(Maps.spawn_interval("cloister",wave)*60.0)
		var revised_interval:=ceili(Maps.spawn_interval("cloister",wave)*60.0*Pace.ordinary_interval_factor(wave))
		var baseline_births:=floori(float(shortest-Pace.BIRTH_WARNING_TICKS)/baseline_interval)*base_batch
		var revised_births:=floori(float(shortest-Pace.BIRTH_WARNING_TICKS)/revised_interval)*base_batch
		var totals:=[]
		for hard in [false,true]:
			var planned:=0
			var last_release:=0
			var pulses:=Pace.burst_schedule(wave,hard)
			for pulse in pulses:
				check(pulse.warning_tick>last_release and pulse.release_tick-pulse.warning_tick==180,"positive independent 3s pulse warning wave%d hard=%s"%[wave,hard])
				check(pulse.release_tick+Pace.BIRTH_WARNING_TICKS<shortest,"native birth warning fits shortest realm wave%d hard=%s"%[wave,hard])
				check(pulse.count>0 and pulse.count<=55,"pulse requests bounded, real room handled by WaveManager wave%d"%wave)
				check(pulse.pattern in ["west","east","pincer"],"recognized edge pattern wave%d"%wave)
				check("MEGAWAVE" in Pace.pulse_status(wave,pulse.warning_tick,hard),"visible warning exactly at pulse warning tick")
				check("arriving" in Pace.pulse_status(wave,pulse.release_tick,hard),"release has visible arrival phase")
				planned+=pulse.count
				last_release=pulse.release_tick
			check("released" in Pace.pulse_status(wave,last_release+Pace.BIRTH_WARNING_TICKS,hard),"release display clears after last birth warning")
			totals.append(planned)
		check(schedule.front().pattern!=schedule.back().pattern and hard_schedule[1].pattern=="pincer","opposing normal edges and hard pincer %d"%wave)
		check(totals[1]>totals[0],"hard adds actual pressure requests %d"%wave)
		revised_births+=totals[0]
		check(absf(float(revised_births-baseline_births))/maxi(1,baseline_births)<=0.20,"normal mega requested births near baseline ±20%% %d"%wave)
	check(Pace.chapter(0)==0 and Pace.chapter(21)==3,"chapter range clamped safely")
	print("RESULT encounter pacing checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
