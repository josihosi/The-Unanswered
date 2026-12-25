extends Node2D
## Materials use the same 60 Hz clock as their producing defeat. Neither
## idle rendering nor the number of displayed frames changes collection.

const ATTRACT_RADIUS := 140.0
const ATTRACT_FORCE := 350.0
var remaining := 540
var velocity := Vector2.ZERO

var generation := -1

func _ready() -> void:
	generation = GameManager.wave_id

func advance(delta: float, player: Node2D) -> void:
	if not GameManager.live(generation) or is_queued_for_deletion():
		return
	remaining -= 1
	if remaining <= 0:
		queue_free()
		return

	var dist: float = global_position.distance_to(player.global_position)

	if dist < ATTRACT_RADIUS:
		var dir: Vector2 = (player.global_position - global_position).normalized()
		velocity += dir * (ATTRACT_FORCE*delta)
	velocity *= 1.0-2.0*delta
	global_position += velocity*delta

	if dist < 22.0:
		GameManager.player_stats["materials"] += 1
		queue_free()

func _draw() -> void:
	draw_rect(Rect2(-5,6,10,3),Color("0d1223a0"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-9),Vector2(8,-1),Vector2(0,9),Vector2(-8,-1)]),Color("191929"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-1),Vector2(0,7),Vector2(-6,-1)]),Color("9862eb"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-1),Vector2(-6,-1)]),Color("ca9aff"))
	draw_rect(Rect2(-2,-5,3,3),Color("f9e9ff"))
