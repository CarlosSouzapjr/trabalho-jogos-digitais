extends CharacterBody2D
class_name EnemyProjectile

const Art := preload("res://scripts/enemies/enemy_shot_art.gd")

@export var speed: float = 250.0
@export var damage: int = 1
@export var lifetime: float = 1.0

var direction: Vector2 = Vector2.ZERO
var shot_style: Art.Style = Art.Style.EMBER
var remaining_lifetime: float
var room_limit := preload("res://scripts/projectile_room_limit.gd").new()


func _ready() -> void:
	remaining_lifetime = lifetime
	direction = direction.normalized()
	var sprite := Art.create(shot_style, false)
	sprite.rotation = direction.angle()
	add_child(sprite)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is PhysicsBody2D:
			Enemy.add_body_exception(self, enemy)
			enemy.tree_exiting.connect(_on_enemy_exiting.bind(enemy), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	remaining_lifetime -= delta
	if remaining_lifetime <= 0.0:
		queue_free()
		return

	if direction.is_zero_approx():
		return

	if not room_limit.initialized:
		room_limit.bind_projectile(self)
	var motion: Vector2 = room_limit.limit_motion(global_position, direction * speed * delta)
	var collision := move_and_collide(motion)
	if collision:
		var body := collision.get_collider()
		if body.is_in_group("player") and body.has_method("receive_enemy_hit") and room_limit.contains(body.global_position):
			body.receive_enemy_hit(damage)
		show_impact()
		queue_free()
	elif room_limit.leaving_room:
		queue_free()


func show_impact() -> void:
	var container := get_parent()
	var effect_parent := container.get_parent()
	if not effect_parent is Node2D:
		effect_parent = container
	var impact := Art.create(shot_style, true)
	impact.position = effect_parent.to_local(global_position) if effect_parent is Node2D else global_position
	impact.rotation = direction.angle()
	effect_parent.add_child(impact)


func _on_enemy_exiting(enemy: PhysicsBody2D) -> void:
	Enemy.remove_body_exception(self, enemy)
