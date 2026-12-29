extends Node
## Controlled native in-combat slot selection with actual manual prayer.
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func frames(n:int=3)->void:
	for i in n:await get_tree().process_frame
func key(code:int)->void:
	var input:=InputEventKey.new()
	input.physical_keycode=code
	input.keycode=code
	input.pressed=true
	Input.parse_input_event(input)
	await frames(2)
	input=input.duplicate();input.pressed=false
	Input.parse_input_event(input)
	await frames(2)
func _run()->void:
	var main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await frames()
	if main.front.campaign_page=="home":main.title_screen.find_child("OfflinePractice",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	await frames()
	main.front.start.pressed.emit()
	# Controlled altar placement only; real authority binds two prayers and
	# subsequent native combat input selects/invokes the manual prayer.
	main.player.global_position=main.director.CENTER+main.director.altar
	await key(KEY_E)
	var session=main.shop.prayer.session
	check(GameManager.game_state=="shop" and session.authored_starter() and session.another_prayer(),"actual first starter and second prayer visit")
	var source:Dictionary=Starter.compile().spell.data.source.duplicate(true)
	source.cast.trigger="invoke"
	var compiled:=Compiler.compile(source)
	check(compiled.has("spell"),"real single-mode manual invoke prayer compiles")
	if not compiled.has("spell"):
		get_tree().quit(1)
		return
	var book=GameManager.book
	var offer:Dictionary=book.issue(compiled.spell,1,Balance.new().evaluate(compiled.spell))
	check(not offer.is_empty() and book.bind_slot(offer.id,1,false,GameManager.player_stats),"actual second manual prayer binds through native proof")
	session._upgrades()
	await frames(4)
	main.shop.continue_btn.pressed.emit()
	await frames(4)
	check(GameManager.game_state=="fight" and main.wave_manager.magic.runtimes.size()==2,"real combat runs both prayer slots")
	await key(KEY_2)
	main.hud.update_hud(main.wave_manager.seconds_left())
	check(main.wave_manager.magic.selected==1 and main.hud.condition.text==Ui.trigger("invoke") and Ui.action("cast_spell") in main.hud.condition.text,"selected ordinary manual prayer displays actual mapped invoke key")
	check(main.hud.slots_line.visible and "1–6" in main.hud.slots_line.text and "1:" in main.hud.slots_line.text and "▶2:" in main.hud.slots_line.text and "6:" in main.hud.slots_line.text,"all six cooldown slots remain, including selected marker and keyboard hint")
	main.wave_manager._do_spawn(main.player.global_position+Vector2(80,0),main.wave_manager.ENEMY_TYPES[0])
	main.player.point_at_world(main.player.global_position+Vector2(80,0))
	await key(KEY_Q)
	for i in 12:await get_tree().physics_frame
	check(main.wave_manager.magic.runtimes[1].stats.casts>0,"displayed mapped key actually invokes the real selected manual prayer")
	await key(KEY_1)
	main.hud.update_hud(main.wave_manager.seconds_left())
	check(main.wave_manager.magic.selected==0 and main.hud.condition.text==Ui.trigger("auto") and "▶1:" in main.hud.slots_line.text,"switching back restores actual automatic trigger without losing slots line")
	main.queue_free()
	await frames()
	get_tree().quit(1 if failures else 0)
