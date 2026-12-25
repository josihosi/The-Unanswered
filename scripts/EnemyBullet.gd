# EnemyBullet.gd — снаряд босса-стрелка
extends Node2D

const ARENA_MIN := Vector2(-10, -260)
const ARENA_MAX := Vector2(1290, 1040)

var velocity_vec: Vector2 = Vector2.ZERO
var damage: float = 10.0
var lifetime: float = 3.0
var hit_radius: float = 24.0
var done: bool = false

const Grid := preload("res://scripts/spells/SpatialIndex.gd")
var generation := -1
var serial := 0
var born := -1

func _ready() -> void:
	z_index = 5
	generation = GameManager.wave_id
	serial = GameManager.next_serial()
	born = GameManager.active_tick

func setup(dir: Vector2, speed: float, p_damage: float, color: Color = Color(1, 0.35, 0.35)) -> void:
	velocity_vec = dir.normalized() * speed
	damage = p_damage
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite:
		sprite.modulate = color
		sprite.scale = Vector2(1.6, 1.6)

func stage(delta: float, previous: Vector2, current: Vector2, contacts: Array, magic) -> void:
	if done or not GameManager.live(generation) or born >= GameManager.active_tick: return
	var before := global_position
	global_position += velocity_vec * delta
	lifetime -= delta
	var t := Grid.impact(before - previous, global_position - current, hit_radius)
	if t < INF:
		contacts.append({"kind": "hostile", "time": Grid.time_key(t), "priority": 0,
			"source": serial, "target": 0, "shot": self})
	if magic != null: magic.stage_hostile(self, before, global_position, contacts)
	if not Rect2(ARENA_MIN - Vector2.ONE * 50, ARENA_MAX - ARENA_MIN + Vector2.ONE * 100).has_point(global_position):
		lifetime = 0.0

func claim() -> bool:
	if done or not GameManager.live(generation): return false
	done = true
	queue_free()
	return true

func _draw() -> void:
	draw_circle(Vector2.ZERO,10,Color("50152b"))
	draw_arc(Vector2.ZERO,9.0,0,TAU,24,Color("ff8170"),2.0)
	draw_circle(Vector2.ZERO,6.5,Color("fff0d8"))
