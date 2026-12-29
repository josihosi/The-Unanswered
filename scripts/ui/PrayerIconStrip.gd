extends HBoxContainer
## Six actual prayer bindings; presentation only. Never changes the grimoire
## except through the caller's explicit selection callback.
const Ui := preload("res://scripts/ui/Ui.gd")
const Art := preload("res://scripts/spells/SpriteCompiler.gd")
const Lines := preload("res://scripts/prayer/DeityLines.gd")

class Mark extends Control:
	var thumb: Texture2D
	var occupied := false
	var remaining := -1.0
	var fault := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var s := minf(size.x,size.y)
		var center := size*0.5
		if occupied and thumb != null:
			var extent := floorf(s*0.68)
			var aspect := thumb.get_size()
			var dims := aspect * extent / maxf(aspect.x,aspect.y)
			draw_texture_rect(thumb,Rect2((center-dims*0.5).floor(),dims.floor()),false)
		else:
			var r := s*0.22
			var points := PackedVector2Array([center+Vector2(0,-r),center+Vector2(r,0),center+Vector2(0,r),center+Vector2(-r,0),center+Vector2(0,-r)])
			draw_polyline(points,Ui.DIM if occupied else Ui.EDGE,1.5,true)
			draw_line(center-Vector2(2,0),center+Vector2(2,0),Ui.EDGE,1)
			draw_line(center-Vector2(0,2),center+Vector2(0,2),Ui.EDGE,1)
		if not occupied: return
		if remaining >= 0.0:
			var left := Vector2(5,size.y-5)
			var span := maxf(0.0,size.x-10)
			draw_line(left,left+Vector2(span,0),Ui.EDGE,3)
			draw_line(left,left+Vector2(span*(1.0-remaining),0),Ui.WARN if fault else Ui.MINT,3)
		if fault:
			var at := Vector2(size.x-10,9)
			draw_circle(at,5,Ui.BG)
			draw_line(at-Vector2(3,3),at+Vector2(3,3),Ui.WARN,2,true)
			draw_line(at+Vector2(-3,3),at+Vector2(3,-3),Ui.WARN,2,true)

class Crystal extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size*0.5
		var r := minf(size.x,size.y)*0.46
		var top := c+Vector2(0,-r)
		var shoulder_l := c+Vector2(-r*0.62,-r*0.31)
		var shoulder_r := c+Vector2(r*0.62,-r*0.31)
		var foot := c+Vector2(0,r)
		var core := c+Vector2(0,r*0.15)
		draw_colored_polygon(PackedVector2Array([top,shoulder_l,foot,shoulder_r]),Ui.GOLD)
		draw_colored_polygon(PackedVector2Array([top,shoulder_l,core]),Ui.PALE)
		draw_colored_polygon(PackedVector2Array([top,core,shoulder_r]),Ui.GOLD_HOVER)
		draw_colored_polygon(PackedVector2Array([shoulder_l,foot,core]),Ui.GOLD_PRESSED)
		draw_colored_polygon(PackedVector2Array([core,foot,shoulder_r]),Ui.CONTROL_EDGE)
		draw_polyline(PackedVector2Array([top,shoulder_l,foot,shoulder_r,top]),Ui.GOLD,1,true)

var _cells: Array[Button] = []
var _marks: Array[Mark] = []
var _names: PackedStringArray = []
var _bound_art: Array = []

func bind_book(book, on_select := Callable(), selected := -1, cell_px := 42) -> void:
	bind_spells(book.all_spells(),on_select,selected,cell_px)

func bind_spells(spells: Array, on_select := Callable(), selected := -1, cell_px := 42) -> void:
	Ui.clear(self)
	_cells.clear()
	_marks.clear()
	_names.clear()
	_bound_art.clear()
	add_theme_constant_override("separation",6)
	name = "PrayerSlotSelector"
	var px := Ui.font(cell_px)
	for i in 6:
		var occupied := i<spells.size() and spells[i]!=null
		var choose := occupied and on_select.is_valid()
		var b := Button.new()
		b.name = "Slot"+str(i+1)
		Ui.decor(b,"selected" if choose and i==selected else "normal")
		b.custom_minimum_size = Vector2.ONE*px
		b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var caption := Ui.lang("Slot %d · Empty","Ячейка %d · Свободно")%(i+1)
		var mark := Mark.new()
		mark.occupied=occupied
		if occupied:
			var data:Dictionary=spells[i].data
			caption=Ui.lang("Slot %d · ","Ячейка %d · ")%(i+1)+Lines.spell_name(data)
			var parts:Array=data.get("art",[])
			if not parts.is_empty():
				mark.thumb=Art.atlas(parts[0]).idle[0].texture
		if choose and i==selected:
			caption+=Ui.lang(" · Selected"," · Выбрано")
		b.tooltip_text=caption
		b.focus_mode=Control.FOCUS_ALL if choose else Control.FOCUS_NONE
		b.disabled=not choose
		if choose:
			b.pressed.connect(on_select.bind(i))
		else:
			b.mouse_default_cursor_shape=Control.CURSOR_ARROW
			b.mouse_filter=Control.MOUSE_FILTER_PASS
			b.add_theme_stylebox_override("disabled",Ui.box(Ui.TILE,Ui.CONTROL_EDGE if occupied else Ui.EDGE,0,6))
		# The native button owns focus, tooltip and activation; art never intercepts input.
		add_child(b)
		b.add_child(mark)
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_cells.append(b)
		_marks.append(mark)
		_names.append(caption)

## Caller supplies real normalized cooldown remaining [0,1] and native
## stopped/fault state. -1 hides the gauge. No inferred timers or selection.
func set_status(index: int, remaining_fraction: float, fault := false, status_text := "") -> void:
	if index<0 or index>=_marks.size() or not _marks[index].occupied: return
	var mark := _marks[index]
	var value := -1.0 if remaining_fraction<0 else clampf(remaining_fraction,0,1)
	if mark.remaining!=value or mark.fault!=fault:
		mark.remaining=value
		mark.fault=fault
		mark.queue_redraw()
	var caption := _names[index]
	if status_text!="": caption += " · "+status_text
	_cells[index].tooltip_text=caption

static func crystal(parent: Node, pixels := 18) -> Control:
	var icon := Crystal.new()
	icon.name="Crystal"
	icon.custom_minimum_size=Vector2.ONE*Ui.font(pixels)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon

static func crystal_row(parent: Node, amount_text: String, size_px := 18, text_color := Ui.GOLD) -> HBoxContainer:
	var row := Ui.row(parent,5)
	row.tooltip_text=Ui.lang("Offerings","Подношения")
	crystal(row,size_px)
	var amount:=Ui.label(row,amount_text,size_px,text_color)
	amount.name="Amount"
	amount.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	return row
