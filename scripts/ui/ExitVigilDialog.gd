extends CanvasLayer
## One-purpose modal for abandoning a current campaign vigil. This helper
## owns presentation/input and temporary pause only. The owner callback is
## solely responsible for abandoning the game generation / exiting; no
## progression, persistence, provider, or combat state is changed here.
const Ui:=preload("res://scripts/ui/Ui.gd")
const REALMS:="realms"
const QUIT:="quit"

var backdrop:ColorRect
var panel:PanelContainer
var title_label:Label
var body_label:Label
var keep_button:Button
var abandon_button:Button
var _open:=false
var _kind:=""
var _prior_paused:=false
var _prior_focus:WeakRef
var _confirm_callback:=Callable()
var _cancel_callback:=Callable()

func _ready()->void:
	name="ExitVigilDialog"
	layer=100
	process_mode=Node.PROCESS_MODE_ALWAYS
	backdrop=ColorRect.new()
	backdrop.name="ModalShield"
	backdrop.color=Color(Ui.VOID,0.84)
	backdrop.mouse_filter=Control.MOUSE_FILTER_STOP
	backdrop.mouse_force_pass_scroll_events=false
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	center.name="ModalCenter"
	center.mouse_filter=Control.MOUSE_FILTER_STOP
	center.mouse_force_pass_scroll_events=false
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel=PanelContainer.new()
	panel.name="ConfirmAbandon"
	center.add_child(panel)
	Ui.surface(panel,Ui.TILE,24)
	var column:=Ui.column(panel,14)
	title_label=Ui.label(column,"",24,Ui.PALE,true)
	title_label.name="Purpose"
	body_label=Ui.label(column,"",16,Ui.MUTED,true)
	body_label.name="Consequence"
	keep_button=Ui.button(column,"KeepPlaying","",cancel,"gold",18)
	abandon_button=Ui.button(column,"Abandon","",confirm,"normal",17)
	keep_button.focus_next=keep_button.get_path_to(abandon_button)
	keep_button.focus_previous=keep_button.get_path_to(abandon_button)
	abandon_button.focus_next=abandon_button.get_path_to(keep_button)
	abandon_button.focus_previous=abandon_button.get_path_to(keep_button)
	keep_button.focus_neighbor_bottom=keep_button.get_path_to(abandon_button)
	abandon_button.focus_neighbor_top=abandon_button.get_path_to(keep_button)
	hide()
	set_process_input(false)

func is_open()->bool:
	return _open

func request(kind:String,on_confirm:Callable,pending_prayer:=false,on_cancel:Callable=Callable())->bool:
	# A repeated OS close must never silently escalate an already visible
	# Return dialog to Exit, and an invalid owner request cannot freeze play.
	if _open or kind not in [REALMS,QUIT] or not on_confirm.is_valid() or not is_inside_tree() or not is_instance_valid(panel):return false
	_kind=kind
	_confirm_callback=on_confirm
	_cancel_callback=on_cancel
	_prior_paused=get_tree().paused
	var focused:=get_viewport().gui_get_focus_owner()
	_prior_focus=weakref(focused) if is_instance_valid(focused) else null
	_restyle(pending_prayer)
	_open=true
	show()
	get_tree().paused=true
	get_viewport().gui_release_focus()
	set_process_input(true)
	keep_button.grab_focus()
	Ui.focus(keep_button)
	return true

func _restyle(pending_prayer:bool)->void:
	panel.custom_minimum_size.x=660.0 if Ui.large else 560.0
	body_label.custom_minimum_size.x=612.0 if Ui.large else 512.0
	title_label.text=Ui.lang("Exit the game?" if _kind==QUIT else "Return to realms?",
		"Выйти из игры?" if _kind==QUIT else "Вернуться к мирам?")
	body_label.text=Ui.lang("This vigil will be abandoned, and you cannot resume it. Your saved Chronicle and unlocks stay.",
		"Это испытание будет прервано без возможности продолжить. Сохранённые хроника и открытия останутся.")
	if pending_prayer:
		body_label.text+="\n"+Ui.lang("The pending prayer will be canceled here. A submitted request may still incur charges.",
			"Ожидающая молитва будет отменена здесь. Отправленный запрос может подлежать оплате.")
	keep_button.text=Ui.lang("Keep playing","Продолжить игру")
	abandon_button.text=Ui.lang("Abandon and exit" if _kind==QUIT else "Abandon and return",
		"Прервать и выйти" if _kind==QUIT else "Прервать и вернуться")
	Ui.typeface(title_label,24,Ui.PALE,true)
	Ui.typeface(body_label,16,Ui.MUTED,true)
	Ui.decor(keep_button,"gold",18)
	Ui.decor(abandon_button,"normal",17)
	# One restrained warning outline; the destructive action is never
	# visually primary, and its label communicates consequences in words.
	abandon_button.add_theme_stylebox_override("normal",Ui.box(Ui.RAISED,Ui.WARN,12,8))
	abandon_button.add_theme_stylebox_override("hover",Ui.box(Ui.HOVER_BG,Ui.WARN,12,8))
	abandon_button.add_theme_stylebox_override("pressed",Ui.box(Ui.PRESSED_BG,Ui.WARN,12,8))
	abandon_button.add_theme_color_override("font_color",Ui.WARN)
	abandon_button.add_theme_color_override("font_focus_color",Ui.WARN)
	abandon_button.add_theme_color_override("font_hover_color",Ui.WARN)
	abandon_button.add_theme_color_override("font_pressed_color",Ui.WARN)
	abandon_button.add_theme_color_override("font_hover_pressed_color",Ui.WARN)
	keep_button.custom_minimum_size.y=Ui.font(42)
	abandon_button.custom_minimum_size.y=Ui.font(42)

func _dismiss()->void:
	_open=false
	hide()
	set_process_input(false)
	get_viewport().gui_release_focus()

func cancel()->void:
	if not _open:return
	var kind:=_kind
	var callback:=_cancel_callback
	var old_focus:=_prior_focus
	_dismiss()
	_clear()
	get_tree().paused=_prior_paused
	if old_focus!=null:
		var old:Control=old_focus.get_ref() as Control
		if is_instance_valid(old) and old.is_inside_tree() and old.is_visible_in_tree() and not (old is Button and old.disabled):
			old.grab_focus()
	if callback.is_valid():callback.call(kind)

func confirm()->void:
	if not _open:return
	var kind:=_kind
	var callback:=_confirm_callback
	_dismiss()
	_clear()
	# Leave the tree paused. The owner must first invalidate/retire the
	# active generation, then return to realms or quit. Never let a combat
	# tick or late prayer request run between confirmation and retirement.
	if callback.is_valid():callback.call(kind)

func _clear()->void:
	_kind=""
	_confirm_callback=Callable()
	_cancel_callback=Callable()
	_prior_focus=null

func _input(event:InputEvent)->void:
	if not _open:return
	# Explicit modal keyboard/gamepad trap: movement, invocations and shop
	# shortcuts cannot slip through while the dialog is showing. GUI mouse
	# clicks are handled by the full-screen blocking Control; the owner
	# can also gate its own raw input handlers while this modal is active.
	if event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey or event is InputEventJoypadButton):return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():return
	if event.is_action_pressed("ui_cancel"):
		cancel()
		return
	if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var current:=get_viewport().gui_get_focus_owner()
		if current==keep_button:abandon_button.grab_focus()
		else:keep_button.grab_focus()
		return
	if event.is_action_pressed("ui_accept"):
		if get_viewport().gui_get_focus_owner()==abandon_button:confirm()
		else:cancel()
