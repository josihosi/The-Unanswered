extends Node
## Native transactional/market fixture with intentionally controlled wallet
## and health. No claim of natural campaign earnings or victory.
const Gifts:=preload("res://scripts/campaign/RunGifts.gd")
const Adapter:=preload("res://scripts/prayer/ModelAdapter.gd")
var main
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if ok:print("PASS ",what)
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func _ready()->void: _run.call_deferred()
func frames(n:=5)->void:
	for i in n: await get_tree().process_frame
func _ids(offers:Array)->Array:
	return offers.map(func(g):return g.id)
func _seed_with(id:String)->int:
	for candidate in range(500):
		if id in _ids(Gifts.offers(candidate,0,[])):return candidate
	return -1
func _controlled_shop(seed_value:int=18027)->void:
	GameManager.fidelity_mode=true
	GameManager.game_state="title"
	GameManager.selected_character="pilgrim"
	GameManager.selected_map="cloister"
	GameManager.reset()
	GameManager.run_seed=seed_value
	GameManager.game_state="interlude"
	GameManager.wave=0
	GameManager.open_altar_visit()

func _run()->void:
	check(Gifts.DEFINITIONS.size()==8,"eight canonical run gifts")
	var first:=_ids(Gifts.offers(18027,0,[]))
	check(first.size()==3 and first==_ids(Gifts.offers(18027,0,[])),"deterministic three-offer page")
	var varied:=false
	for seed_value in range(10):
		if _ids(Gifts.offers(seed_value,0,[]))!=first:varied=true
	check(varied,"different seeds vary gift choice")
	check(first[0] not in _ids(Gifts.offers(18027,1,[first[0]])),"owned gift excluded from later chapter")
	check(Gifts.chapter(0)==0 and Gifts.chapter(4)==0 and Gifts.chapter(5)==1 and Gifts.chapter(15)==3,"chapter pages correspond to next five trials")
	# Test actual canonical manager effects for every definition.
	for def in Gifts.DEFINITIONS:
		var seed_value:=_seed_with(def.id)
		check(seed_value>=0,"each gift can appear "+def.id)
		if seed_value<0:continue
		_controlled_shop(seed_value)
		var before:Dictionary=GameManager.player_stats.duplicate(true)
		var run:int=GameManager.run_id
		var visit:int=GameManager.visit_id
		GameManager.player_stats.hp=40.0
		GameManager.player_stats.materials=def.cost-1
		check(not GameManager.buy_campaign_gift(def.id,run,visit) and GameManager.player_stats.materials==def.cost-1,"unaffordable rejects atomically "+def.id)
		GameManager.player_stats.materials=def.cost+20
		check(not GameManager.buy_campaign_gift(def.id,run-1,visit),"stale run rejects "+def.id)
		check(not GameManager.buy_campaign_gift(def.id,run,visit+1),"stale visit rejects "+def.id)
		check(not GameManager.buy_campaign_gift("not_a_gift",run,visit),"unknown ID refuses")
		check(GameManager.buy_campaign_gift(def.id,run,visit),"real authority receipt "+def.id)
		check(GameManager.player_stats.materials==20 and GameManager.campaign_gifts_owned==[def.id],"exact price and unique owned list "+def.id)
		for stat in def.stats:
			check(is_equal_approx(float(GameManager.player_stats[stat]),float(before[stat])+float(def.stats[stat])),"actual stat delta "+def.id+" "+stat)
		var expected_hp:=minf(float(GameManager.player_stats.max_hp),40.0+float(def.get("heal",0)))
		check(is_equal_approx(GameManager.player_stats.hp,expected_hp),"immediate health effect "+def.id)
		var old_wallet:int=GameManager.player_stats.materials
		check(not GameManager.buy_campaign_gift(def.id,run,visit) and GameManager.player_stats.materials==old_wallet,"duplicate purchase refused "+def.id)
		var page:=_ids(GameManager.campaign_gift_offers())
		check(page==_ids(GameManager.campaign_gift_offers()) and page.size()==3,"chapter selection stable after buying "+def.id)
		for other in page:
			check(not GameManager.buy_campaign_gift(other,run,visit),"one gift per chapter "+def.id)
		if def.id=="mercy_lantern":
			GameManager.close_visit()
			GameManager.wave=1
			GameManager.begin_fight()
			GameManager.player_stats.hp=40
			GameManager.add_xp(GameManager.player_stats.xp_next)
			check(is_equal_approx(GameManager.player_stats.hp,58.0),"Mercy restores real extra health on actual level-up")
		elif def.id=="eclipse_bell":
			GameManager.close_visit()
			GameManager.player_stats.hp=40
			GameManager.wave=5
			GameManager.begin_fight()
			check(is_equal_approx(GameManager.player_stats.hp,62.0),"Bell restores actual guardian-start health")
			GameManager.begin_fight()
			check(is_equal_approx(GameManager.player_stats.hp,62.0),"Bell cannot heal twice same guardian")
		if GameManager.visit_open:GameManager.close_visit()
		GameManager.game_state="interlude"
		GameManager.wave=5
		GameManager.open_altar_visit()
		check(def.id not in _ids(GameManager.campaign_gift_offers()) and GameManager.campaign_gift_choice()=="","next chapter opens three new unowned gift choices")
		GameManager.close_visit()
	# Balm is not a trap purchase at full health.
	_controlled_shop(_seed_with("pilgrim_balm"))
	GameManager.player_stats.materials=99
	check(GameManager.campaign_gift_block_reason("pilgrim_balm")=="full_health" and not GameManager.buy_campaign_gift("pilgrim_balm",GameManager.run_id,GameManager.visit_id),"full-health balm is blocked")
	GameManager.close_visit()
	# Native scene smoke through real title, physical altar and shop tab.
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	check(GameManager.fidelity_mode,"campaign scene mode")
	if not GameManager.fidelity_mode:
		finish()
		return
	main.shop.prayer.session.configure(Adapter.new())
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.title_screen.find_child("MapCard_cloister",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await frames()
	main.title_screen.find_child("CharCard_pilgrim",true,false).pressed.emit()
	main.front.start.pressed.emit()
	await frames()
	check(GameManager.campaign_gifts_owned.is_empty(),"new run resets all gifts")
	# Controlled position for UI route, no simulated wave claim.
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.director.interact(),"native spatial altar")
	await frames()
	main.shop._switch_tab("item")
	await frames()
	check(main.shop._item_pool.size()==3 and main.shop.find_child("GiftChapter",true,false)!=null,"three visible campaign gift cards")
	var gift:Dictionary=main.shop._item_pool[0]
	GameManager.player_stats.hp=40
	GameManager.player_stats.materials=0
	main.shop._refresh_market()
	await frames()
	var btn:Button=main.shop.find_child("GiftPurchase_"+gift.id,true,false)
	check(is_instance_valid(btn) and btn.disabled,"native button disabled when unaffordable")
	GameManager.player_stats.materials=gift.cost+7
	main.shop._refresh_market()
	await frames()
	btn=main.shop.find_child("GiftPurchase_"+gift.id,true,false)
	check(is_instance_valid(btn) and not btn.disabled,"native button available at true price")
	if is_instance_valid(btn) and not btn.disabled:btn.pressed.emit()
	await frames()
	check(GameManager.player_stats.materials==7 and GameManager.campaign_gifts_owned==[gift.id],"native purchase charges canonical price exactly once")
	for offer in main.shop._item_pool:
		var b:Button=main.shop.find_child("GiftPurchase_"+offer.id,true,false)
		check(is_instance_valid(b) and b.disabled,"every gift disabled once chapter choice spent")
	finish()

func finish()->void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	print("RESULT campaign run gifts checks=",checks," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
