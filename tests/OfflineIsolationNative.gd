extends Node
## Explicit fixture mode only. Uses actual title/altar/authority; probe
## transport never sends a request or fabricates a generated response.
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Session:=preload("res://scripts/prayer/PrayerSession.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
class Probe:
	extends "res://scripts/prayer/ModelAdapter.gd"
	var attempted:=0
	func capabilities()->Dictionary:
		return {"configured":true,"enabled":enabled,"verified":false}
	func submit(_ticket:Dictionary,_snapshot:Dictionary,_legal:Array)->void:
		attempted+=1

var checks:=0
var failures:=0
var main
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()

func open_native(practice:bool)->bool:
	GameManager.game_state="title"
	if not GameManager.select_offline_practice(practice):return false
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice" if practice else "BeginCampaign",true,false).pressed.emit()
	if main.front.campaign_page!="pilgrim":main.front.choose_pilgrim.pressed.emit()
	main.start_game()
	await get_tree().process_frame
	if GameManager.game_state!="interlude":return false
	main.player.global_position=main.director.CENTER+main.director.altar
	if not main.director.interact():return false
	await get_tree().process_frame
	return GameManager.game_state=="shop"

func _run()->void:
	if "--fidelity-test" not in OS.get_cmdline_user_args():
		printerr("Explicit --fidelity-test required")
		get_tree().quit(2)
		return
	# Pure authority default is live even in the fixture process.
	var live_book:=Book.new()
	live_book.reset(1,123)
	live_book.enable_loadout()
	live_book.enter(1)
	check(not live_book.authored_enabled and live_book.authored_remaining().is_empty() and live_book.companion_remaining().is_empty(),"book default live has no authored offers")
	check(live_book.authored_quote("sunshard").is_empty() and not live_book.take_starter(),"direct starter authority refuses live run")
	live_book.enable_loadout(true)
	check(not live_book.authored_enabled,"mode cannot be changed after loadout enabled")
	var spell=Starter.compile("sunshard").spell
	var receipt:=live_book.issue(spell,1,Balance.new().evaluate(spell))
	var stats:={"materials":100}
	check(not receipt.is_empty() and live_book.bind_slot(receipt.id,1,false,stats),"ordinary legitimate proof binding remains available in live mode")
	check(live_book.restart_visit() and live_book.companion_quote("rain_bead").is_empty(),"live-generated attack does not unlock authored utility")
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	var session=main.shop.prayer.session
	var probe:=Probe.new()
	session.configure(probe)
	check(await open_native(false),"actual title selects normal live route and reaches first altar")
	var book=GameManager.book
	check(not GameManager.is_offline_practice() and not book.authored_enabled and session.provider_access_allowed(),"live run captures no authored fallback while real transport remains eligible")
	check(main.shop.prayer.find_child("AuthoredSunshard",true,false)==null and main.shop.prayer.find_child("AuthoredRainBead",true,false)==null,"no authored cards on actual live first altar")
	check(main.shop.prayer.connect_btn.text=="Connect" and "Luna" not in main.shop.prayer.connect_btn.text,"real configured provider control uses Connect, not deity/model conflation")
	check(not main.begin_next_trial() and not GameManager.close_visit() and not main.shop.continue_btn.disabled,"no attack blocks trial authority while Leave altar remains available")
	check(not session.authored_starter() and not session.authored_companion("rain_bead",{}),"session cannot bypass live authored gate")
	check(not GameManager.select_offline_practice(true),"cannot switch live altar into practice during run")
	main.shop.close_shop()
	check(await open_native(true),"explicit title practice selection opens native authored altar")
	book=GameManager.book
	check(GameManager.is_offline_practice() and book.authored_enabled and not session.provider_access_allowed(),"practice run scoped and configured real probe unavailable")
	session.enable(true)
	check(not probe.enabled and not session.submit("A harmless golden spark") and probe.attempted==0,"explicit offline practice cannot send configured real provider request")
	var starter:Button=main.shop.prayer.find_child("AuthoredSunshard",true,false)
	check(is_instance_valid(starter) and starter.is_visible_in_tree(),"explicit offline practice exposes actual authored choice")
	if is_instance_valid(starter):
		starter.pressed.emit()
		await get_tree().process_frame
	check(book.has_attack() and not main.shop.continue_btn.disabled and book.binding_price()==0,"actual authored practice starter valid, custom generation counter unchanged")
	check(not GameManager.select_offline_practice(false),"practice selection locked after run start")
	var scripted=preload("res://tests/ScriptedTransport.gd").new()
	session.configure(scripted)
	check(session.provider_access_allowed(),"explicit test flag permits only offline test double")
	session.enable(true)
	check(scripted.enabled and probe.attempted==0,"test double enable isolated from real provider")
	main.queue_free()
	await get_tree().process_frame
	print("RESULT offline isolation checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
