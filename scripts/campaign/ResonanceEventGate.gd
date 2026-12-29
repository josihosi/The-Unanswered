extends RefCounted
## Campaign-only join of actual bridge receipts to their already committed
## native payment events. This never approves, spends, edits or replays a spell.
const MAX_SLOTS:=6
const MAX_FRAME_PAYMENTS:=256
const SLOT_PACKET_OFFSET:=1000000
var generation:int
var tick:=-1
var _paid:Dictionary={}
var _taken:Dictionary={}
var _closed:=false

func _init(wave_generation:int)->void:
	generation=wave_generation

func begin_frame(wave_generation:int,frame_tick:int)->bool:
	if _closed or wave_generation!=generation or frame_tick<=tick:return false
	tick=frame_tick
	_paid.clear()
	_taken.clear()
	return true

func _valid(wave_generation:int,frame_tick:int,slot:int)->bool:
	return not _closed and tick>=0 and wave_generation==generation and frame_tick==tick and slot>=0 and slot<MAX_SLOTS

func key(slot:int,packet:int,serial:int)->Vector3i:
	return Vector3i(slot,packet,serial)

func capture_payment(wave_generation:int,frame_tick:int,slot:int,receipt:Dictionary)->bool:
	if not _valid(wave_generation,frame_tick,slot) or _paid.size()>=MAX_FRAME_PAYMENTS:return false
	if not receipt.get("accepted",false) or receipt.get("credit","")!="spell" or receipt.get("applied",0.0)<=0.0:return false
	var serial:int=receipt.get("serial",0)
	var packet:int=int(receipt.get("packet",-1))-slot*SLOT_PACKET_OFFSET
	var source:int=int(receipt.get("source",-1))-slot*SLOT_PACKET_OFFSET
	if serial<=0 or packet<0 or source<0:return false
	var at:=key(slot,packet,serial)
	if _paid.has(at):return false
	_paid[at]={"amount":float(receipt.applied),"source":source,"killed":bool(receipt.get("killed",false))}
	return true

func direct_payment(wave_generation:int,frame_tick:int,slot:int,event:Dictionary,require_kill:bool)->bool:
	if not _valid(wave_generation,frame_tick,slot):return false
	if event.get("kind","")!="payment" or event.get("secondary",true) or event.get("periodic",true) or event.get("killed",not require_kill)!=require_kill or event.get("amount",0.0)<=0.0:return false
	var at:=key(slot,int(event.get("packet",-1)),int(event.get("target",0)))
	if not _paid.has(at) or _taken.has(at):return false
	var receipt:Dictionary=_paid[at]
	if receipt.killed!=require_kill or receipt.source!=event.get("id",-1) or not is_equal_approx(receipt.amount,float(event.amount)):return false
	_taken[at]=true
	return true

func stop()->void:
	_closed=true
	_paid.clear()
	_taken.clear()
