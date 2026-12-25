extends Node2D
## A burst uses one canvas item. Keep the simulation and its random stream
## independent of whether the player wants decorative motion.
const LIFETIME := 0.3
var elapsed := 0.0
var velocities := PackedVector2Array()
var tint := Color("ffe680")

func _ready() -> void:
	if GameManager.reduced_motion:
		hide()
		queue_free()
		return
	for i in 6:
		var direction := Vector2(GameManager.visual_rng.randf_range(-1,1), GameManager.visual_rng.randf_range(-1,1))
		if direction.length_squared() < 0.01: direction = Vector2.RIGHT
		velocities.append(direction.normalized()*GameManager.visual_rng.randf_range(90,200))

func set_color(color: Color) -> void:
	tint = color

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= LIFETIME:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var ink := tint
	ink.a *= clampf(1.0-elapsed/LIFETIME,0,1)
	for velocity in velocities:
		draw_rect(Rect2((velocity*elapsed).round()-Vector2(2,2),Vector2(4,4)),ink)
