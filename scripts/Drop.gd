extends Node2D
## Materials use the same 60 Hz clock as their producing defeat. Neither
## idle rendering nor the number of displayed frames changes collection.

const ATTRACT_RADIUS := 140.0
const ATTRACT_FORCE := 350.0
var remaining := 540
var velocity := Vector2.ZERO

var generation := -1
var serial := 0
var claimed := false

func _ready() -> void:
	generation = GameManager.wave_id
	serial = GameManager.track_material(self)

func _exit_tree() -> void:
	GameManager.forget_material(serial,self)

func claim() -> bool:
	if claimed or is_queued_for_deletion() or not GameManager.live(generation) or remaining<=0: return false
	if GameManager.material_drops.get(serial)!=self: return false
	claimed = true
	GameManager.forget_material(serial,self)
	GameManager.player_stats["materials"] += 1
	if GameManager.fidelity_mode:AudioBus.play_feedback("chime",8)
	queue_free()
	return true

func advance(delta: float, player: Node2D) -> bool:
	if not GameManager.live(generation) or is_queued_for_deletion():
		return false
	remaining -= 1
	if remaining <= 0:
		GameManager.forget_material(serial,self)
		queue_free()
		return false

	var dist: float = global_position.distance_to(player.global_position)

	if dist < ATTRACT_RADIUS:
		var dir: Vector2 = (player.global_position - global_position).normalized()
		velocity += dir * (ATTRACT_FORCE*delta)
	velocity *= 1.0-2.0*delta
	global_position += velocity*delta
	GameManager.material_positions[serial] = global_position

	return dist < 22.0 and claim()

func _draw() -> void:
	draw_rect(Rect2(-5,6,10,3),Color("0d1223a0"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-9),Vector2(8,-1),Vector2(0,9),Vector2(-8,-1)]),Color("191929"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-1),Vector2(0,7),Vector2(-6,-1)]),Color("9862eb"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-1),Vector2(-6,-1)]),Color("ca9aff"))
	draw_rect(Rect2(-2,-5,3,3),Color("f9e9ff"))
