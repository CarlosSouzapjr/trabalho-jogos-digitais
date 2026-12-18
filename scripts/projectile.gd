extends CharacterBody2D
## Projétil provisório: desaparece ao atingir o cenário ou esgotar a duração.

@export var speed: float = 480.0
@export var lifetime: float = 2.0
@export var damage: float = 1.0
@export var radius: float = 6.0

var direction: Vector2 = Vector2.DOWN
var spectral: bool = false


func _ready() -> void:
	# Camadas: 1 = paredes/jogador, 2 = alvos, 3 = obstáculos internos.
	collision_mask = 3 if spectral else 7
	var shape := CircleShape2D.new()
	shape.radius = radius
	$CollisionShape2D.shape = shape


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(0.45, 0.85, 1, 0.8) if spectral else Color(1.0, 0.85, 0.25))


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	var collision := move_and_collide(direction * speed * delta)
	if collision:
		var target := collision.get_collider()
		if target.is_in_group("enemy_projectile_hitboxes"):
			target = target.get_parent()
		if target.has_method("take_damage"):
			target.take_damage(damage)
		queue_free()
