extends Node
## Native real compiled evade in disposable practice, no inference or rewards.
const V:=preload("res://tests/CompositionSamples.gd")
const X:=preload("res://tests/Expressions.gd")
const Room:=preload("res://scripts/prayer/SpellTrial.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
const Lines:=preload("res://scripts/prayer/DeityLines.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func _run()->void:
	GameManager.fidelity_mode=true
	Ui.language="en"
	var offer:=X.compose(V.piece("field","follow_owner",V.PASSIVE,{"options":[{"kind":"evade","distance":120}],"aim":"radial","duration":"brief"}))
	check(offer.ok,"native compiled escape prayer")
	if not offer.ok:
		get_tree().quit(1)
		return
	var room:=Room.new()
	add_child(room)
	room.start(offer.review,18027,200.0,true)
	room.set_physics_process(false)
	room.world.foes.clear()
	room.runtime.invoke()
	room.advance_tick(Vector2.ZERO,Vector2.RIGHT)
	check(room.runtime.unavailable_reason=="no_route" and room.runtime.stats.casts==0 and room.runtime.ready_at==0,"actual empty escape stays uncast and uncharged")
	check(room._waiting=="no_route" and "safe escape route" in room._status.text,"actual practice status explains no-route without invalid dictionary lookup")
	Ui.language="ru"
	room._status_line()
	check("безопасный путь" in room._status.text,"localized actual no-route practice status")
	Ui.language="en"
	check("fewer nearby hazards"==Lines._guard("crowd_limit") and "a fresh recovery window"==Lines._guard("recovery_window"),"other existing runtime unavailable reasons have valid presentation labels")
	room.world.add(1,room.world.caster+Vector2(50,0))
	room.runtime.invoke()
	for i in 12:room.advance_tick(Vector2.ZERO,Vector2.RIGHT)
	check(room.runtime.stats.casts>0 and room._waiting!="no_route" and room.runtime.stats.travel>0,"actual safe-route recovery casts without stale waiting label")
	room.stop()
	room.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
