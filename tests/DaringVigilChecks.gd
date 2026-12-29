extends SceneTree
## Deterministic pure challenge boundary checks. Real E, movement, actual
## wave warning, damage and XP integration are verified in the native scene.
const Daring:=preload("res://scripts/campaign/DaringVigil.gd")
const SITE:=Vector2(640,390)
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1

func active(run:=1,wave:=8,tick:=100):
	var d:=Daring.new()
	d.reset(run)
	d.arm(run,wave,tick,0,SITE,SITE,true,true)
	return d

func step_to(d,ending:int,pos:Vector2,run:=1,wave:=8)->Dictionary:
	var event:Dictionary={}
	for tick in range(d.last_tick+1,ending+1):
		var next:Dictionary=d.advance(run,wave,tick,pos,true)
		if not next.is_empty():event=next
		if d.state!="active":break
	return event

func _initialize()->void:
	var d:=Daring.new()
	check(not d.can_arm(1,8,100,0,SITE,SITE,true,true),"uninitialized run cannot arm")
	check(d.reset(1) and not d.reset(1),"new run only resets once")
	check(not d.arm(1,8,100,0,SITE,SITE,false,true),"no actual warning means no opt-in")
	check(not d.arm(1,8,100,0,SITE,SITE,true,false),"dead player cannot arm")
	check(not d.arm(2,8,100,0,SITE,SITE,true,true),"wrong run cannot arm")
	check(not d.arm(1,-1,100,0,SITE,SITE,true,true),"invalid generation cannot arm")
	check(not d.arm(1,8,100,3,SITE,SITE,true,true),"invalid shrine index rejected")
	check(not d.arm(1,8,100,0,SITE,SITE+Vector2(72.01,0),true,true),"outside 72px cannot arm")
	check(d.arm(1,8,100,2,SITE,SITE+Vector2(72,0),true,true),"exact 72px boundary eligible, explicit arm only")
	check(d.state=="active" and d.shrine_index==2 and d.start_tick==100 and d.remaining(100)==360,"arm stores true identity and six seconds")
	check(not d.arm(1,8,100,1,SITE,SITE,true,true),"second E cannot restart active vigil")
	check(d.safe_side(100)==1 and d.sweep_remaining(100)==120 and d.safe_side(220)==1,"first east-safe telegraph ends at exact pulse")
	check(d.advance(1,8,100,SITE,true).is_empty() and d.elapsed(100)==0,"duplicate tick cannot advance or damage")
	check(step_to(d,219,SITE).is_empty() and d.sweeps_safe==0,"unsafe center before pulse does not damage")
	var first:=d.advance(1,8,220,SITE+Vector2(5.01,0),true)
	check(first.kind=="sweep_safe" and first.damage==0 and first.xp==0 and d.sweeps_safe==1,"first pulse strictly beyond +5px safe")
	check(d.advance(1,8,220,SITE,true).is_empty() and d.sweeps_safe==1,"same pulse cannot pay twice")
	check(d.safe_side(221)==-1 and d.sweep_remaining(221)==119,"second west-safe telegraph follows first")
	check(step_to(d,339,SITE).is_empty(),"no extra damage between exact pulses")
	var second:=d.advance(1,8,340,SITE+Vector2(-5.01,0),true)
	check(second.kind=="sweep_safe" and d.sweeps_safe==2 and second.xp==0,"second pulse strictly beyond -5px safe")
	check(d.safe_side(341)==0 and d.sweep_remaining(341)==0,"all sides safe after second pulse")
	check(step_to(d,459,SITE+Vector2(72,0)).is_empty() and d.state=="active" and d.remaining(459)==1,"359 ticks no reward, boundary radius still inside")
	var win:=d.advance(1,8,460,SITE,true)
	check(win.kind=="completed" and win.xp==6 and win.damage==0 and d.state=="completed","exact 360 tick success commits +6 XP intent")
	check(d.advance(1,8,461,SITE,true).is_empty() and d.cancel().is_empty(),"terminal success cannot repeat or be cancelled")
	check(not d.reset(1) and not d.arm(1,9,500,0,SITE,SITE,true,true),"same-run success cannot be reset or rearmed")
	check(d.reset(2) and d.state=="available","new run genuinely restores eligibility")
	check(not d.reset(1),"older run cannot refresh current authority")

	d=active()
	step_to(d,219,SITE)
	var fail:=d.advance(1,8,220,SITE+Vector2(5,0),true)
	check(fail.kind=="failed" and fail.reason=="unsafe_sweep" and fail.damage==7 and fail.xp==0,"exact +5px first boundary unsafe, one damage intent")
	check(d.advance(1,8,220,SITE,true).is_empty() and d.advance(1,8,460,SITE,true).is_empty(),"unsafe sweep cannot repeat damage or pay later XP")
	check(not d.reset(1) and not d.arm(1,9,500,0,SITE,SITE,true,true),"failed run cannot rearm")
	d=active()
	step_to(d,219,SITE)
	d.advance(1,8,220,SITE+Vector2(6,0),true)
	step_to(d,339,SITE)
	fail=d.advance(1,8,340,SITE+Vector2(-5,0),true)
	check(fail.kind=="failed" and fail.damage==7 and fail.xp==0,"exact -5px second boundary unsafe")
	d=active()
	fail=d.advance(1,8,101,SITE+Vector2(72.01,0),true)
	check(fail.reason=="left_well" and fail.damage==0 and fail.xp==0,"leaving circle forfeits bonus without tax")
	d=active()
	fail=d.advance(1,8,101,SITE,false)
	check(fail.reason=="death" and fail.damage==0 and fail.xp==0,"death fails without extra damage or XP")
	d=active()
	fail=d.advance(1,9,101,SITE,true)
	check(fail.reason=="stale_generation" and fail.damage==0 and fail.xp==0,"wave change fails stale generation")
	d=active()
	fail=d.advance(2,8,101,SITE,true)
	check(fail.reason=="stale_generation" and fail.damage==0,"run change fails stale generation")
	d=active()
	fail=d.advance(1,8,101,SITE,true,false)
	check(fail.reason=="transition" and fail.damage==0 and fail.xp==0,"ordinary transition forfeits only bonus")
	d=active()
	fail=d.advance(1,8,460,SITE,true)
	check(fail.reason=="clock_gap" and fail.damage==0 and fail.xp==0,"skipping frames cannot mint XP")
	d=active()
	fail=d.cancel("transition")
	check(fail.kind=="failed" and fail.damage==0 and fail.xp==0 and d.cancel().is_empty(),"explicit transition cancellation terminal and once-only")
	check(not d.reset(1) and not d.arm(1,9,101,0,SITE,SITE,true,true),"cancelled vow cannot rearm this run")
	d=active()
	fail=d.advance(1,8,101,Vector2.INF,true)
	check(fail.reason=="left_well" and fail.damage==0,"invalid position cannot preserve challenge")
	print("RESULT daring vigil pure checks=",checks," failures=",failures)
	quit(1 if failures else 0)
