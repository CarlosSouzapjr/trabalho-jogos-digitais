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
			enemy.tree_exiting.connect(remove_collision_exception_with.bind(enemy), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	remaining_lifetime -= delta
	if remaining_lifetime <= 0.0:
		queue_free()
		return

	if direction.is_zero_approx():
		return

	var collision := move_and_collide(direction * speed * delta)
	if collision:
		var body := collision.get_collider()
		if body.is_in_group("player") and body.has_method("take_damage"):
			body.take_damage(damage)
		queue_free()
