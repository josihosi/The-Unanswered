extends SceneTree
## Pure boundary checks with synthetic receipt shapes. Actual compiled native
## trigger/effect integration is tested separately by MoonFerryNative.
const Gate:=preload("res://scripts/campaign/ResonanceEventGate.gd")
var failures:=0
func check(ok:bool,what:String)->void:
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func receipt(slot:=0,amount:=4.0,credit:="spell",accepted:=true,killed:=true,serial:=9,packet:=21,source:=17)->Dictionary:
	return {"accepted":accepted,"credit":credit,"applied":amount,"killed":killed,"serial":serial,"packet":packet+slot*Gate.SLOT_PACKET_OFFSET,"source":source+slot*Gate.SLOT_PACKET_OFFSET}
func event(amount:=4.0,secondary:=false,periodic:=false,killed:=true,serial:=9,packet:=21,source:=17)->Dictionary:
	return {"kind":"payment","amount":amount,"secondary":secondary,"periodic":periodic,"killed":killed,"target":serial,"packet":packet,"id":source}
func _initialize()->void:
	var gate:=Gate.new(7)
	check(gate.begin_frame(7,100),"valid current generation frame")
	check(not gate.begin_frame(6,101) and not gate.begin_frame(7,100),"stale generation and duplicate frame rejected")
	check(not gate.capture_payment(7,100,0,receipt(0,0.0)),"zero loss rejected")
	check(not gate.capture_payment(7,100,0,receipt(0,4.0,"ally")),"ally credit rejected")
	check(not gate.capture_payment(7,100,0,receipt(0,4.0,"spell",false)),"unaccepted payment rejected")
	check(gate.capture_payment(7,100,0,receipt(0,4.0,"spell",true,false)),"nonlethal actual bridge receipt captured")
	check(not gate.direct_payment(7,100,0,event(4,false,false,false),true),"Moon Ferry cannot use nonlethal receipt")
	check(not gate.direct_payment(7,100,0,event(4,true,false,false),false),"Last Address rejects secondary nonlethal payment")
	check(not gate.direct_payment(7,100,0,event(4,false,true,false),false),"Last Address rejects periodic nonlethal payment")
	check(not gate.direct_payment(7,100,0,event(5,false,false,false),false),"Last Address requires matching paid amount")
	check(not gate.direct_payment(7,100,0,event(4,false,false,true),false),"Last Address rejects lethal event")
	check(gate.direct_payment(7,100,0,event(4,false,false,false),false),"matching actual nonlethal primary receipt accepted once")
	check(not gate.direct_payment(7,100,0,event(4,false,false,false),false),"nonlethal proof cannot replay")
	check(gate.capture_payment(7,100,1,receipt(1)),"actual slot-specific lethal bridge receipt accepted")
	check(not gate.capture_payment(7,100,1,receipt(1)),"duplicate receipt rejected")
	check(not gate.direct_payment(7,100,0,event(),true),"same packet from wrong/lethal-mismatched slot rejected")
	check(not gate.direct_payment(7,100,1,event(4,false,false,true,8),true),"wrong target serial rejected")
	check(not gate.direct_payment(7,100,1,event(4,false,false,true,9,21,18),true),"wrong originating source rejected")
	check(not gate.direct_payment(7,100,1,event(5),true),"amount must match actual receipt")
	check(not gate.direct_payment(7,100,1,event(4,true),true),"redistributed secondary payment rejected")
	check(not gate.direct_payment(7,100,1,event(4,false,true),true),"periodic tick rejected")
	check(not gate.direct_payment(7,100,1,event(4,false,false,false),true),"nonlethal event mismatches lethal receipt")
	check(gate.direct_payment(7,100,1,event(),true),"matching primary lethal native payment accepted once")
	check(not gate.direct_payment(7,100,1,event(),true),"cannot replay native event")
	check(gate.begin_frame(7,101) and not gate.direct_payment(7,101,1,event(),true),"previous-frame receipt not reusable")
	gate.stop()
	check(not gate.begin_frame(7,102) and not gate.capture_payment(7,101,1,receipt(1)),"stop permanently retires wave authority")
	quit(1 if failures else 0)
