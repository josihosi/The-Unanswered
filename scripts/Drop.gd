# Drop.gd — Material drop that attracts to player
extends RigidBody2D

const ATTRACT_RADIUS := 140.0
const ATTRACT_FORCE := 350.0
var lifetime: float = 9.0

var generation := -1

func _ready() -> void:
	generation = GameManager.wave_id

func _physics_process(delta: float) -> void:
	if not GameManager.live(generation) or is_queued_for_deletion():
		return
	lifetime -= delta
	if lifetime <= 0:
		queue_free()
		return

	var player: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return

	var dist: float = global_position.distance_to(player.global_position)

	if dist < ATTRACT_RADIUS:
		var dir: Vector2 = (player.global_position - global_position).normalized()
		apply_central_force(dir * ATTRACT_FORCE)

	if dist < 22.0:
		GameManager.player_stats["materials"] += 1
		queue_free()

func _draw() -> void:
	draw_rect(Rect2(-5,6,10,3),Color("0d1223a0"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-9),Vector2(8,-1),Vector2(0,9),Vector2(-8,-1)]),Color("191929"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-1),Vector2(0,7),Vector2(-6,-1)]),Color("9862eb"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-7),Vector2(6,-1),Vector2(-6,-1)]),Color("ca9aff"))
	draw_rect(Rect2(-2,-5,3,3),Color("f9e9ff"))
