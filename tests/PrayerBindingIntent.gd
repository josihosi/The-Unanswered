extends Node
## Offline controlled offer boundary: actual compilation, proof, book.issue,
## session selection/counter/continue and binding. No provider result invented.
const Session:=preload("res://scripts/prayer/PrayerSession.gd")
const Scripted:=preload("res://tests/ScriptedTransport.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
var session
var panel
var book
var balance:=Balance.new()
var failures:=0
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _ready()->void: call_deferred("_run")
func offer(spell)->bool:
	if not session._capture_binding(): return false
	var receipt:Dictionary=book.issue(spell,session.revision+1,balance.evaluate(spell))
	if receipt.is_empty(): return false
	session.revision+=1
	session.offers.append(receipt)
	session._offer_origins.append("offline fixture")
	session._offer_plans.append({})
	session._remember_binding()
	session.selected=session.offers.size()-1
	# Same final comparison transition as the real offer callback.
	session.phase="offered"
	session.mode="counter"
	session.changed.emit()
	return true
func _run()->void:
	GameManager.fidelity_mode=true
	GameManager.reset()
	book=GameManager.book
	book.enter(1)
	GameManager.player_stats.materials=2000
	# Use the actual prayer panel for confirmation; the synthetic offer is
	# generated at a controlled authority boundary, never by a fake model.
	panel=load("res://scenes/PrayerPanel.tscn").instantiate()
	add_child(panel)
	var footer:=HBoxContainer.new()
	add_child(footer)
	footer.add_child(Button.new())
	footer.add_child(Button.new())
	panel.attach_actions(footer)
	session=panel.session
	session.configure(Scripted.new())
	panel.open()
	check(session.authored_starter() and session.another_prayer(),"starter is bound before testing reshape")
	var source:Dictionary=Starter.compile().spell.data.source.duplicate(true)
	source.drawings[0].palette="jade"
	var changed:=Compiler.compile(source)
	check(changed.has("spell"),"changed prayer compiles")
	if not changed.has("spell"): get_tree().quit(1);return
	var previous_id:String=book.equipped.data.id
	check(session.pick_mode("reshape") and offer(changed.spell),"reshape offer enters counter mode")
	check(session.mode=="counter" and session.requires_replacement() and session.replacement_slot()==0,"offer retains original reshape destination")
	check(not session.select_loadout(0),"visible offer target is locked")
	check(session.pick_mode("new") and offer(Starter.compile().spell),"second comparison is a genuine new wish")
	check(not session.requires_replacement(),"new offer at partial capacity appends")
	check(session.select(0) and session.requires_replacement(),"comparison restores original reshape destination")
	check(session._capture_binding(),"counter preserves selected original offer intent")
	session.mode="continue"
	check(session._capture_binding() and session._active_binding.replace,"delivery retry keeps replacement")
	session.mode="reply"
	check(session._capture_binding() and session._active_binding.slot==0,"clarification keeps replacement slot")
	session.mode="counter"
	var wallet:int=GameManager.player_stats.materials
	check(not session.bind(false) and book.equipped.data.id==previous_id and GameManager.player_stats.materials==wallet,"unconfirmed reshape cannot spend or replace")
	var bind_button:Button=panel.find_child("Bind",true,false)
	check(is_instance_valid(bind_button) and "Replace slot 1" in bind_button.text,"actual offer UI names replacement destination")
	var id:String=session.current_offer().id
	if is_instance_valid(bind_button): bind_button.pressed.emit()
	check(panel.confirm_id==id and book.equipped.data.id==previous_id and GameManager.player_stats.materials==wallet,"actual first replace click asks for confirmation without spending")
	panel._bind(id)
	check(panel.confirm_id==id and book.equipped.data.id==previous_id,"queued duplicate Bind cannot confirm replacement")
	var confirm_button:Button=panel.find_child("Replace",true,false)
	check(is_instance_valid(confirm_button),"separate replacement confirmation button exists")
	if is_instance_valid(confirm_button): confirm_button.pressed.emit()
	check(book.all_spells().size()==1 and book.equipped.data.id==changed.spell.data.id,"confirmed partial-capacity reshape replaces exactly one slot")
	check(session.another_prayer() and session.pick_mode("new") and offer(Starter.compile().spell),"new offer after reshape")
	check(not session.requires_replacement() and session.bind(false) and book.all_spells().size()==2,"true new prayer appends without replacement")
	for i in 4:
		check(session.another_prayer() and session.pick_mode("new") and offer(Starter.compile().spell) and session.bind(false),"fill new slot")
	check(book.all_spells().size()==6 and session.another_prayer(),"full arsenal")
	check(session.select_loadout(2) and session.pick_mode("new") and offer(changed.spell),"full new offer targets chosen replacement")
	check(session.requires_replacement() and session.replacement_slot()==2 and not session.select_loadout(4),"full offer cannot silently retarget")
	var before:Array=book.all_spells().map(func(p):return p.data.id)
	check(not session.bind(false) and session.bind(true),"full arsenal requires explicit confirmation")
	var after:Array=book.all_spells().map(func(p):return p.data.id)
	check(after.size()==6 and after[2]==changed.spell.data.id and after[2]!=before[2],"selected full slot replaced")
	var unchanged:=true
	for i in before.size():
		if i!=2 and before[i]!=after[i]: unchanged=false
	check(unchanged,"all other full slots unchanged")
	session.close()
	get_tree().quit(1 if failures else 0)
