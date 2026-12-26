extends Area2D
## The wave clock collects swept impacts. Optional engine contacts share the
## same pending table so each bullet can pay a given enemy only once.

const HIT_PARTICLE_SCENE := preload("res://scenes/HitParticle.tscn")

const TEX_PISTOL  := preload("res://assets/sprites/bullet.png")
const TEX_SHOTGUN := preload("res://assets/sprites/bullet_shotgun.png")
const TEX_SNIPER  := preload("res://assets/sprites/bullet_sniper.png")
const TEX_SMG     := preload("res://assets/sprites/bullet_smg.png")

var bullet_velocity: Vector2 = Vector2.ZERO
var damage: float  = 10.0
var pierce: int    = 1
var hits: int      = 0
var speed: float   = 520.0
var lifetime: float = 1.8
var pattern: String = "single"
var hit_radius: float = 22.0
const Grid := preload("res://scripts/spells/SpatialIndex.gd")
var hit_enemies := {}
var pending := {}
var serial := 0
var born := 0
var generation := -1

func _ready() -> void:
	generation = GameManager.wave_id
	serial = GameManager.next_serial()
	born = GameManager.active_tick
	add_to_group("player_bullets")

func _active() -> bool:
	return GameManager.live(generation) and hits < pierce and not is_queued_for_deletion()

func setup(direction: Vector2, p_damage: float, p_pierce: int) -> void:
	# Старый API — оставлен для совместимости
	setup_extended({"dir": direction, "damage": p_damage, "pierce": p_pierce})

func setup_extended(p: Dictionary) -> void:
	damage   = float(p.get("damage", 10.0))
	pierce   = max(1, int(p.get("pierce", 1)))
	speed    = float(p.get("speed", 520.0))
	lifetime = float(p.get("lifetime", 1.8))
	pattern  = String(p.get("pattern", "single"))
	var dir: Vector2 = p.get("dir", Vector2.RIGHT)
	bullet_velocity = dir.normalized() * speed
	var color: Color = p.get("color", Color(1.0, 0.9, 0.3))
	# Визуальная адаптация под паттерн
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite:
		match pattern:
			"sniper":
				sprite.texture = TEX_SNIPER
				sprite.scale = Vector2(1.0, 1.5)
				hit_radius = 28.0
			"shotgun":
				sprite.texture = TEX_SHOTGUN
				sprite.scale = Vector2(1.5, 1.5)
				hit_radius = 18.0
			"smg":
				sprite.texture = TEX_SMG
				sprite.scale = Vector2(1.1, 1.1)
				hit_radius = 16.0
			_:
				sprite.texture = TEX_PISTOL
				sprite.scale = Vector2(1.5, 1.5)
				hit_radius = 22.0
		sprite.modulate = color
		# Поворот спрайта в направлении движения для sniper
		if pattern == "sniper":
			rotation = bullet_velocity.angle() + PI / 2.0

func stage(delta: float, contacts: Array) -> void:
	if not _active() or born >= GameManager.active_tick: return
	var before := global_position
	global_position += bullet_velocity * delta
	lifetime -= delta
	var margin := Vector2.ONE * hit_radius
	for id in GameManager.grid.query(before.min(global_position) - margin, before.max(global_position) + margin, false):
		var enemy = GameManager.enemies.get(id)
		if not is_instance_valid(enemy) or not enemy.targetable() or hit_enemies.has(id): continue
		var reach := maxf(1.0,hit_radius-8.0) if enemy.order=="shrink" else hit_radius
		var t := Grid.impact(before - enemy.previous, global_position - enemy.global_position, reach)
		if t < INF: pending[id] = mini(pending.get(id, 65536), Grid.time_key(t))
	for id in pending:
		contacts.append({"kind": "gun", "time": pending[id], "priority": 2,
			"source": serial, "target": id, "shot": self})
	pending.clear()

func _on_body_entered(body: Node) -> void:
	if _active() and body.is_in_group("enemies") and body.targetable() and not hit_enemies.has(body.serial):
		pending[body.serial] = 65536

func commit(id: int) -> Dictionary:
	var enemy = GameManager.enemies.get(id)
	if not _active() or not is_instance_valid(enemy) or not enemy.targetable() or hit_enemies.has(id):
		return {}
	var receipt: Dictionary = enemy.take_hit(damage, false, serial, serial)
	if not receipt.accepted or not GameManager.live(generation): return {}
	hit_enemies[id] = true
	hits += 1
	var particle := HIT_PARTICLE_SCENE.instantiate()
	get_parent().add_child(particle)
	particle.global_position = receipt.position
	AudioBus.play("enemy_hit")
	if hits >= pierce: queue_free()
	return receipt
