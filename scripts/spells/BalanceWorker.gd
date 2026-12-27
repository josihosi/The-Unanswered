extends RefCounted
## Main-thread owner of one cancellable pure calculation. Never communicate
## with gameplay from the worker, even to report progress.
const Balance := preload("res://scripts/spells/SpellBalancer.gd")
const Upgrades := preload("res://scripts/spells/UpgradeDraft.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
var _thread: Thread
var _balance := Balance.new()
var _task := {}
var _next := {}

# Only a finished card proof is reusable. The live visit must still
# generate the hand and stamp every choice, even on an exact hit.
func preparing(context: Dictionary) -> bool:
	if context.is_empty() or _thread==null or not _task.get("request",{}).has("prepare"): return false
	var snapshot := context.duplicate()
	snapshot.stamp = []
	return snapshot==_task.request.prepare

func completed_trials() -> int:
	return 0 if _balance.token.requested() else _balance.token.completed()

func submit(ticket: Dictionary, request: Dictionary) -> void:
	if preparing(request.get("upgrade",{})):
		# The same worker owns both caches. Drain its unfinished checks
		# before stamping on the next job, never access them concurrently.
		_task = {}
	else:
		cancel()
	_next = {"ticket":ticket.duplicate(),"request":request}
	_start()

func _start() -> void:
	if _thread != null or _next.is_empty(): return
	_task = _next
	_next = {}
	_balance.reset_cancel()
	_thread = Thread.new()
	var err := _thread.start(_calculate.bind(_task.request))
	if err != OK:
		_thread = null
		_task.failure = true

func _calculate(request: Dictionary) -> Dictionary:
	if request.has("prepare"):
		Upgrades.generate(request.prepare,_balance,false)
		return {}
	if request.has("upgrade"): return Upgrades.generate(request.upgrade,_balance)
	var proof := _balance.evaluate(request.spell)
	if proof.get("code") != "OUTLIER": return proof
	# A single, deterministic weaker proposal is returned as a suggestion
	# only. It must be selected by a new validated edit before it can bind.
	var d: Dictionary = request.spell.data.source.duplicate(true)
	var deltas := []
	for i in d.payloads.size():
		for e in d.payloads[i].effects:
			if e.kind not in ["damage","slow","burn","push","pull","heal"]: continue
			var old: int = e.amount
			e.amount = maxi(1,floori(old*0.75))
			if e.kind == "slow": e.amount = maxi(10,e.amount-e.amount%5)
			if old!=e.amount: deltas.append([i+1,e.kind,old,e.amount])
	if deltas.is_empty() or _balance.token.requested(): return proof
	var alternative := Compiler.compile(d,true,request.prior)
	if not alternative.has("spell"): return proof
	if not _balance.evaluate(alternative.spell).ok: return proof
	var result := proof.duplicate()
	result.weaker = {"changes":deltas,"power":alternative.bounds.power}
	return result

func poll() -> Dictionary:
	if _task.get("failure",false):
		var ticket: Dictionary = _task.ticket
		_task = {}
		return {"ticket":ticket,"result":{"ok":false,"code":"WORKER"}}
	if _thread==null or _thread.is_alive(): return {}
	var output = _thread.wait_to_finish()
	var item := _task
	_thread = null
	_task = {}
	_start()
	if item.is_empty(): return {}
	if not output is Dictionary: output = {"ok":false,"code":"WORKER"}
	return {"ticket":item.ticket,"result":output}

func cancel() -> void:
	_next = {}
	_task = {}
	if _thread != null: _balance.token.cancel()

func shutdown() -> void:
	cancel()
	if _thread!=null:
		_thread.wait_to_finish()
		_thread=null
