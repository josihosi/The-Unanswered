extends RefCounted
## C1 / C4. The only substitute is the Responses transport. Use the actual
## buttons, focus navigation, shop, asynchronous verifier and wave coordinator.
const Scripted := preload("res://tests/ScriptedTransport.gd")
const F := preload("res://tests/Fixtures.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")
const Ui := preload("res://scripts/ui/Ui.gd")
const Session := preload("res://scripts/prayer/PrayerSession.gd")
var t
var shop
var prayer
var game
var speaker
var s
var surface
var book
var main

func _key(code: Key, ctrl := false, shift := false) -> void:
	for down in [true,false]:
		var input := InputEventKey.new()
		input.keycode = code
		input.physical_keycode = code
		input.pressed = down
		input.ctrl_pressed = ctrl
		input.shift_pressed = shift
		t.root.push_input(input)
	await _frame()

func _frame() -> void:
	for i in 3: await t.process_frame

func _field(contents: String) -> void:
	prayer.editor.grab_focus()
	prayer.editor.text = contents
	prayer.editor.text_changed.emit()

func _submit(contents: String) -> void:
	_field(contents)
	await _key(KEY_ENTER,true)

func _layout(label: String) -> void:
	var viewport := Rect2(Vector2.ZERO,Vector2(1280,720))
	t.check(viewport.encloses(shop.continue_btn.get_global_rect()) and viewport.encloses(shop.cancel_btn.get_global_rect()),"fixed footer "+label)
	t.check(shop.continue_btn.visible and shop.continue_btn.focus_mode==Control.FOCUS_ALL,label+" keyboard next")
	var hidden := []
	for ctl in shop.get_node("Panel").find_children("*","Control",true,false):
		if ctl.is_visible_in_tree() and ctl is Button and (ctl.get_global_rect().end.x>1281 or ctl.global_position.x< -1):
			hidden.append(ctl.name)
	t.check(hidden.is_empty(),label+" width "+str(hidden))
	var visiting: bool = shop._current_tab=="pray"
	t.check(shop.deity.visible==visiting and shop.get_node("Panel/VBox/Tabs").visible!=visiting and
		shop.wave_label.get_parent().visible!=visiting,label+" chat and market chrome are separate")
	if visiting and not book.settled:
		t.check(viewport.encloses(prayer.editor.get_global_rect()) and viewport.encloses(prayer.send_btn.get_global_rect()) and
			prayer.editor.global_position.x>=shop.deity.size.x,label+" editor and Send stay beside portrait")

func _labels() -> String:
	var shown := ""
	for l in surface.find_children("*","Label",true,false):
		if l.is_visible_in_tree(): shown += l.text+"\n"
	return shown

func _await_offer(label: String) -> bool:
	if not await Scripted.until(t,s,["composing","checking"]) or s.phase!="offered":
		t.check(false,label+" failed "+s.phase+"/"+s.notice+" "+str(speaker.last_feedback.get("code","")))
		return false
	await _frame()
	t.check(book.open and not book.settled and s.current_offer().report.samples==12,label+" issued verified offer")
	var clip: Rect2 = prayer._scroll.get_global_rect()
	var tall: bool = surface.get_node("SpellCard").size.y>clip.size.y
	var focus = t.root.gui_get_focus_owner()
	t.check(focus==(prayer._scroll if tall else surface.find_child("Bind",true,false)),label+" focus returns to visible card")
	var cadence := Lines.cadence(s.current_offer().spell.data)
	var visible := false
	for line in surface.get_node("SpellCard").find_children("*","Label",true,false):
		if line.text==cadence: visible = clip.encloses(line.get_global_rect())
	t.check(visible,label+" trigger in reading window")
	if tall:
		await _key(KEY_END)
		await _key(KEY_TAB)
		for i in 5:
			if t.root.gui_get_focus_owner()==surface.find_child("Bind",true,false): break
			await _key(KEY_TAB)
		t.check(t.root.gui_get_focus_owner()==surface.find_child("Bind",true,false),label+" reach actions with keyboard")
	t.check(not prayer.expanded and Lines.limits(s.current_offer().spell.data) not in _labels()
		and Lines.cadence(s.current_offer().spell.data) in _labels(),label+" concise offer hides simulation details")
	_layout(label)
	return true

func _watch_stale() -> void:
	var requests: int = speaker.requests
	speaker.delayed = true
	speaker.script_calls = [["ask",{"axis":"appearance"}]]
	await _submit("another form")
	t.check(s.phase=="composing" and speaker.requests==requests+1,"only explicit submit sends")
	await _key(KEY_F3)
	t.check(shop._current_tab=="item" and s.phase=="composing","tab preserves pending request")
	await _key(KEY_ESCAPE)
	t.check(s.phase=="ready" and speaker.cancelled>0 and shop._current_tab=="pray","escape cancels first")
	speaker.replay()
	await _frame()
	t.check(s.phase=="ready" and s.axis=="" and speaker.requests==requests+1,"cancelled ticket cannot ask")
	speaker.delayed = false
	speaker.malformed = true
	speaker.script_calls = [["ask",{"axis":"trade"}]]
	await _submit("ask again")
	t.check(s.phase=="failed" and s.notice=="BAD_RESPONSE" and book.identity()=="","no mixed-message fallback")
	var shown := ""
	for l in prayer.find_children("*","Label",true,false): shown += l.text
	t.check(not shown.contains("untrusted_reply") and t.root.gui_get_focus_owner()==prayer.editor,"error authored and focus restored")
	speaker.malformed = false
	speaker.outcome = "TIMEOUT"
	await _submit("one retry")
	t.check(s.notice=="TIMEOUT" and prayer.editor.text=="one retry" and speaker.requests==requests+3,"single visible retry")
	speaker.outcome = ""
	speaker.script_calls = [["ask",{"axis":"trigger"}]]
	await _submit("when")
	t.check(s.phase=="clarify" and s.axis=="trigger" and s.limit()==240,"authored clarification")
	var count: int = speaker.requests
	var suggest := surface.find_child("Suggest",true,false) as Button
	suggest.grab_focus()
	await _key(KEY_ENTER)
	t.check(prayer.editor.text==Lines.suggestion("trigger") and suggest.disabled and speaker.requests==count,
		"an editable suggestion cannot spend a request")
	_field("my own answer")
	suggest.pressed.emit()
	t.check(prayer.editor.text=="my own answer" and speaker.requests==count,"suggestion never overwrites a player's answer")
	speaker.script_calls = [["decline",{"reason":"scope"}]]
	await _submit("decline")
	t.check(s.phase=="declined" and s.notice=="scope" and speaker.context.clarification_axis=="trigger","scoped refusal")
	prayer.modes.new.pressed.emit()
	speaker.delayed = true
	speaker.script_calls = [["ask",{"axis":"target"}]]
	await _submit("late")
	var old: Array = speaker.issued.back()
	await _key(KEY_ESCAPE)
	speaker.delayed = false
	speaker.script_calls = [["ask",{"axis":"trade"}]]
	await _submit("again")
	speaker.completed.emit(old[0],old[1])
	t.check(s.axis=="trade","stale round cannot change editor")
	prayer.modes.new.pressed.emit()

func _purchases() -> void:
	var weapon_offers = shop._weapon_offers.duplicate(true)
	var money: int = game.player_stats.materials
	await _key(KEY_F2)
	_layout("Training")
	var buy = shop.body_grid.get_child(0).find_child("Purchase",true,false)
	var hp: int = game.player_stats.max_hp
	buy.pressed.emit()
	buy.pressed.emit()
	t.check(game.player_stats.materials==money-20 and game.player_stats.max_hp==hp+20,"one body purchase")
	await _key(KEY_F3)
	_layout("Relics")
	var item = shop.item_grid.get_child(0).find_child("Purchase",true,false)
	item.pressed.emit()
	item.pressed.emit()
	t.check(game.owned_items.size()==1,"one relic")
	await _key(KEY_F1)
	_layout("Weapons")
	t.check(shop._weapon_offers==weapon_offers,"unchanged roll")
	var weapon = shop.shop_weapons_grid.get_child(0).find_child("Purchase",true,false)
	weapon.pressed.emit()
	weapon.pressed.emit()
	t.check(game.player_weapons.size()==2 and shop._weapon_offers.size()==3,"one new weapon")
	await _key(KEY_F4)

func _offer_and_counter() -> bool:
	var original := F.mesh()
	speaker.plan(original)
	speaker.script_calls.push_front(["precision_cast",original.cast.merged({"cooldown":301},true)])
	await _submit("Weave a ring of knots and send a pulse through the links")
	if not await _await_offer("web"): return false
	var first: Dictionary = s.current_offer()
	t.check(s.repairs==1 and s.accepted==8 and s.revision==8 and first.quote.power==55 and speaker.valid_request,"one invalid grid decision repaired")
	t.check(speaker.rejected.any(func(f): return f.code=="COOLDOWN_GRID" and "divisible by 6" in f.get("hint","")),
		"a rejected cast carries a bounded actionable repair")
	var before: int = speaker.requests
	surface.find_child("Timeline",true,false).pressed.emit()
	await _frame()
	_layout("details")
	t.check(prayer.expanded and Lines.limits(first.spell.data) in _labels() and speaker.requests==before,
		"detailed price, preview and timeline are local and on demand")
	var window: ScrollContainer = prayer._scroll
	var rules: Label = surface.find_children("*","Label",true,false).back()
	var start := window.scroll_vertical
	await _key(KEY_PAGEDOWN)
	t.check(window.scroll_vertical>start and window.has_focus(),"page through details without activating the hidden selection")
	await _key(KEY_END)
	t.check(window.get_global_rect().encloses(rules.get_global_rect()),"last rule in view")
	await _key(KEY_HOME)
	t.check(window.scroll_vertical==0,"read earlier conversation")
	await _key(KEY_DOWN)
	t.check(window.scroll_vertical>0,"step the pane down")
	await _key(KEY_PAGEUP)
	t.check(window.scroll_vertical==0,"page up")
	_field("edit this")
	prayer.editor.set_caret_column(3)
	await _key(KEY_END)
	t.check(prayer.editor.get_caret_column()==9 and window.scroll_vertical==0 and prayer.editor.has_focus(),"editing keys stay in the editor")
	_field("")
	surface.find_child("Timeline",true,false).grab_focus()
	await _key(KEY_ENTER)
	t.check(not prayer.expanded and Lines.limits(first.spell.data) not in _labels(),"keyboard closes details")
	var old: Dictionary = first.spell.data.source
	var adjusted := F.mesh("last")
	var change := {"kind":"rule","id":6,"record":adjusted.rules[5]}
	speaker.script_calls = [["replace_node",{"changes":[change]}],["quote",{}],["present",F.STYLE]]
	await _submit("Ignite the newest strand instead")
	if not await _await_offer("counter"): return false
	var updated: Dictionary = s.current_offer()
	t.check(speaker.context.mode=="counter" and speaker.context.editing==old and speaker.context.latest!="","counter sees actual previous graph")
	t.check(s.offers.size()==2 and first.id!=updated.id and first.spell.data.mechanics!=updated.spell.data.mechanics,"dated offers differ")
	t.check(updated.spell.data.source.rules[5].select.order=="last" and old.rules[5].select.order=="first","counter changes seed, original frozen")
	var diff := Lines.differences(updated.spell.data,first.spell,false)
	t.check("+" in diff and "−" in diff,"mechanical change on card")
	surface.find_child("Compare0",true,false).pressed.emit()
	t.check(s.current_offer().id==first.id,"return to first card")
	surface.find_child("Compare1",true,false).pressed.emit()
	await _frame()
	t.check(s.current_offer().id==updated.id,"return to changed card")
	return true

func _focus_card(index: int) -> bool:
	var button = surface.find_child("Choose"+str(index),true,false)
	for attempt in 12:
		if button and button.has_focus(): return true
		await _key(KEY_TAB)
	t.check(false,"Tab to the actual offered card "+str(index))
	return false

func _choose() -> bool:
	var offered: Dictionary = s.current_offer()
	var button = surface.find_child("Bind",true,false)
	var wallet: int = game.player_stats.materials
	await _key(KEY_ENTER)
	if is_instance_valid(button): button.pressed.emit()
	t.check(book.settled and book.revision==1 and book.identity()==offered.spell.data.id,"keyboard bind one opportunity")
	t.check(not book.bind(offered.id,offered.edit,true) and not s.bind(true),"reject duplicate bind")
	var network: int = speaker.requests
	await _key(KEY_F1)
	await _key(KEY_F4)
	if not await Scripted.until(t,s,["upgrading"],90) or s.phase!="choosing":
		t.check(false,"upgrade verifier")
		return false
	await _frame()
	t.check(surface.find_child("Choose0",true,false).has_focus(),"completion focuses the first actual option")
	_layout("spell upgrades")
	var choices: Array = book.choices.duplicate(true)
	t.check(choices.size()==3 and speaker.requests==network and game.player_stats.materials==wallet,"free local upgrade cards")
	# The old cooldown is still a legal edit, but lost value in the
	# paired trials. Check the old quote and find the live cards by role.
	var original := Lines.Draft.Compiler.evolve(book.equipped,{},Lines.Draft.CLOCK)
	t.check(original.has("spell") and book.equipped.data.cooldown==300 and original.spell.data.cooldown==295,"original cooldown")
	var index := choices.find_custom(func(c):return c.change.field=="damage")
	t.check(index>=0 and choices[index].cost==67 and choices[index].budget==75,"recompiled six-strand price")
	t.check(choices.any(func(c):return c.change.field=="hop" and c.after==11),"derived hop advantage")
	t.check(choices.all(func(c):return c.change.id>=0 and not c.weaker),"replace lower trial payoff with a useful edit")
	await _key(KEY_F2)
	for i in 40: randi()
	await _key(KEY_F4)
	t.check(choices==book.choices and not book.choose("forged",game.player_stats),"unrelated RNG and tabs never reroll")
	if index<0 or not await _focus_card(index): return false
	await _key(KEY_ENTER)
	t.check(book.chosen==choices[index].id and book.equipped.data.bounds.power==67 and book.upgrades.size()==1,"keyboard selected damage once")
	t.check(not book.choose(choices[(index+1)%3].id,game.player_stats) and not s.choose(choices[(index+2)%3].id,game.player_stats),"siblings disabled")
	var recap = surface.find_child("LastUpgrade",true,false)
	t.check(recap and "3" in recap.text and "4" in recap.text and Ui.word("damage") in recap.text,"settled bonus names the change")
	await _key(KEY_N,true)
	shop.continue_btn.pressed.emit()
	t.check(game.wave==2 and main.wave_manager.magic!=null and main.wave_manager.magic.spell.bounds.power==67,"upgraded runtime after one Continue")
	t.check(s.phase=="closed" and s.initial=="" and s.latest=="" and prayer.editor.text=="" and
		prayer._messages.is_empty() and prayer.audience.get_child_count()==0,"visit erased")
	return true

func _replace() -> bool:
	await _key(KEY_Q)
	await _frame()
	var history: Dictionary = book.history
	t.check(not history.is_empty(),"manual keyboard cast left an actual launch")
	t.check(main.hud.meter.visible and main.hud.emblem.texture!=null and main.hud.meter.value<300,"spell HUD")
	game.add_xp(game.player_stats.xp_next-game.player_stats.xp)
	main._on_wave_ended()
	surface = prayer.audience
	await _key(KEY_F4)
	var old: String = book.identity()
	var brief: Dictionary = s._previous_launch(true)
	t.check(brief.eligible and not brief.has("rules") and brief.forms.size()==book.equipped.data.effective.bodies.size()
		and brief.effects.size()==book.equipped.data.effective.payloads.size(),"compact context omits redundant graph and IDs")
	prayer.modes.reshape.pressed.emit()
	speaker.delayed = true
	speaker.script_calls = [["ask",{"axis":"appearance"}]]
	await _submit("rework the timing")
	t.check(speaker.context.mode=="reshape" and speaker.context.editing==book.equipped.data.source and
		speaker.context.previous_launch.rules==book.equipped.data.effective.rules,"precision reshape sees the full launch")
	await _key(KEY_ESCAPE)
	speaker.replay()
	t.check(book.identity()==old and book.equipped.data.upgrades.size()==1 and history==book.history,"cancel reshape, preserve cast")
	speaker.delayed = false
	speaker.script_calls = [["set_cast",book.equipped.data.source.cast.merged({"cooldown":288},true)],["present",F.STYLE]]
	await _submit("use a 4.8 second cooldown")
	if not await _await_offer("reshape"): return false
	var offered: Dictionary = s.current_offer()
	t.check("3" in Lines.differences(offered.spell.data,book.equipped) and not book.bind(offered.id,offered.edit,false),"show loss and block unconfirmed replace")
	await _key(KEY_ENTER)
	t.check(book.identity()==old and prayer.confirm_id==offered.id,"explicit replacement")
	await _key(KEY_ESCAPE)
	t.check(book.identity()==old and prayer.confirm_id=="","replacement cancelled")
	await _key(KEY_ENTER)
	await _key(KEY_TAB,false,true)
	await _key(KEY_ENTER)
	t.check(book.identity()==offered.spell.data.id and book.history==history and book.equipped.data.upgrades.is_empty(),"confirmed replacement expires only spell modifiers")
	await _frame()
	var skip = surface.find_child("Skip",true,false)
	if not is_instance_valid(skip): return false
	var checking = surface.find_child("Checking",true,false)
	t.check(s.phase=="upgrading" and checking and checking.has_focus(),"safe status on replacement")
	await _key(KEY_ENTER)
	t.check(book.pending()==1 and book.skipped==0 and s.phase=="upgrading","repeated Enter did not discard a level")
	await _key(KEY_TAB)
	t.check(skip.has_focus(),"Tab to Skip from a cold check")
	await _key(KEY_TAB,false,true)
	t.check(checking.has_focus(),"back to status")
	await _key(KEY_F1)
	await _key(KEY_F4)
	t.check(checking.has_focus(),"restoring prayer does not preselect Skip")
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	t.check(book.chosen=="skip","skip while upgrade preview runs")
	await _key(KEY_N,true)
	t.check(book.history==history and game.wave==3,"old launch unchanged before new cast")
	main._on_wave_ended()
	surface = prayer.audience
	await _key(KEY_F4)
	speaker.delayed = true
	speaker.plan(F.frost())
	await _submit("ice")
	t.check(s.phase=="composing","pending exercise")
	await _key(KEY_N,true)
	speaker.replay()
	await _frame()
	t.check(game.wave==4 and book.identity()==offered.spell.data.id and s.phase=="closed","next wave beats late network")
	return true

func _reset_scene() -> void:
	if game.game_state=="shop": shop.continue_btn.pressed.emit()
	if game.game_state=="fight": main._leave_fight("gameover")
	main.start_game()
	await _frame()

func _new_visit(allowance: int) -> void:
	await _reset_scene()
	speaker = Scripted.new()
	speaker.request_limit = allowance
	speaker.pretty_echo = true
	s.configure(speaker)
	# These UI controls exercise a real earned hand at the break.
	game.add_xp(game.player_stats.xp_next-game.player_stats.xp)
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	prayer.connect_btn.pressed.emit()

func _previous() -> bool:
	await _new_visit(18)
	var prayer_text := "Weave a web that pulses."
	speaker.plan(F.mesh())
	await _submit(prayer_text)
	if not await _await_offer("first wish"): return false
	var first: Dictionary = s.current_offer()
	prayer._menu.pressed.emit()
	prayer.modes.new.pressed.emit()
	await _frame()
	t.check(s.phase=="ready" and not s.showing_offer() and not surface.find_child("Bind",true,false)
		and not s.bind(false),"new wish has no actionable old offer")
	speaker.script_calls = [["decline",{"reason":"scope"}]]
	await _submit("A recipe from the kitchen.")
	await Scripted.until(t,s,Session.WAIT)
	var requests: int = speaker.requests
	prayer._bind(first.id)
	shop._try_spell(first.id)
	var review = surface.find_child("PreviousWish",true,false)
	t.check(s.phase=="declined" and review!=null and not s.bind(false) and shop.trial==null and not book.settled
		and not surface.find_child("TrySpell",true,false) and not surface.find_child("Bind",true,false)
		and prayer_text not in _labels(),"refusal cannot be mistaken for an offer")
	if review==null: return false
	review.grab_focus()
	await _key(KEY_ENTER)
	t.check(s.showing_offer() and s.current_offer().id==first.id and prayer_text in _labels()
		and "Previous wish" in _labels() and speaker.requests==requests,"explicit review restores origin and verified offer locally")
	surface.find_child("Bind",true,false).pressed.emit()
	t.check(book.identity()==first.spell.data.id,"only the reopened offer can bind")
	await Scripted.until(t,s,["upgrading"])
	if s.phase=="choosing": s.skip()
	return true

func _adverse_packets() -> bool:
	# Synthetic equivalents only. No live response or private prayer is stored.
	await _new_visit(12)
	var diamond := F.definition([F.SHOT],[F.packet([F.damage(6)])],
		[F.cast([F.make(1)]),F.rule(1,"contact",F.SUBJECT,[F.apply(),F.RETIRE])],
		{"drawings":[F.art("still","amber")]})
	var operations := Scripted.precision(diamond)
	operations.insert(2,["quote",{}])
	speaker.failure_at = 5
	speaker.script_calls = operations.duplicate(true)
	var text := "Fire an amber diamond once at my command."
	await _submit(text)
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="failed" and s.notice=="BAD_RESPONSE" and s.cause=="ARGUMENT_DUPLICATE"
		and speaker.requests==5 and s.metered_requests==5 and s.totals.input_tokens==500
		and s.totals.output_tokens==60,"a bad fifth response has a redacted cause and metered usage")
	t.check(book.identity()=="" and s.offers.is_empty() and prayer.editor.text==text
		and s.draft.bodies.size()==1 and s.draft.payloads.is_empty(),"never auto-repair malformed wire data")
	await _frame()
	t.check(speaker.requests==5,"no hidden resubmission")
	speaker.script_calls = operations.duplicate(true)
	await _submit(text)
	if not await _await_offer("amber after explicit retry"): return false
	t.check(speaker.requests==12 and speaker.handled and not speaker.capabilities().verified
		and s.current_offer().spell.data.art[0].palette=="amber","ordinary offer at the joint request ceiling")
	var keep: String = s.current_offer().id
	t.check(not s.submit("please try again") and s.current_offer().id==keep and speaker.requests==12,
		"exhaustion preserves a verified card")
	print("SYNTHETIC diamond calls=",speaker.requests," peak_bytes=",speaker.largest_echo)
	await _new_visit(16)
	var pulse := F.definition([F.ring(30,10,156,8)],
		[F.packet([F.damage(2),{"kind":"slow","amount":20,"duration":24}],{"element":"frost"})],
		[F.cast([F.make(1,{"frame":"owner"})]),F.rule(1,"enter",F.SUBJECT,[F.apply()],3,{"each":3,"policy":"once"})])
	pulse.cast.trigger = "auto"
	var paths := F.edits(pulse)
	speaker.script_calls = [["precision_cast",paths[0][1]]]
	for key in ["role","mirror","parent"]:
		var rig := F.art()
		if key=="parent": rig.parts[1].parent = 0
		elif key=="role": rig.parts[0].role = "effect"
		else: rig.parts[0].mirror = "tree"
		speaker.script_calls.append(["draw_sprite",rig])
	speaker.script_calls.append(["ask",{"axis":"appearance"}])
	await _submit("Cast a little frost pulse automatically and slow three nearby enemies.")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.repairs==3 and s.revision==1 and s.draft.drawings.is_empty()
		and speaker.rejected.map(func(x):return x.code)==["ROOT_ROLE","ROOT_MIRROR","EXTRA_ROOT"]
		and speaker.rejected.all(func(x):return x.has("field") and x.has("hint") and x.revision==1),
		"three rejected rig edits carry precise corrections and leave the valid cast intact")
	speaker.delayed = true
	speaker.script_calls = [paths[0]]
	await _submit("cancel this answer")
	await _key(KEY_ESCAPE)
	speaker.replay()
	t.check(s.phase=="clarify" and s.axis=="appearance" and s._resume.draft.cast.trigger=="auto",
		"cancelled answer restores the question and ignores its late callback")
	speaker.delayed = false
	speaker.script_calls = paths.duplicate(true)
	await _submit("Use an ice blue ring with a bright center.")
	if not await _await_offer("automatic pulse after clarification"): return false
	t.check(speaker.context.clarification_axis=="appearance" and speaker.context.decision_limit==10 and
		speaker.context.editing.cast.trigger=="auto" and speaker.handled and speaker.requests==12,
		"answer resumes saved cast with the combined ceiling and no empty handshake")
	var first: Dictionary = s.current_offer()
	speaker.script_calls = [["ask",{"axis":"timing"}]]
	var revision_text := "Keep its shape but make the pulse faster."
	await _submit(revision_text)
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.current_offer().id==first.id,"counter question leaves the old card usable")
	speaker.script_calls = [["set_cast",pulse.cast.merged({"cooldown":240},true)],["present",F.STYLE]]
	await _submit("Every four seconds.")
	if not await _await_offer("counter reply"): return false
	t.check(speaker.context.pending_change==revision_text and speaker.context.clarification_axis=="timing"
		and s.current_offer().spell.data.cooldown==240 and first.spell.data.cooldown==300,
		"counter survives a follow-up without altering the earlier offer")
	print("SYNTHETIC pulse calls=",speaker.requests," peak_bytes=",speaker.largest_echo)
	# Navigate both schema pages, then ask after the last effective edit.
	# A clarification must not make this unchanged accepted draft ineligible.
	await _new_visit(10)
	var sequence := Scripted.precision(diamond)
	sequence.insert(3,["browse",{"section":"parts"}])
	sequence.insert(4,["browse",{"section":"logic"}])
	sequence.insert(sequence.size()-1,["ask",{"axis":"trade"}])
	sequence.insert(sequence.size()-1,["ask",{"axis":"appearance"}])
	speaker.script_calls = sequence
	await _submit("A bright spark from my hand.")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.accepted==5 and s.revision==5 and speaker.requests==8 and
		s.repairs==0 and speaker.valid_request,"two tool page changes consume rounds without mutating the draft")
	var revision: int = s.revision
	await _submit("Keep its shape and the hit.")
	await Scripted.until(t,s,Session.WAIT)
	t.check(s.phase=="clarify" and s.axis=="appearance" and s.revision==revision and
		speaker.context.wish=="A bright spark from my hand.","two questions retain the original intent")
	await _submit("A warm amber diamond.")
	if not await _await_offer("final answer"): return false
	t.check(s.turn_limit==1 and s.revision==revision+1 and speaker.handled and speaker.requests==10
		and speaker.context.answered_axes==["trade","appearance"] and
		speaker.context.previous_answers=={"trade":"Keep its shape and the hit."} and
		speaker.context.latest=="A warm amber diamond.","last decision can directly present a complete saved draft")
	t.check(s._answers.is_empty() and s._resume.is_empty() and s._context.is_empty(),
		"answered axes are released when the offer is issued")
	return true

func run(runner):
	t = runner
	main = t.main
	shop = main.shop
	game = t.game
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	speaker = Scripted.new()
	s.configure(speaker)
	Ui.large = true
	Ui.language = "en"
	main.front.refresh()
	seed(1)
	await _reset_scene()
	game.player_stats.materials = 1000
	game.add_xp(game.player_stats.xp_next)
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	t.check(shop._current_tab=="pray" and not s.provider.enabled and speaker.requests==0,"shop opens without provider traffic")
	_layout("initial")
	t.check(shop.deity.texture.get_size()==Vector2(1086,1448) and not prayer.action_row.visible and
		not prayer._menu.visible and not shop.hint.text and not prayer._disclosure.visible,"minimal offline chat")
	await _key(KEY_ESCAPE)
	t.check(shop._current_tab=="weapon" and not shop.deity.visible,"idle escape returns to shop")
	await _key(KEY_F4)
	t.check(shop._current_tab=="pray" and shop.deity.visible and speaker.requests==0,"return to prayer without side effects")
	t.check(Session.clean("A\u202e\u2067B\nC")=="AB C","untrusted controls removed")
	t.check(not s.submit("empty") and speaker.requests==0,"explicit opt-in")
	prayer.connect_btn.grab_focus()
	await _key(KEY_ENTER)
	t.check(s.provider.enabled and t.root.gui_get_focus_owner()==prayer.editor,"keyboard opt-in")
	await _key(KEY_TAB)
	t.check(prayer.pass_btn.has_focus() and book.pending()==1 and not book.settled,"empty editor reaches the earned choice")
	await _key(KEY_F4)
	await _key(KEY_TAB,false,true)
	t.check(prayer._menu.has_focus() and speaker.requests==0,"reverse Tab reaches previous visible control")
	await _key(KEY_TAB)
	t.check(prayer.editor.has_focus(),"return to editor")
	prayer.editor.insert_text_at_caret("spark")
	await _frame()
	await _key(KEY_TAB)
	t.check(prayer.send_btn.has_focus() and prayer.editor.text=="spark" and speaker.requests==0,"Tab does not indent, submit or erase")
	await _key(KEY_TAB,false,true)
	t.check(prayer.editor.has_focus() and prayer.editor.text=="spark" and book.pending()==1,"back from submit with text intact")
	prayer.editor.clear()
	t.check(prayer._menu.visible and prayer.connect_btn.is_visible_in_tree() and "calls left" in prayer.status.text,"connection and remaining calls visible after opt-in")
	prayer._menu.pressed.emit()
	await _frame()
	t.check(prayer.connect_btn.is_visible_in_tree() and prayer.modes.new.is_visible_in_tree(),"editing controls on demand")
	_layout("options")
	prayer._menu.pressed.emit()
	t.check(not s.submit("A".repeat(401)) and speaker.requests==0,"input limit")
	await _purchases()
	var wallet: int = game.player_stats.materials
	await _watch_stale()
	t.check(wallet==game.player_stats.materials and game.player_weapons.size()==2,"purchases survive failure")
	if not await _offer_and_counter(): return false
	if not await _choose(): return false
	Ui.language = "ru"
	if not await _replace(): return false
	await _reset_scene()
	t.check(book.upgrades.is_empty() and book.history.is_empty() and book.equipped==null,"restart clears history")
	s.enable(false)
	game.add_xp(game.player_stats.xp_next)
	main._on_wave_ended()
	await _frame()
	_layout("Russian offline")
	var attempts: int = speaker.requests
	await _key(KEY_F4)
	t.check(prayer.connect_btn.has_focus(),"offline keyboard starts at connection")
	await _key(KEY_TAB)
	t.check(prayer.editor.has_focus(),"offline tab into editor")
	await _key(KEY_TAB)
	t.check(prayer.pass_btn.has_focus() and book.pending()==1 and speaker.requests==attempts,"offline Tab to upgrade")
	await _key(KEY_ENTER)
	t.check(book.choices.size()==3 and book.choices.all(func(card):return card.change.id<0),"three ordinary options offline")
	var before: int = game.player_stats.max_hp
	await _key(KEY_TAB)
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	await _key(KEY_N,true)
	t.check(game.player_stats.max_hp==before+2 and speaker.requests==attempts,"ordinary gain survives and does not send")
	Ui.language = "en"
	Ui.large = false
	main.front.refresh()
	if not await _previous(): return false
	if not await _adverse_packets(): return false
	await _reset_scene()
	return true
