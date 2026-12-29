extends Node
## Isolated controlled UI fixture plus production proof, wallet and binding authority.
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
var failures:=0
var main
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _ready()->void: call_deferred("_run")
func _run()->void:
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	main.shop.prayer.session.configure(preload("res://scripts/prayer/ModelAdapter.gd").new())
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await get_tree().process_frame
	main.front.start.pressed.emit()
	await get_tree().process_frame
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.open_altar(),"real campaign altar opens")
	await get_tree().process_frame
	var prayer=main.shop.prayer
	var session=prayer.session
	var book=GameManager.book
	var sun:Button=prayer.find_child("AuthoredSunshard",true,false)
	check(is_instance_valid(sun),"first free starter UI exists")
	if not is_instance_valid(sun): get_tree().quit(1);return
	var wallet:int=GameManager.player_stats.materials
	sun.pressed.emit()
	await get_tree().process_frame
	check(book.all_spells().size()==1 and GameManager.player_stats.materials==wallet and book.binding_price()==0,"first authored choice free; first custom remains free")
	var again:Button=prayer.find_child("AnotherPrayer",true,false)
	check(is_instance_valid(again),"offline more-prayers action exists after first binding")
	if not is_instance_valid(again): get_tree().quit(1);return
	GameManager.player_stats.materials=23
	again.pressed.emit()
	await get_tree().process_frame
	var quote:Dictionary=book.authored_quote("moonring")
	var moon:Button=prayer.find_child("AuthoredMoonring",true,false)
	check(is_instance_valid(moon) and moon.disabled and quote.get("price")==24,"second authored UI price and insufficient-wallet disable")
	check(not session.authored_starter("moonring",quote) and GameManager.player_stats.materials==23,"insufficient funds cannot charge or bind")
	GameManager.player_stats.materials=24
	prayer.refresh_numbers()
	check(not moon.disabled and "24" in moon.text,"actual wallet refresh enables second purchase")
	moon.pressed.emit()
	await get_tree().process_frame
	check(book.all_spells().size()==2 and GameManager.player_stats.materials==0 and book.binding_price()==0,"second distinct authored purchase charges exactly 24; custom still free")
	check(not session.authored_starter("moonring",quote),"old double-click quote rejected")
	again=prayer.find_child("AnotherPrayer",true,false)
	GameManager.player_stats.materials=42
	again.pressed.emit()
	await get_tree().process_frame
	var third_quote:Dictionary=book.authored_quote("thorn_wisp")
	check(session.select_loadout(0),"change selected slot while ready")
	await get_tree().process_frame
	check(not session.authored_starter("thorn_wisp",third_quote) and GameManager.player_stats.materials==42,"stale otherwise-valid quote rejected on slot revision")
	var third:Button=prayer.find_child("AuthoredThornWisp",true,false)
	check(is_instance_valid(third) and not third.disabled and "42" in third.text,"third choice visible for 42")
	if not is_instance_valid(third): get_tree().quit(1);return
	check(not session.authored_starter("moonring",quote),"prior purchase cannot recur in fresh visit")
	third.pressed.emit()
	await get_tree().process_frame
	check(book.all_spells().size()==3 and GameManager.player_stats.materials==0 and book.binding_price()==0 and book.authored_remaining().is_empty(),"third unique purchase charges 42; all three, no extra custom cost")
	check(prayer.find_child("AnotherPrayer",true,false)!=null and book.companion_remaining().size()==2,"only the optional utility companion remains after all three attacks claimed")
	var utility_more:Button=prayer.find_child("AnotherPrayer",true,false)
	if is_instance_valid(utility_more):
		GameManager.player_stats.materials=24
		utility_more.pressed.emit()
		await get_tree().process_frame
		var rain:Button=prayer.find_child("AuthoredRainBead",true,false)
		var knell:Button=prayer.find_child("AuthoredKnell",true,false)
		check(is_instance_valid(rain) and is_instance_valid(knell) and not rain.disabled and "24" in rain.text,"real UI offers both utility alternatives for 24")
		if is_instance_valid(rain):
			rain.pressed.emit()
			await get_tree().process_frame
			check(book.all_spells().size()==4 and GameManager.player_stats.materials==0 and book.companion_remaining().is_empty(),"real button claims one utility for exactly 24")
			check(prayer.find_child("AnotherPrayer",true,false)==null and book.binding_price()==0,"no additional offline claim and first custom still free")
	# Independent controlled full-slot test: ordinary generated bindings
	# still use their own price, exact proof and explicit replacement.
	var arena:=Book.new()
	arena.reset(90,123)
	arena.enable_loadout(true)
	arena.enter(1)
	check(arena.take_starter(),"fresh local book allows first free starter")
	var stats:={"materials":9999}
	var compiled=Starter.compile("moonring").spell
	var report:=Balance.new().evaluate(compiled)
	for i in 5:
		check(arena.restart_visit(),"reopen generated prayer choice")
		var offer:=arena.issue(compiled,i,report)
		check(not offer.is_empty() and arena.bind_slot(offer.id,i,false,stats),"fill generated slot via real proof")
	check(arena.all_spells().size()==6 and arena.restart_visit(),"full book")
	check(arena.authored_quote("thorn_wisp").is_empty() and not arena.take_starter("thorn_wisp",stats),"authored addition safely blocked at six")
	check(arena.select_slot(0),"select old authored slot for generated reshape")
	var replace:=arena.issue(compiled,9,report)
	check(not arena.bind_slot(replace.id,9,false,stats,true),"ordinary replacement still requires confirmation")
	check(arena.bind_slot(replace.id,9,true,stats,true) and arena.all_spells().size()==6,"confirmed ordinary replacement works")
	check(arena.restart_visit() and "sunshard" not in arena.authored_remaining(),"replaced authored prayer remains claimed for this run")
	arena.reset(91,124)
	arena.enable_loadout(true)
	arena.enter(1)
	check(arena.authored_price()==0 and arena.authored_remaining().size()==3 and arena.take_starter(),"fresh run restores all choices")
	arena.reset(92,125)
	arena.enter(1)
	check(arena.authored_quote("sunshard").is_empty() and not arena.take_starter(),"legacy cannot access authored purchasing")
	get_tree().quit(1 if failures else 0)
