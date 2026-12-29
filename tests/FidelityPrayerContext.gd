extends Node
## No network: captures the real provider envelope behind PrayerSession.
const Session:=preload("res://scripts/prayer/PrayerSession.gd")
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
class Capture:
	extends "res://tests/ScriptedTransport.gd"
	var wire_context:Dictionary={}
	func submit(ticket:Dictionary,snapshot:Dictionary,legal_tools:Array) -> void:
		var native:=Wire.request(snapshot,legal_tools)
		wire_context=JSON.parse_string(native.input[0].content)
		super.submit(ticket,snapshot,legal_tools)
var failures:=0
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1
func _ready()->void:
	_run.call_deferred()
func capture(book:Book,mode:="new")->Dictionary:
	var session:=Session.new()
	var adapter:=Capture.new()
	adapter.script_calls=[["weave",{}]]
	adapter.outcome="UNAVAILABLE" # stop immediately after observing request
	session.configure(adapter)
	add_child(session)
	session.enable(true)
	session.enter(book,1,"en")
	# Controlled capture fixture funds the real campaign request gate.
	if book.loadout_mode: GameManager.player_stats.materials=2000
	if mode!="new":check(session.pick_mode(mode),"selected reshape operation")
	check(session.submit("A golden spark toward enemies"),"real session submits captured transport request")
	var result:=adapter.wire_context.duplicate(true)
	check(adapter.valid_request and adapter.requests==1,"native wire serialized valid legal tools, exactly one offline call")
	await get_tree().process_frame
	session.queue_free()
	await get_tree().process_frame
	return result
func _run()->void:
	var legacy:=Book.new()
	legacy.reset(1,18027)
	legacy.enter(1)
	var first:=await capture(legacy)
	check(not first.has("campaign_loadout") and first.get("arena",{})=={
		"wave":1.0,"boss":false,"party":"One hero, ordinary weapons, one spell slot. Bring other helpers in this same spell.",
		"time":"60 ticks/s. Automatic or triggered casts share a cooldown."},"legacy wire arena dictionary retained exactly")
	var campaign:=Book.new()
	campaign.reset(2,18027)
	campaign.enable_loadout(true)
	campaign.enter(1)
	var empty:=await capture(campaign)
	var state:Dictionary=empty.get("campaign_loadout",{})
	check(state.get("slot_capacity")==6 and state.get("equipped_slots")==[] and state.get("selected_slot")==0,"empty six-slot truth in first provider wire")
	check("no ordinary weapons" in empty.get("arena",{}).get("party","") and "own cooldown" in empty.get("arena",{}).get("time",""),"campaign wire corrects ordinary guns and shared cooldown statement")
	check(campaign.take_starter() and campaign.restart_visit(),"actual free starter provides independent attack in slot 1")
	var source:Dictionary=Starter.compile().spell.data.source.duplicate(true)
	source.cast.trigger="weapon_hit"
	var reactive:=Compiler.compile(source)
	check(reactive.has("spell"),"actual second reactive spell compiles")
	if not reactive.has("spell"):
		get_tree().quit(1)
		return
	var offer:=campaign.issue(reactive.spell,1,Balance.new().evaluate(reactive.spell))
	var stats:={"materials":100}
	check(not offer.is_empty() and campaign.bind_slot(offer.id,1,false,stats) and campaign.restart_visit(),"second prayer binds through native offer path")
	var loaded:=await capture(campaign)
	state=loaded.get("campaign_loadout",{})
	var slots:Array=state.get("equipped_slots",[])
	check(slots.size()==2 and state.get("selected_slot")==2 and state.get("operation")=="new" and state.get("binding_action")=="append","truthful equipped count and selected slot in actual wire")
	if slots.size()==2:
		check(slots[0].slot==1 and slots[0].independent_attack and slots[1].slot==2 and slots[1].trigger=="weapon_hit" and not slots[1].independent_attack,"actual per-slot triggers distinguish independent and peer-reactive spells")
	check("another non-weapon_hit prayer" in state.get("weapon_hit","") and "reaction chains" in state.get("weapon_hit",""),"provider receives actual nonrecursive peer-hit limitations")
	check(campaign.select_slot(0),"select existing first prayer")
	var reshape:=await capture(campaign,"reshape")
	var edit:Dictionary=reshape.get("campaign_loadout",{})
	check(edit.get("operation")=="reshape" and edit.get("binding_action")=="replace_selected" and edit.get("selected_slot")==1 and edit.get("equipped_slots",[]).size()==2,"reshape wire preserves separate slot roles and selected recipient")
	get_tree().quit(1 if failures else 0)
