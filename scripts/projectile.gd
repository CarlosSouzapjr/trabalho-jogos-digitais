extends CharacterBody2D
## Projétil provisório: desaparece ao atingir o cenário ou esgotar a duração.

@export var speed: float = 480.0
## Zero desativa o limite de tempo; o alcance controla a duração normal do tiro.
@export var lifetime: float = 0.0
@export var damage: float = 1.0
@export var radius: float = 6.0
@export var max_distance: float = 240.0
const Art := preload("res://scripts/projectile_art.gd")
const BASE_RADIUS := 6.0

var direction: Vector2 = Vector2.DOWN
var spectral: bool = false
var room_limit := preload("res://scripts/projectile_room_limit.gd").new()
var distance_traveled: float = 0.0
var shot_style: Art.Style


func _ready() -> void:
	direction = direction.normalized()
	# Camadas: 1 = paredes/jogador, 2 = alvos, 3 = obstáculos internos.
	collision_mask = 3 if spectral else 7
	var shape := CircleShape2D.new()
	shape.radius = radius
	$CollisionShape2D.shape = shape
	shot_style = Art.Style.PLAYER_SPECTRAL if spectral else Art.Style.PLAYER_FIRE
	var sprite := Art.create(shot_style, false)
	sprite.rotation = direction.angle()
	sprite.scale *= radius / BASE_RADIUS
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if lifetime > 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return
	var remaining := max_distance - distance_traveled
	if remaining <= 0.0:
		queue_free()
		return
	if not room_limit.initialized:
		room_limit.bind_projectile(self)
	var start := global_position
	var motion: Vector2 = room_limit.limit_motion(start, direction * minf(speed * delta, remaining))
	var collision := move_and_collide(motion)
	distance_traveled += start.distance_to(global_position)
	if collision:
		var target := collision.get_collider()
		if target.is_in_group("enemy_projectile_hitboxes"):
			target = target.get_parent()
		if target.has_method("take_damage") and room_limit.contains(target.global_position):
			target.take_damage(damage)
		Art.show_impact(self, shot_style, direction, radius / BASE_RADIUS)
		queue_free()
	elif room_limit.leaving_room or distance_traveled >= max_distance - 0.001:
		queue_free()
