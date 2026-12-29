extends CanvasLayer
## Standalone free reward. Never opens a shop or submits a prayer/provider call.
const Ui:=preload("res://scripts/ui/Ui.gd")
const Lines:=preload("res://scripts/prayer/DeityLines.gd")
const Art:=preload("res://scripts/spells/SpriteCompiler.gd")
const Icons:=preload("res://scripts/ui/PrayerIconStrip.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Draft:=preload("res://scripts/spells/UpgradeDraft.gd")
const Worker:=preload("res://scripts/spells/BalanceWorker.gd")
const BODY_ICONS:={"armor":preload("res://assets/icons/upg_armor.png"),"speed":preload("res://assets/icons/upg_speed.png"),"max_hp":preload("res://assets/icons/upg_max_hp.png")}
var main
var _worker:=Worker.new()
var _queued:=false
var _active:=false
var _owns_pause:=false
var _epoch:=0
var _run:=-1
var _generation:=-1
var _ticket:={}
var _contents:VBoxContainer
var _progress:Label
var _deadline:=0

func setup(owner:Node)->void:
	main=owner
	name="CombatBlessing"
	layer=70
	process_mode=Node.PROCESS_MODE_ALWAYS
	var shade:=ColorRect.new()
	shade.color=Color(0.055,0.05,0.085,0.91)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	var margins:=MarginContainer.new()
	shade.add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]:margins.add_theme_constant_override("margin_"+edge,180)
	for edge in ["top","bottom"]:margins.add_theme_constant_override("margin_"+edge,36)
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",Ui.box(Ui.BG,Ui.CONTROL_EDGE,24,16,2))
	margins.add_child(frame)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	frame.add_child(scroll)
	_contents=Ui.column(scroll,12)
	_contents.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_contents.size_flags_vertical=Control.SIZE_EXPAND_FILL
	hide()

func blocks_input()->bool:return _queued or _active

func enqueue(authority)->void:
	if blocks_input() or not GameManager.fidelity_mode or authority!=GameManager.book or not GameManager.live(GameManager.wave_id):return
	_queued=true
	_epoch+=1
	_run=GameManager.run_id
	_generation=GameManager.wave_id
	_raise.call_deferred(_epoch)

func _valid()->bool:
	return _active and _run==GameManager.run_id and GameManager.live(_generation) and GameManager.book.combat_blessing

func _raise(epoch:int)->void:
	if epoch!=_epoch or not _queued:return
	_queued=false
	if _run!=GameManager.run_id or not GameManager.live(_generation) or not GameManager.book.begin_combat_blessing():return
	_active=true
	_owns_pause=not get_tree().paused
	get_tree().paused=true
	if main.wave_manager.magic!=null:
		main.wave_manager.magic.clear_input()
	show()
	_draft()

func prewarm()->void:
	if blocks_input() or not GameManager.live(GameManager.wave_id):return
	var context:Dictionary=GameManager.book.prepare_combat_context()
	if not context.is_empty():_worker.submit({}, {"prepare":context})

func _draft()->void:
	if not _valid():return
	_ticket={"epoch":_epoch,"run":_run,"generation":_generation,"stamp":GameManager.book._stamp()}
	_worker.submit(_ticket,{"upgrade":GameManager.book.upgrade_context()})
	_deadline=Time.get_ticks_msec()+15000
	_render(true)

func _process(_delta:float)->void:
	var result:=_worker.poll()
	if not _active:return
	if not _valid():cancel();return
	if not _ticket.is_empty() and not result.is_empty() and result.ticket==_ticket:
		_accept(result.result)
	elif not _ticket.is_empty() and Time.get_ticks_msec()>=_deadline:
		# Proof time is capped by an ordinary, honest run-stat hand. No
		# unverified generated-spell edit can slip through a slow worker.
		_worker.cancel()
		_accept({})
	elif is_instance_valid(_progress) and not _ticket.is_empty():
		_progress.text=Ui.lang("Checking options…","Проверка вариантов…")+"  %d"%_worker.completed_trials()

func _accept(result:Dictionary)->void:
	if not _valid() or _ticket.get("stamp")!=GameManager.book._stamp():return
	if not GameManager.book.accept_choices(result):
		if not GameManager.book.accept_choices(Draft.ordinary(GameManager.book.upgrade_context())):return
	_ticket={}
	_render(false)

func _target(index:int)->void:
	if not _valid() or main.exit_dialog.is_open() or index==GameManager.book.selected_slot:return
	if GameManager.book.select_slot(index):_draft()

func _render(checking:bool)->void:
	Ui.clear(_contents)
	var book=GameManager.book
	var heading:=Ui.label(_contents,Ui.lang("Blessing · Level %d","Благословение · Уровень %d")%book.next_level(),28,Ui.GOLD)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if book.pending()>1:Ui.label(_contents,Ui.lang("%d choices remaining","Осталось выборов: %d")%book.pending(),16,Ui.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var slots:=Icons.new()
	_contents.add_child(slots)
	slots.bind_book(book,_target,book.selected_slot,42)
	slots.alignment=BoxContainer.ALIGNMENT_CENTER
	for index in book.all_spells().size():
		slots.get_node("Slot"+str(index+1)).name="BlessingTarget"+str(index)
	if checking:
		_progress=Ui.label(_contents,Ui.lang("Checking options…","Проверка вариантов…"),18,Ui.MINT)
		_progress.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		_progress.focus_mode=Control.FOCUS_ALL
		Ui.focus(_progress)
		return
	_progress=null
	var first:Button
	for index in book.choices.size():
		var card:Dictionary=book.choices[index]
		var c:Dictionary=card.change
		var panel:=PanelContainer.new()
		panel.add_theme_stylebox_override("panel",Ui.box(Ui.TILE,Ui.EDGE,10,9))
		_contents.add_child(panel)
		var row:=Ui.row(panel,12)
		var image:Texture2D=BODY_ICONS.get(c.field) if c.id<0 else Art.atlas(book.equipped.data.art[0]).idle[0].texture
		Ui.icon(row,image,48)
		var copy:=Ui.column(row,3)
		copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Ui.label(copy,Lines.upgrade_name(c,book.equipped),19,Ui.PALE,true)
		Ui.label(copy,Lines.scope(c,book.equipped)+" · "+Lines.delta(card,GameManager.player_stats),16,Ui.MINT,true)
		var choose:=Ui.button(row,"CombatChoose%d"%index,Ui.lang("Choose","Выбрать"),_choose.bind(card.id,_epoch),"gold",18)
		choose.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		if first==null:first=choose
	Ui.label(_contents,Ui.lang("Combat resumes after your choices. Changing a prayer retires its current casts; cooldown is kept.","Бой продолжится после выбора."),14,Ui.MUTED,true)
	if first!=null:Ui.focus(first)

func _choose(id:String,epoch:int)->void:
	if epoch!=_epoch or not _valid() or not _ticket.is_empty() or main.exit_dialog.is_open():return
	var book=GameManager.book
	var slot:int=book.selected_slot
	var previous:String=book.identity()
	# The book atomically verifies its chosen upgrade again. The active
	# slot must be able to adopt the same topology before we spend a credit.
	var choice:Dictionary={}
	for card in book.choices:
		if card.id==id:choice=card;break
	if choice.is_empty():return
	if choice.change.id>=0 and main.wave_manager.magic!=null:
		var verified:=Compiler.compile(book.equipped.data.source,true,book.copy_source,book.equipped.data.upgrades+[choice.change])
		if not verified.has("spell") or not main.wave_manager.magic.can_adopt_blessing(slot,verified.spell):return
	if not book.choose(id,GameManager.player_stats):return
	AudioBus.play_campaign("menu_confirm")
	if previous!=book.identity() and main.wave_manager.magic!=null:
		var adopted:bool=main.wave_manager.magic.adopt_blessing(slot,book.equipped)
		if not adopted:push_error("Verified combat blessing could not be adopted into its active slot")
	main.hud.update_hud(main.wave_manager.seconds_left())
	if book.pending()>0:_draft();return
	if not book.finish_combat_blessing():return
	_finish()
	prewarm()

func _finish()->void:
	_active=false
	_queued=false
	_epoch+=1
	_ticket={}
	_worker.cancel()
	hide()
	get_viewport().gui_release_focus()
	if _owns_pause:get_tree().paused=false
	_owns_pause=false

func cancel()->void:
	if not blocks_input():return
	if GameManager.book.combat_blessing:GameManager.book.close()
	_finish()

func _input(event:InputEvent)->void:
	if not blocks_input() or (is_instance_valid(main.exit_dialog) and main.exit_dialog.is_open()):return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.echo):get_viewport().set_input_as_handled()

func _exit_tree()->void:
	_worker.shutdown()
