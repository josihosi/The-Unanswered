extends Node
## Native normal campaign UI and actual authority, using only explicitly
## scripted provider protocol responses in isolated test process. No network.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Scripted:=preload("res://tests/ScriptedTransport.gd")
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
var main
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func frames(n:=4)->void:
	for i in n:await get_tree().process_frame
func inside(control:Control)->bool:
	return is_instance_valid(control) and control.is_visible_in_tree() and get_viewport().get_visible_rect().grow(2).encloses(control.get_global_rect())
func label_contains(node:Node,needle:String)->bool:
	for l in node.find_children("*","Label",true,false):
		if l.is_visible_in_tree() and needle in l.text:return true
	return false
func _run()->void:
	if not GameManager.explicit_fidelity_test():get_tree().quit(2);return
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	if "--large-flow" in OS.get_cmdline_user_args():
		main.title_screen.find_child("OpenOptions",true,false).pressed.emit()
		await frames()
		main.front.options.find_child("Text",true,false).pressed.emit()
		await frames()
		main.front.options.find_child("Return",true,false).pressed.emit()
		await frames()
		check(Ui.large,"actual 150% typography enabled")
	main.title_screen.find_child("BeginCampaign",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	main.front.start.pressed.emit()
	await frames()
	check(GameManager.game_state=="interlude" and not GameManager.is_offline_practice() and not GameManager.book.has_attack(),"normal home route unarmed interlude")
	check(not main.begin_next_trial(),"unarmed cannot advance outside altar")
	check(GameManager.campaign_prayer_available() and not GameManager.campaign_market_available(),"first free prayer available, market unavailable before binding")
	var prayer=main.shop.prayer
	var session=prayer.session
	var adapter:=Scripted.new()
	adapter.script_calls=preload("res://tests/Weaving.gd").example()
	adapter.delayed=true
	session.configure(adapter)
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.director.interact(),"actual normal prayer marker opens only prayer visit")
	await frames()
	check(label_contains(prayer,"Vesper") and not label_contains(prayer,"Luna"),"normal diegetic Vesper, not model name")
	check(prayer.find_child("AuthoredSunshard",true,false)==null and prayer.find_child("AuthoredRainBead",true,false)==null,"no authored cards in normal ritual")
	check(inside(prayer.find_child("PrayerWallet",true,false)) and prayer._wallet_amount.text=="0","persistent wallet crystal and real amount")
	check(prayer.find_child("PrayerSlotSelector",true,false).get_child_count()==6,"empty six real slot glyphs at first altar")
	prayer.connect_btn.pressed.emit()
	await frames()
	check(prayer.editor.visible and prayer.editor.editable and inside(prayer._price_row) and prayer._price_amount.text=="0","free binding price before any provider request")
	prayer.editor.grab_focus();await frames()
	var tab:=InputEventKey.new();tab.keycode=KEY_TAB;tab.physical_keycode=KEY_TAB;tab.pressed=true
	Input.parse_input_event(tab);await frames()
	tab=tab.duplicate();tab.pressed=false;Input.parse_input_event(tab);await frames()
	var focus:=get_viewport().gui_get_focus_owner()
	check(focus!=null and focus!=prayer.editor and focus.is_visible_in_tree() and not (focus is Button and focus.disabled),"actual Tab leaves blank prayer editor for visible enabled action")
	prayer.editor.text="A tiny dart that chills creatures"
	prayer._type()
	prayer.send()
	await frames()
	check(session.phase=="composing" and adapter.requests==1,"actual delayed request starts composing once")
	var ritual:Control=null
	for c in prayer.audience.get_children():
		if c.has_method("is_ritual_active"):ritual=c
	check(is_instance_valid(ritual) and ritual.is_visible_in_tree() and ritual.ritual_phase=="composing","real composing phase drives visible ritual")
	if is_instance_valid(ritual):
		check(inside(ritual) and ritual.size.x>400 and ritual.size.y>=300 and ritual.actual_texture==null,"cinematic fills audience without stale art")
		ritual._process(0.5)
		var time:float=ritual._time
		prayer._redraw_audience()
		await frames()
		check(prayer._cinematic==ritual and ritual._time>=time,"same live phase preserves stage and animation clock across redraw")
	check(main.shop.cancel_btn.visible and not main.shop.continue_btn.visible and inside(main.shop.cancel_btn),"reachable cancel during cinematic")
	main.shop.cancel_btn.pressed.emit()
	await frames()
	check(adapter.cancelled==1 and not session.showing_offer() and not prayer.waiting(),"actual cancel retires request")
	adapter.replay();await frames()
	check(not session.showing_offer() and adapter.requests==1,"late cancelled response cannot advance ritual")
	check(not ritual.visible and not ritual.is_processing() and ritual.actual_texture==null,"cancel clears and parks all ritual imagery")
	adapter.delayed=false
	adapter.outcome="UNAVAILABLE"
	prayer.editor.text="A tiny dart that chills creatures"
	prayer._type();prayer.send()
	await Scripted.until(get_tree(),session,["composing","checking"],10)
	check(session.phase=="failed" and not ritual.visible and not ritual.is_processing() and prayer.editor.editable,"real failure clears cinematic and leaves retry responsive")
	adapter.outcome=""
	var phase_witness:Dictionary={"checking":0,"valid_art":0}
	var observed:Callable=func():
		if session.phase=="checking":
			phase_witness.checking+=1
			var art:Dictionary=session.cinematic_art()
			if not art.is_empty() and ritual.actual_texture==preload("res://scripts/spells/SpriteCompiler.gd").atlas(art).idle[0].texture:phase_witness.valid_art+=1
	session.changed.connect(observed)
	if Ui.large:GameManager.reduced_motion=true
	adapter.script_calls=preload("res://tests/Weaving.gd").example()
	adapter.delayed=false
	prayer.editor.text="A tiny dart that chills creatures"
	prayer._type();prayer.send()
	await Scripted.until(get_tree(),session,["composing","checking"],90)
	check(session.showing_offer(),"actual normal compiled proof offers weapon")
	if not session.showing_offer():_finish();return
	session.changed.disconnect(observed)
	await frames()
	check(phase_witness.checking>0 and phase_witness.checking==phase_witness.valid_art,"checking uses exact actual compiled candidate artwork")
	var offer_art:Dictionary=session.current_offer().spell.data.art[0]
	check(ritual.actual_texture==preload("res://scripts/spells/SpriteCompiler.gd").atlas(offer_art).idle[0].texture and ritual.reveal_token==session.current_offer().id and ritual.ritual_phase=="offered" and inside(ritual),"actual offer cinematic contains exact final sprite")
	if Ui.large:
		check(not ritual.is_processing() and ritual._reveal==1.0,"reduced-motion native offer immediately static and complete")
	else:
		ritual._process(0.3)
		var old_reveal:float=ritual._reveal
		prayer._redraw_audience();await frames()
		check(ritual._reveal>=old_reveal,"same accepted offer does not restart reveal on redraw")
		check(session.select(session.selected),"actual offer can be reviewed again")
		check(ritual._reveal>=old_reveal,"review of same offer does not restart reveal")
	check(prayer.audience.find_child("SpellCard",true,false)!=null and not label_contains(prayer,"Partial offer"),"compact offer has real weapon and no red partial badge")
	var details_text:=preload("res://scripts/prayer/DeityLines.gd").compact_effects(session.current_offer().spell.data)
	check(not details_text.is_empty() and label_contains(prayer,details_text) and details_text.contains(":"),"normal offer displays actual compiled effect amounts and trigger")
	check(inside(prayer.audience.find_child("Bind",true,false)) and inside(prayer.audience.find_child("TrySpell",true,false)),"actual offer actions fit viewport")
	check(not label_contains(prayer,"Partial offer"),"truthful detailed limitations are not an intrusive default badge")
	prayer.audience.find_child("Timeline",true,false).pressed.emit();await frames()
	check(prayer.expanded,"real details reachable for limitations")
	prayer.audience.find_child("Timeline",true,false).pressed.emit();await frames()
	check(prayer.audience.find_child("Bind",true,false).is_visible_in_tree(),"real bind remains reachable")
	prayer.audience.find_child("Bind",true,false).pressed.emit();await frames()
	check(GameManager.book.has_attack() and GameManager.book.binding_price()==24 and GameManager.player_stats.materials==0,"first custom actual binding free; next price24")
	check(not ritual.visible and not ritual.is_processing() and ritual.actual_texture==null,"binding actual prayer immediately retires cinematic")
	if Ui.large:GameManager.reduced_motion=false
	GameManager.player_stats.materials=4
	prayer.refresh_numbers()
	check(prayer._wallet_amount.text=="4","actual wallet refresh on generated ritual")
	main.shop.continue_btn.pressed.emit();await frames()
	check(GameManager.game_state=="interlude" and not GameManager.visit_open and GameManager.wave==0,"Leave altar returns arena, no wave increment")
	check(not GameManager.campaign_prayer_available() and not main.open_altar(),"wallet4 below24 hides and denies altar without provider call")
	check("next trial" in main.director.hint.text.to_lower() and "altar" not in main.director.hint.text.to_lower(),"actual interlude guidance directs to next trial when altar unavailable")
	var requests:int=adapter.requests
	main.player.global_position=main.director.CENTER+main.director.next_gate()
	check(main.director.interact(),"actual next-trial marker can start without another prayer")
	await frames()
	check(GameManager.game_state=="fight" and adapter.requests==requests,"actual combat starts no extra calls")
	check(main.hud._slot_icons.visible and main.hud._slot_icons.get_child_count()==6 and not main.hud._legacy_row.visible,"actual combat six equipped cells, no Q/text panel")
	check(main.hud._slot_icons._marks[0].occupied and not main.hud._slot_icons._marks[1].occupied and main.hud._slot_icons._marks[0].thumb!=null,"actual equipped spell thumbnail and empty slots")
	check(not main.director.panel.visible,"objective dashboard absent in normal combat")
	main.director.toggle_minimap();await frames()
	check(main.director.panel.visible and not main.director._map_details.visible and main.director.panel.get_global_rect().size.x<120,"optional minimap compact without objective text")
	main.director.toggle_minimap()
	# Controlled transition just to verify the next interlude authority, not a
	# claimed natural win or a permanently modified progression save.
	main._on_wave_ended();await frames()
	GameManager.player_stats.materials=24
	check(GameManager.campaign_prayer_available() and GameManager.campaign_market_available(),"wallet24 exposes affordable prayer and separate market")
	main.player.global_position=main.director.CENTER+main.director.market_gate()
	check(main.director.interact(),"actual market spatial marker opens independent visit")
	await frames()
	check(main.shop._visit_kind=="market" and main.shop._current_tab=="body" and not prayer.visible and not main.shop.tab_prayer_btn.visible,"market cannot reveal priest ritual or authored choices")
	main.shop._switch_tab("pray")
	check(main.shop._current_tab=="body","programmatic tab route cannot cross dedicated visit")
	var buy:Button=main.shop.body_grid.find_child("Purchase",true,false)
	var before_level:int=GameManager.get_body_upgrade_level("max_hp")
	check(is_instance_valid(buy) and not buy.disabled,"real affordable body market action available")
	if is_instance_valid(buy):buy.pressed.emit();await frames()
	check(GameManager.player_stats.materials==4 and GameManager.get_body_upgrade_level("max_hp")==before_level+1,"actual market purchase pays20 and applies exactly one earned body rank")
	main.shop.continue_btn.pressed.emit();await frames()
	check(GameManager.game_state=="interlude" and not GameManager.visit_open and adapter.requests==requests,"Leave market returns arena with no provider call")
	check(not GameManager.campaign_prayer_available() and not GameManager.campaign_market_available(),"actual changed wallet removes unavailable world shops")
	check(main.director.interlude_markers().map(func(marker):return marker.id)==["next"],"actual optional map and world marker share only affordable next trial")
	# First prayer may not consume free binding with an attackless utility.
	var empty:=Book.new();empty.reset(991,18027);empty.enable_loadout(false);empty.enter(1)
	var support:=Starter.compile("rain_bead")
	if support.has("spell"):
		var proof:=Balance.new().evaluate(support.spell)
		var receipt:=empty.issue(support.spell,1,proof)
		check(not receipt.is_empty() and not empty.bind_slot(receipt.id,1,false,{"materials":0}) and empty.binding_price()==0 and not empty.has_attack(),"first zero-damage utility cannot consume free attack binding")
		var attack=Starter.compile("sunshard").spell
		var actual:=Balance.new().evaluate(attack)
		# Controlled diagnostic receipt alteration ONLY: simulated absence of
		# observed damage despite a positive theoretical damage bound. Not a
		# claim that native proof produced that altered report.
		var absent:=actual.duplicate(true);absent.damage=0.0;absent.slow=1.0
		var theoretical:=empty.issue(attack,2,absent)
		check(attack.data.bounds.damage>0 and not theoretical.is_empty() and not empty.can_bind_attack(theoretical.id,false) and not empty.bind_slot(theoretical.id,2,false,{"materials":0}),"diagnostic unobserved positive damage bound cannot consume free slot")
		var genuine:=empty.issue(attack,3,actual)
		var wallet:={"materials":24}
		check(not genuine.is_empty() and empty.bind_slot(genuine.id,3,false,wallet) and empty.has_attack() and wallet.materials==24,"actual witnessed attack enables independent attack authority")
		check(empty.restart_visit(),"new actual proof visit for replacement negative")
		var utility:=empty.issue(support.spell,4,proof)
		check(not utility.is_empty() and not empty.can_bind_attack(utility.id,true) and not empty.bind_slot(utility.id,4,true,wallet,true) and wallet.materials==24 and empty.has_attack(),"last witnessed attack replacement denied before binding or payment")
		check(empty.can_bind_attack(utility.id,false) and empty.bind_slot(utility.id,4,false,wallet) and empty.has_attack() and wallet.materials==0,"actual zero-damage companion can coexist with witnessed attacking slot")
	_finish()
func _finish()->void:
	print("RESULT normal campaign flow checks=",checks," failures=",failures)
	if is_instance_valid(main):main.queue_free()
	get_tree().paused=false
	await frames()
	get_tree().quit(1 if failures else 0)
