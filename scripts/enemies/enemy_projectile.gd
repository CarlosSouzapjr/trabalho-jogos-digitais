extends CharacterBody2D
class_name EnemyProjectile

@export var speed: float = 250.0
@export var damage: int = 1
@export var lifetime: float = 1.0

var direction: Vector2 = Vector2.ZERO
var remaining_lifetime: float


func _ready() -> void:
	remaining_lifetime = lifetime
	direction = direction.normalized()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is PhysicsBody2D:
			add_collision_exception_with(enemy)


func _physics_process(delta: float) -> void:
	remaining_lifetime -= delta
	if remaining_lifetime <= 0.0:
		queue_free()
		return

	if direction.is_zero_approx():
		return

	if move_and_collide(direction * speed * delta):
		queue_free()
