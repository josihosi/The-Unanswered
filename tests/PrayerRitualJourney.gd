extends Node
## Native full altar visit with explicit scripted transport. Delayed packets
## expose genuine proposal, worker check, accepted candidate and final offer.
## No provider credentials or real player input/data is used.
const Scripted:=preload("res://tests/ScriptedTransport.gd")
const Weaving:=preload("res://tests/Weaving.gd")
const Art:=preload("res://scripts/spells/SpriteCompiler.gd")
const Ui:=preload("res://scripts/ui/Ui.gd")
var main
var prayer
var session
var adapter:Scripted
var ritual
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
func wait_requests(target:int,seconds:=90)->bool:
	var deadline:=Time.get_ticks_msec()+seconds*1000
	while adapter.requests<target and session.phase in ["composing","checking"] and Time.get_ticks_msec()<deadline:
		if session.phase=="checking":OS.delay_msec(8)
		await get_tree().process_frame
	await frames()
	return adapter.requests==target
func send(delayed:bool)->int:
	adapter.delayed=delayed
	var calls:=Weaving.example()
	# Visit revisions survive a cancelled provisional offer. The explicit
	# fixture must return the actual fresh opaque drawing/proposal handles.
	calls[1][1].drawing=session.revision+1
	calls[2][1].proposal=session.revision+2
	adapter.script_calls=calls
	adapter.outcome=""
	var before:=adapter.requests
	prayer.editor.text="A tiny dart that chills creatures"
	prayer._type();prayer.send()
	return before
func cue(id:String)->int:
	return AudioBus._fixture_events.filter(func(e):return e.id==id).size()
func blank_stage()->bool:
	var facts:Dictionary=session.cinematic_facts()
	return facts.stage=="unknown" and facts.carrier=="" and facts.motion=="" and facts.effect=="" and session.cinematic_art().is_empty()
func current_categories(stage:String)->bool:
	var facts:Dictionary=session.cinematic_facts()
	return facts.stage==stage and facts.carrier=="projectile" and facts.motion=="straight" and facts.effect=="mixed" and "damage" in facts.effects and "control" in facts.effects and facts.trigger=="auto"
func geometry()->bool:
	return inside(ritual) and inside(prayer.audience.find_child("RitualIngredients",true,false)) and inside(prayer.audience.find_child("RitualCaption",true,false)) and inside(main.shop.cancel_btn)
func _run()->void:
	if not GameManager.explicit_fidelity_test():get_tree().quit(2);return
	main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main);get_tree().current_scene=main
	await frames()
	var large:bool="--large-forge" in OS.get_cmdline_user_args()
	if large:
		main.title_screen.find_child("OpenOptions",true,false).pressed.emit();await frames()
		main.front.options.find_child("Text",true,false).pressed.emit();await frames()
		main.front.options.find_child("Return",true,false).pressed.emit();await frames()
		check(Ui.large,"actual large type settings selected")
	main.title_screen.find_child("BeginCampaign",true,false).pressed.emit()
	main.front.choose_pilgrim.pressed.emit();main.front.start.pressed.emit()
	await frames()
	prayer=main.shop.prayer;session=prayer.session
	adapter=Scripted.new();session.configure(adapter)
	main.player.global_position=main.director.CENTER+main.director.altar
	check(main.director.interact(),"actual normal world opens Vesper's altar")
	await frames()
	prayer.connect_btn.pressed.emit();await frames()
	if large:GameManager.reduced_motion=true
	AudioBus.fixture_reset()
	var base:=send(true)
	check(await wait_requests(base+1),"real first request is held by scripted transport")
	ritual=prayer._cinematic
	check(cue("ritual_open")==1 and AudioBus._ritual_active and AudioBus._ritual_target==0.35,"actual pending request begins one quiet indeterminate audio bed")
	check(blank_stage() and ritual.ingredients.stage=="unknown" and ritual.actual_texture==null,"empty ritual does not predict gameplay before a response")
	check(geometry(),"full forge labels and Cancel fit current screen")
	adapter.replay()
	check(await wait_requests(base+2),"accepted priced plan requests real illustration")
	check(session.phase=="composing" and current_categories("proposed") and ritual.ingredients.stage=="proposed" and ritual.actual_texture==null,"known symbolic proposal shows actual priced shape, motion, effects, no invented art")
	check(geometry(),"lit proposal labels and actual cancel remain visible")
	check(cue("ritual_proposal")==1 and AudioBus._ritual_target==0.46,"actual accepted proposal advances audio once")
	if not large:
		ritual._process(0.25)
		var pulse:float=ritual._forge_age
		var clock:float=ritual._time
		prayer._redraw_audience();await frames()
		check(ritual==prayer._cinematic and ritual._forge_age>=pulse and ritual._time>=clock,"same proposal and redraw preserve continuous forge")
	else:check(not ritual.is_processing() and ritual._forge_age==1.0,"reduced motion presents known proposal immediately")
	main.shop.cancel_btn.pressed.emit();await frames()
	check(blank_stage() and ritual.ingredients.stage=="unknown" and not ritual.visible,"actual cancel retires previously known proposed facts")
	check(cue("ritual_cancel")==1 and cue("ritual_proposal")==1 and not AudioBus._ritual_active,"cancel retires bed and no redraw duplicates proposal")
	adapter.replay();await frames()
	check(blank_stage() and not ritual.visible and adapter.requests==base+2,"stale cancelled illustration cannot relight any sigil")

	# Return a genuine provider failure AFTER an accepted priced design.
	base=send(true)
	check(await wait_requests(base+1),"new request after cancel")
	adapter.outcome="UNAVAILABLE"
	adapter.replay()
	check(await wait_requests(base+2) and current_categories("proposed"),"actual proposal exists before failure")
	adapter.replay();await frames()
	check(session.phase=="failed" and blank_stage() and ritual.ingredients.stage=="unknown" and not ritual.visible and prayer.editor.editable,"real accepted-proposal failure retires facts and allows retry")
	check(cue("ritual_cancel")==2 and not AudioBus._ritual_active,"actual provider failure retires bed without release")
	var witness:Dictionary={"proposed":0,"checking":0,"tested":0,"offered":0,"wrong":0}
	var observed:Callable=func():
		var facts:Dictionary=session.cinematic_facts()
		var stage:String=facts.stage
		if stage=="unknown":return
		if stage not in ["proposed","checking","tested","offered"]:witness.wrong+=1;return
		witness[stage]+=1
		if not current_categories(stage):witness.wrong+=1
		if ritual.ingredients.stage!=stage:witness.wrong+=1
		if stage in ["checking","tested","offered"]:
			var art:Dictionary=session.cinematic_art()
			if art.is_empty() or ritual.actual_texture!=Art.atlas(art).idle[0].texture:witness.wrong+=1
		elif ritual.actual_texture!=null:witness.wrong+=1
	session.changed.connect(observed)
	# Standard: hold each real tool response until the visible beat is
	# observed. Large: immediate packet delivery (fast request path).
	base=send(not large)
	if not large:
		check(await wait_requests(base+1),"third request held")
		adapter.replay()
		check(await wait_requests(base+2) and current_categories("proposed"),"proposal beat remains until genuine illustration response")
		adapter.replay()
		check(session.phase=="checking" and current_categories("checking") and ritual.ritual_phase=="checking","actual native worker begins checking the real candidate")
		check(await wait_requests(base+3),"actual native proof completed before final offer request")
		check(session.phase=="composing" and current_categories("tested") and ritual.ritual_phase=="tested" and ritual.actual_texture!=null,"real tested candidate during pending final comparison, not a finished offer")
		check(geometry() and not session.showing_offer(),"tested candidate still cancellable, no premature Bind")
		adapter.replay()
	await Scripted.until(get_tree(),session,["composing","checking"],90)
	session.changed.disconnect(observed)
	check(session.showing_offer() and adapter.requests==base+3,"actual 3-call typed protocol ends in a checked offer")
	if not session.showing_offer():_finish();return
	await frames()
	check(witness.proposed>0 and witness.checking>0 and witness.tested>0 and witness.offered>0 and witness.wrong==0,"all genuine semantic transitions match native events and real compiled art")
	check(current_categories("offered") and ritual.ritual_phase=="offered" and inside(prayer.audience.find_child("Bind",true,false)) and inside(prayer.audience.find_child("TrySpell",true,false)),"accepted offer sprite and both immediate real actions visible")
	if large:check(ritual._reveal==1.0 and ritual._forge_age==1.0 and not ritual.is_processing(),"fast reduced-motion final offer is static and immediate")
	check(cue("ritual_open")==3 and cue("ritual_proposal")==3 and cue("ritual_check")==1 and cue("ritual_tested")==1 and cue("ritual_release")==1 and not AudioBus._ritual_active,"actual stages requested one distinct sonic cue per turn and tested offer")
	var offer_id:String=session.current_offer().id
	var old_texture:Texture2D=ritual.actual_texture
	var refinements:=adapter.requests
	adapter.delayed=true;adapter.script_calls=Weaving.example()
	prayer.editor.text="Make it brighter";prayer._type();prayer.send()
	check(await wait_requests(refinements+1),"explicit revision starts one actual request")
	check(blank_stage() and ritual.ingredients.stage=="unknown" and ritual.actual_texture==null,"new revision does not borrow old offered facts or sprite")
	main.shop.cancel_btn.pressed.emit();await frames()
	check(session.showing_offer() and session.current_offer().id==offer_id and ritual.reveal_token==offer_id and ritual.actual_texture==old_texture and ritual._reveal==1.0,"cancel restores genuine old offer without replaying reveal")
	adapter.replay();await frames()
	check(session.current_offer().id==offer_id and adapter.requests==refinements+1,"stale revision cannot replace restored offer")
	check(cue("ritual_open")==4 and cue("ritual_cancel")==3 and cue("ritual_release")==1 and not AudioBus._ritual_active,"restored old offer never repeats release after cancellation or stale reply")
	var bind:Button=prayer.audience.find_child("Bind",true,false)
	check(inside(bind) and not bind.disabled,"real bind remains immediate after review")
	bind.pressed.emit();await frames()
	check(GameManager.book.has_attack() and blank_stage() and not ritual.visible and ritual.ingredients.stage=="unknown","actual binding retires ceremony, no still-running animation")
	_finish()
func _finish()->void:
	if is_instance_valid(main):main.queue_free()
	await get_tree().process_frame
	check(AudioBus._room=="title" and AudioBus._realm=="" and not AudioBus._ritual_active,"actual scene destruction retires ambience and ritual")
	print("RESULT prayer ritual journey checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
