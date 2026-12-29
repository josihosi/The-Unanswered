extends Node
## Native provider authority probe. It counts dispatches; never sends HTTP,
## never fabricates a generated response. Proof bindings/wallet changes are
## deliberately controlled fixtures, not natural campaign earnings or offers.
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Session:=preload("res://scripts/prayer/PrayerSession.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
class Probe:
	extends "res://scripts/prayer/ModelAdapter.gd"
	var attempted:=0
	var cancelled:=0
	var last_ticket:Dictionary={}
	func capabilities()->Dictionary:
		return {"configured":true,"enabled":enabled,"verified":false}
	func submit(ticket:Dictionary,_snapshot:Dictionary,_legal:Array)->void:
		attempted+=1
		last_ticket=ticket.duplicate(true)
	func cancel(ticket:Dictionary)->void:
		if not ticket.is_empty():cancelled+=1
	func replay()->void:
		completed.emit(last_ticket,{"status":"UNAVAILABLE","usage":{"input_tokens":11,"output_tokens":2}})

var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func _ready()->void:_run.call_deferred()
func frames(n:=4)->void:
	for i in n:await get_tree().process_frame
func _bound(book:Book,spell:Variant,report:Dictionary,edit:int)->bool:
	var receipt:Dictionary=book.issue(spell,edit,report)
	return not receipt.is_empty() and book.bind_slot(receipt.id,edit,false,GameManager.player_stats)

func _run()->void:
	GameManager.fidelity_mode=true
	var book:=Book.new()
	book.reset(12,18027)
	book.enable_loadout()
	book.enter(1)
	var session:=Session.new()
	var probe:=Probe.new()
	session.configure(probe)
	add_child(session)
	session.enter(book,1,"en")
	session.enable(true)
	GameManager.player_stats.materials=0
	check(session.can_afford_request() and session.request_affordability().price==0,"first generated request genuinely free")
	check(session.submit("A golden spark toward enemies") and probe.attempted==1,"free request dispatches exactly once")
	session.cancel()
	var spell=Starter.compile("sunshard").spell
	var report:=Balance.new().evaluate(spell)
	check(_bound(book,spell,report,1) and GameManager.player_stats.materials==0 and book.binding_price()==24,"controlled proof binding pays zero and next actual price is 24")
	check(book.restart_visit(),"fresh second-prayer edit")
	session.enter(book,2,"en")
	session.enable(true)
	GameManager.player_stats.materials=4
	var quote:=session.request_affordability()
	check(quote.status=="unaffordable" and quote.price==24 and quote.available==4 and quote.shortfall==20 and not session.can_afford_request(),"wallet4 versus binding24 exposes exact shortfall")
	var before:int=probe.attempted
	var decisions:int=session.decisions
	check(not session.submit("A second spark") and session.notice=="UNAFFORDABLE","programmatic new request refused before provider")
	check(probe.attempted==before and session.decisions==decisions and GameManager.player_stats.materials==4,"no attempt, decisions, or offerings consumed")
	check(session.pick_mode("reshape"),"selected reshape remains an explicit mode")
	check(not session.submit("Make the spark colder") and probe.attempted==before,"reshape also refuses unaffordable dispatch")
	# Preserve exact captured quote for a resumed draft. Controlled counter
	# increment represents a changed price; no negative balance or state issue.
	GameManager.player_stats.materials=24
	check(session.pick_mode("new") and session._capture_binding(),"quote captured at price24")
	session.mode="continue"
	session.phase="failed"
	session._resume={"delivery":true}
	book._generated=2
	GameManager.player_stats.materials=100
	check(session.request_affordability().status=="stale" and not session.retry_delivery() and probe.attempted==before,"changed price invalidates delivery retry before provider even with wallet")
	book._generated=1
	check(session.pick_mode("new"),"start fresh after controlled stale draft")
	GameManager.player_stats.materials=24
	check(session.submit("An affordable spark") and probe.attempted==before+1,"wallet equal to price admits one provider call")
	var cancelled_before:=probe.cancelled
	GameManager.player_stats.materials=4
	await frames()
	check(session.phase=="failed" and session.notice=="UNAFFORDABLE" and probe.cancelled>cancelled_before,"lost affordability cancels actual outstanding native transport")
	probe.replay()
	await frames()
	check(probe.attempted==before+1 and session.phase=="failed","late cancelled response cannot dispatch more calls or produce an offer")
	# Direct boundary exercise: queued next decision with an otherwise valid
	# captured quote but a newly depleted wallet.
	check(session.pick_mode("new"),"fresh mode for controlled dispatch boundary")
	GameManager.player_stats.materials=24
	check(session._capture_binding(),"capture affordable pending quote")
	session.phase="composing"
	session._ticket={}
	session._turn_deadline=Time.get_ticks_msec()+100000
	GameManager.player_stats.materials=4
	session._next()
	check(probe.attempted==before+1 and session.phase=="failed" and session.notice=="UNAFFORDABLE","queued next rejects before provider or decision")
	# A free earned level blessing is not a custom-generation purchase.
	session.close()
	book.close()
	check(book.earn_level(2),"real level credit on controlled book")
	book.enter(2)
	session.enter(book,2,"en")
	session.enable(true)
	check(session.keep(),"keep bound prayer with empty purchase wallet")
	for i in 10000:
		if session.phase=="choosing":break
		await get_tree().process_frame
		OS.delay_msec(8)
	check(session.phase=="choosing" and book.choices.size()==3,"native checked three-way blessings available despite unaffordable request")
	if session.phase=="choosing" and book.choices.size()==3:
		check(session.choose(book.choices[0].id,GameManager.player_stats) and book.pending()==0,"actual free choice spends only level credit")
	check(probe.attempted==before+1 and GameManager.player_stats.materials==4,"free blessing no provider or offerings")
	# Fill remaining slots via controlled genuine proof receipts; full slot
	# replacement still uses the same real quote before any request.
	GameManager.player_stats.materials=2000
	for i in 5:
		if not book.restart_visit() or not _bound(book,spell,report,10+i):
			check(false,"controlled full proof loadout")
			break
	check(book.all_spells().size()==6 and book.restart_visit(),"full independent slots prepared")
	session.enter(book,3,"en")
	session.enable(true)
	GameManager.player_stats.materials=4
	check(book.needs_replacement() and not session.submit("Replace one with a comet") and probe.attempted==before+1,"full-loadout replacement also gated")
	session.close()
	session.queue_free()
	await frames()
	# The actual editor Send path is the same callable used by native Shop's
	# Ctrl+Enter handling. It must not bypass the session guard.
	GameManager.game_state="title"
	GameManager.reset()
	GameManager.book.enter(1)
	GameManager.player_stats.materials=0
	check(_bound(GameManager.book,spell,report,33) and GameManager.book.restart_visit(),"controlled native editor book has one prior generated binding")
	GameManager.player_stats.materials=4
	var panel=load("res://scenes/PrayerPanel.tscn").instantiate()
	add_child(panel)
	var footer:=HBoxContainer.new()
	add_child(footer)
	footer.add_child(Button.new())
	footer.add_child(Button.new())
	panel.attach_actions(footer)
	var editor_probe:=Probe.new()
	panel.session.configure(editor_probe)
	panel.open()
	panel.session.enable(true)
	await frames()
	panel.editor.text="A harmless second spark"
	panel._type()
	panel.send()
	await frames()
	check(editor_probe.attempted==0 and GameManager.player_stats.materials==4,"native editor Send callable cannot dispatch unaffordable custom request")
	panel.close()
	panel.queue_free()
	# Frozen legacy path retains its existing non-campaign semantics.
	var legacy:=Book.new()
	legacy.reset(99,123)
	legacy.enter(1)
	var legacy_session:=Session.new()
	var legacy_probe:=Probe.new()
	legacy_session.configure(legacy_probe)
	add_child(legacy_session)
	legacy_session.enter(legacy,1,"en")
	legacy_session.enable(true)
	GameManager.player_stats.materials=0
	check(legacy_session.can_afford_request() and legacy_session.submit("A legacy spark") and legacy_probe.attempted==1,"legacy request authority unchanged at zero offerings")
	legacy_session.cancel()
	legacy_session.close()
	legacy_session.queue_free()
	await frames()
	print("RESULT prayer affordability checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
