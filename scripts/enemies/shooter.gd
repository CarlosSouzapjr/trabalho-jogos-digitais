extends Enemy
class_name Shooter

const ENEMY_PROJECTILE_SCENE := preload("res://scenes/enemies/enemy_projectile.tscn")

@export var target: Node2D
@export var approach_distance: float = 220.0
@export var retreat_distance: float = 120.0
@export var shooting_range: float = 220.0
@export var shot_interval: float = 1.5
@export var projectile_speed: float = 250.0
@export var projectile_lifetime: float = 1.0
@export var projectile_damage: int = 1

var shot_cooldown: float = 0.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			target = player

	if not is_instance_valid(target):
		move_with_knockback(Vector2.ZERO, delta)
		return

	var distance := global_position.distance_to(target.global_position)
	var direction := global_position.direction_to(target.global_position)
	var movement_velocity := Vector2.ZERO

	if distance > approach_distance:
		movement_velocity = direction * speed
	elif distance < retreat_distance:
		movement_velocity = -direction * speed

	move_with_knockback(movement_velocity, delta)

	if distance > shooting_range:
		return

	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	if shot_cooldown <= 0.0:
		_shoot(global_position.direction_to(target.global_position))
		shot_cooldown = shot_interval


func _shoot(direction: Vector2) -> void:
	var projectile := ENEMY_PROJECTILE_SCENE.instantiate() as EnemyProjectile
	projectile.direction = direction
	projectile.speed = projectile_speed
	projectile.lifetime = projectile_lifetime
	projectile.damage = projectile_damage
	get_parent().add_child(projectile)
	projectile.global_position = global_position
