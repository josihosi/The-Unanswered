extends Node2D
## Show actual damage over a short volley. Spell and gun losses get separate
## totals so a stream of pellets cannot completely obscure a spell's hit.
const DURATION := 0.56
const WINDOW := 18
var amount := 0.0
var born := 0
var elapsed := 0.0

@onready var label: Label = $Label

func _ready() -> void:
	born = GameManager.active_tick
	z_index = 3
	label.add_theme_constant_override("outline_size",4 if GameManager.fidelity_mode else 3)
	label.add_theme_color_override("font_outline_color",Color("10172b"))
	label.add_theme_font_size_override("font_size",20 if GameManager.fidelity_mode else 16)

func accepts_hit() -> bool:
	return not is_queued_for_deletion() and GameManager.active_tick-born < WINDOW

func add_loss(value: float, spell: bool) -> void:
	amount += value
	label.text = String.num(amount,1).trim_suffix(".0")
	label.add_theme_color_override("font_color",Color("f3dfa0") if GameManager.fidelity_mode and spell else (Color("8beedc") if spell else Color("ffe88b")))

func _process(delta: float) -> void:
	if not GameManager.reduced_motion: global_position.y -= (52.0 if GameManager.fidelity_mode else 76.0)*delta
	elapsed += delta
	modulate.a = clampf((DURATION-elapsed)*(6.0 if GameManager.fidelity_mode else 4.0),0,1)
	if elapsed >= DURATION: queue_free()
