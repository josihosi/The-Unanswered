extends Node
## Controlled offline fixture: actual tool args, native compiler/balancer and
## binding authority, never a live provider request.
const Auto:=preload("res://scripts/prayer/CampaignAutomatic.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Book:=preload("res://scripts/spells/Grimoire.gd")
var failures:=0
func check(ok:bool,what:String)->void:
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:call_deferred("_run")
func _run()->void:
	var raw:={"start":"press_to_cast","group":"together","first":{"travel":"along_aim","support":"none"}}
	var converted:=Auto.normalize(raw)
	check(converted.args.start=="automatic" and converted.args.first.travel=="straight_at_enemy" and converted.omissions==["timing","target"],"typed arguments normalized before native compile")
	check(raw.start=="press_to_cast" and raw.first.travel=="along_aim","original decision not mutated")
	check(Auto.normalize({"group":"choose_A_or_B"}).has("code"),"manual A/B explicitly rejected")
	check(Auto.normalize({"first":{"travel":"rain_at_aim"}}).has("code"),"explicit cursor placement rejected rather than fabricated")
	check(Auto.normalize({"first":{"travel":"along_aim","support":"dash"}}).has("code"),"manual dash direction not silently turned into enemy dash")
	check(Auto.normalize({"trigger":"weapon_hit","toward":"most_hp"}).args=={"trigger":"weapon_hit","toward":"most_hp"},"reactive and nondefault aim preserved")
	var native:=Starter.compile("thorn_wisp")
	check(native.has("spell"),"original manual spell compiles unchanged")
	if not native.has("spell"):get_tree().quit(1);return
	var old_proof:=Balance.new().evaluate(native.spell)
	check(old_proof.get("samples",0)==12 and old_proof.get("id","")==native.spell.data.mechanics,"original actual manual trial")
	var source:Dictionary=native.spell.data.source.duplicate(true)
	source.cast=Auto.normalize(source.cast).args
	source.style.fit="approximate"
	source.style.omissions=["timing"]
	var automatic:=Compiler.compile(source)
	check(automatic.has("spell"),"canonical automatic source independently compiles")
	if not automatic.has("spell"):get_tree().quit(1);return
	var proof:=Balance.new().evaluate(automatic.spell)
	check(proof.get("samples",0)==12 and proof.get("id","")==automatic.spell.data.mechanics and proof.get("damage",0)>0,"actual twelve-sample automatic proof")
	check(native.spell.data.mechanics!=automatic.spell.data.mechanics and automatic.spell.data.trigger=="auto" and Auto.allowed_spell(automatic.spell),"mechanics hash and trigger reflect actual auto cast")
	var live:=Book.new()
	live.reset(1,18027);live.enable_loadout(false);live.enter(1)
	check(live.issue(native.spell,1,old_proof).is_empty(),"normal book rejects a real proven manual spell")
	check(live.issue(automatic.spell,1,old_proof).is_empty(),"cannot relabel manual proof as auto proof")
	var offer:=live.issue(automatic.spell,1,proof)
	var stats:={"materials":0}
	check(not offer.is_empty() and live.bind_slot(offer.id,1,false,stats),"normal actual automatic proof binds first generated slot")
	var practice:=Book.new()
	practice.reset(2,18027);practice.enable_loadout(true);practice.enter(1)
	check(not practice.issue(native.spell,1,old_proof).is_empty(),"explicit offline practice retains actual manual spell fixture")
	var legacy:=Book.new()
	legacy.reset(3,18027);legacy.enter(1)
	check(not legacy.issue(native.spell,1,old_proof).is_empty(),"legacy authority continues accepting original manual")
	await _session()
	await _combat(automatic.spell,proof)
	get_tree().quit(1 if failures else 0)

func _session()->void:
	# Explicit native test-only transport. Live campaign authority is
	# selected independently of the test process flag.
	if not GameManager.explicit_fidelity_test():
		check(false,"fixture requires --fidelity-test")
		return
	var book:=Book.new()
	book.reset(4,18027)
	book.enable_loadout(false)
	book.enter(1)
	var session:=preload("res://scripts/prayer/PrayerSession.gd").new()
	var adapter:=preload("res://tests/ScriptedTransport.gd").new()
	adapter.script_calls=preload("res://tests/Weaving.gd").example()
	add_child(session)
	session.configure(adapter)
	session.enter(book,1,"en")
	session.enable(true)
	check(session.submit("Make a tiny dart zip out and chill the creature it stings"),"actual connected-mode session with explicit offline transport fixture")
	await adapter.until(get_tree(),session,["composing","checking"],60)
	check(session.showing_offer(),"actual Weave/illustration/offer path issues an auto spell")
	if session.showing_offer():
		var offer:Dictionary=session.current_offer()
		check(offer.spell.data.trigger=="auto" and "timing" in offer.spell.data.style.omissions and offer.spell.data.style.fit=="approximate","actual canonical offer discloses timing substitution")
		check(offer.report.samples==12 and offer.report.id==offer.spell.data.mechanics,"actual session validates automatic mechanics in all 12 samples")
		check(session.bind(false) and book.equipped.data.trigger=="auto","actual generated offer binds without manual trigger")
	check(adapter.valid_request and adapter.requests==3,"original typed wire calls remain valid")
	session.queue_free()
	await get_tree().process_frame

func _combat(spell,proof:Dictionary)->void:
	# Real normal campaign world: a controlled validated binding, no model
	# or input-driven attacks. Target arrives through the normal schedule.
	var main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene=main
	await get_tree().process_frame
	main.title_screen.find_child("BeginCampaign",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit()
	main.front.start.pressed.emit()
	await get_tree().process_frame
	check(GameManager.game_state=="interlude" and not GameManager.is_offline_practice(),"real normal campaign enters world")
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.director.interact(),"actual altar opens via world authority")
	var receipt:Dictionary=GameManager.book.issue(spell,90,proof)
	check(not receipt.is_empty() and GameManager.book.bind_slot(receipt.id,90,false,GameManager.player_stats),"actual normal world binds canonical automatic prayer")
	main.shop.continue_btn.pressed.emit()
	await get_tree().process_frame
	main.player.global_position=main.director.CENTER+main.director.next_gate()
	check(main.director.interact(),"actual next trial world marker advances without market")
	await get_tree().physics_frame
	var magic=main.wave_manager.magic
	check(magic!=null and GameManager.game_state=="fight","actual normal combat begins")
	if magic==null:main.queue_free();return
	var r=magic.runtimes[0]
	# No mouse aim, Q, movement or slot selection for the first attack.
	for i in 1200:
		if not GameManager.live(main.wave_manager._wave_id) or r.stats.damage>0:break
		await get_tree().physics_frame
	check(r.stats.casts>0 and r.stats.damage>0,"actual normal-world automatic cast hits without any input")
	if GameManager.game_state=="fight":
		var tick:int=r.tick
		var count:int=r.stats.casts
		get_tree().paused=true
		for i in 5:await get_tree().process_frame
		check(r.tick==tick and r.stats.casts==count,"actual pause freezes automatic runtime")
		get_tree().paused=false
	main.queue_free()
	await get_tree().process_frame
