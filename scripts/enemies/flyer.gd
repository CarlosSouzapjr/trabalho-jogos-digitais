extends Enemy
class_name Flyer

signal target_contacted(body: Node2D)

@export var target: Node2D
@export var stopping_distance: float = 8.0
@export var flight_height: float = 14.0:
	set(value):
		flight_height = value
		if is_node_ready():
			_update_flight_height()

@onready var visual: Node2D = $Visual
@onready var contact_sensor: Area2D = $ContactSensor
@onready var projectile_hitbox: StaticBody2D = $ProjectileHitbox

var ground_collision_exception_enemies: Array[Enemy] = []
var ground_exceptions_added_to_flyer: Array[Enemy] = []
var ground_exceptions_added_to_enemy: Array[Enemy] = []
var overflyable_obstacle_exceptions: Array[PhysicsBody2D] = []
var hitbox_collision_exception_bodies: Array[PhysicsBody2D] = []
var hitbox_exceptions_added_to_hitbox: Array[PhysicsBody2D] = []
var hitbox_exceptions_added_to_body: Array[PhysicsBody2D] = []
var player_projectile_exceptions: Array[PhysicsBody2D] = []
var enemy_projectile_exceptions: Array[PhysicsBody2D] = []

var target_exception_body: PhysicsBody2D
var target_exception_added_to_flyer: bool = false
var target_exception_added_to_body: bool = false
var scene_tree: SceneTree


func _ready() -> void:
	super._ready()
	scene_tree = get_tree()
	scene_tree.node_added.connect(_on_scene_node_added)
	_update_flight_height()
	contact_sensor.body_entered.connect(_on_contact_sensor_body_entered)
	_add_overflyable_obstacle_exceptions()
	_sync_target_collision_exception()
	_sync_ground_enemy_exceptions()
	_sync_projectile_hitbox_exceptions()
	_sync_player_projectile_exceptions()
	_sync_enemy_projectile_exceptions()


func _physics_process(delta: float) -> void:
	_prune_invalid_exception_references()

	if not is_instance_valid(target):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			target = player

	_sync_target_collision_exception()
	_sync_ground_enemy_exceptions()
	_sync_projectile_hitbox_exceptions()
	_sync_player_projectile_exceptions()
	_sync_enemy_projectile_exceptions()

	if not is_instance_valid(target):
		move_with_knockback(Vector2.ZERO, delta)
		return

	var distance := global_position.distance_to(target.global_position)
	var direction := global_position.direction_to(target.global_position)
	var movement_velocity := Vector2.ZERO
	var stop_distance := maxf(0.0, stopping_distance)
	if distance > stop_distance and delta > 0.0:
		var approach_speed := minf(maxf(0.0, speed), (distance - stop_distance) / delta)
		movement_velocity = direction * approach_speed
	move_with_knockback(movement_velocity, delta)


func _exit_tree() -> void:
	if is_instance_valid(scene_tree) and scene_tree.node_added.is_connected(_on_scene_node_added):
		scene_tree.node_added.disconnect(_on_scene_node_added)

	_prune_invalid_exception_references()
	_restore_target_collision_exception()

	for enemy in ground_collision_exception_enemies.duplicate():
		if is_instance_valid(enemy):
			_restore_ground_collision_exception(enemy)

	for body in hitbox_collision_exception_bodies.duplicate():
		if is_instance_valid(body):
			_restore_projectile_hitbox_exception(body)

	for projectile in player_projectile_exceptions.duplicate():
		if is_instance_valid(projectile):
			_restore_player_projectile_exception(projectile)

	for projectile in enemy_projectile_exceptions.duplicate():
		if is_instance_valid(projectile):
			_restore_enemy_projectile_exception(projectile)

	for obstacle in overflyable_obstacle_exceptions:
		if is_instance_valid(obstacle):
			remove_collision_exception_with(obstacle)
	overflyable_obstacle_exceptions.clear()


func _prune_invalid_exception_references() -> void:
	_prune_invalid_references(ground_collision_exception_enemies)
	_prune_invalid_references(ground_exceptions_added_to_flyer)
	_prune_invalid_references(ground_exceptions_added_to_enemy)
	_prune_invalid_references(overflyable_obstacle_exceptions)
	_prune_invalid_references(hitbox_collision_exception_bodies)
	_prune_invalid_references(hitbox_exceptions_added_to_hitbox)
	_prune_invalid_references(hitbox_exceptions_added_to_body)
	_prune_invalid_references(player_projectile_exceptions)
	_prune_invalid_references(enemy_projectile_exceptions)


func _prune_invalid_references(references: Array) -> void:
	for index in range(references.size() - 1, -1, -1):
		if not is_instance_valid(references[index]):
			references.remove_at(index)


func _remove_reference(references: Array, instance_id: int) -> void:
	for index in range(references.size() - 1, -1, -1):
		var reference: Variant = references[index]
		if not is_instance_valid(reference) or reference.get_instance_id() == instance_id:
			references.remove_at(index)


func _update_flight_height() -> void:
	visual.position.y = -flight_height
	projectile_hitbox.position.y = -flight_height


func _add_overflyable_obstacle_exceptions() -> void:
	for node in get_tree().get_nodes_in_group("overflyable_obstacles"):
		_add_overflyable_obstacle(node)
	var room := get_tree().current_scene
	if room == null:
		return

	for node in room.find_children("*", "StaticBody2D", true, false):
		if not is_instance_valid(node):
			continue
		if not str(node.name).begins_with("Block"):
			continue

		_add_overflyable_obstacle(node)


func _add_overflyable_obstacle(node: Node) -> void:
	var obstacle := node as PhysicsBody2D
	if obstacle != null and not get_collision_exceptions().has(obstacle):
		add_collision_exception_with(obstacle)
		overflyable_obstacle_exceptions.append(obstacle)


func _sync_target_collision_exception() -> void:
	var player_body: PhysicsBody2D
	if is_instance_valid(target):
		player_body = target as PhysicsBody2D

	var current_exception_body: PhysicsBody2D = null
	if is_instance_valid(target_exception_body):
		current_exception_body = target_exception_body

	if current_exception_body != player_body:
		_restore_target_collision_exception()
		target_exception_body = player_body

	if not is_instance_valid(target_exception_body):
		return

	if not get_collision_exceptions().has(target_exception_body):
		add_collision_exception_with(target_exception_body)
		target_exception_added_to_flyer = true
	if not target_exception_body.get_collision_exceptions().has(self):
		target_exception_body.add_collision_exception_with(self)
		target_exception_added_to_body = true


func _restore_target_collision_exception() -> void:
	if is_instance_valid(target_exception_body):
		if target_exception_added_to_flyer:
			remove_collision_exception_with(target_exception_body)
		if target_exception_added_to_body:
			target_exception_body.remove_collision_exception_with(self)

	target_exception_body = null
	target_exception_added_to_flyer = false
	target_exception_added_to_body = false


func _sync_ground_enemy_exceptions() -> void:
	var current_ground_enemies: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy == null or enemy == self or enemy.is_in_group("flying_enemies"):
			continue

		current_ground_enemies.append(enemy)
		var added_exception := false
		if not get_collision_exceptions().has(enemy):
			add_collision_exception_with(enemy)
			ground_exceptions_added_to_flyer.append(enemy)
			added_exception = true
		if not enemy.get_collision_exceptions().has(self):
			enemy.add_collision_exception_with(self)
			ground_exceptions_added_to_enemy.append(enemy)
			added_exception = true
		if added_exception and not ground_collision_exception_enemies.has(enemy):
			ground_collision_exception_enemies.append(enemy)

	for enemy in ground_collision_exception_enemies.duplicate():
		if is_instance_valid(enemy) and not current_ground_enemies.has(enemy):
			_restore_ground_collision_exception(enemy)


func _restore_ground_collision_exception(enemy: Enemy) -> void:
	var enemy_id := enemy.get_instance_id()
	if ground_exceptions_added_to_flyer.has(enemy):
		if is_instance_valid(enemy):
			remove_collision_exception_with(enemy)
		_remove_reference(ground_exceptions_added_to_flyer, enemy_id)

	if ground_exceptions_added_to_enemy.has(enemy):
		if is_instance_valid(enemy):
			enemy.remove_collision_exception_with(self)
		_remove_reference(ground_exceptions_added_to_enemy, enemy_id)

	_remove_reference(ground_collision_exception_enemies, enemy_id)


func _sync_projectile_hitbox_exceptions() -> void:
	if not is_instance_valid(projectile_hitbox):
		return

	var bodies: Array[PhysicsBody2D] = [self]
	if is_instance_valid(target):
		var target_body := target as PhysicsBody2D
		if target_body != null and not bodies.has(target_body):
			bodies.append(target_body)

	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy != null and enemy != self and not bodies.has(enemy):
			bodies.append(enemy)

	for body in bodies:
		var added_exception := false
		if not projectile_hitbox.get_collision_exceptions().has(body):
			projectile_hitbox.add_collision_exception_with(body)
			hitbox_exceptions_added_to_hitbox.append(body)
			added_exception = true
		if not body.get_collision_exceptions().has(projectile_hitbox):
			body.add_collision_exception_with(projectile_hitbox)
			hitbox_exceptions_added_to_body.append(body)
			added_exception = true
		if added_exception and not hitbox_collision_exception_bodies.has(body):
			hitbox_collision_exception_bodies.append(body)
			if body != self:
				var cleanup := _on_collision_body_exiting.bind(body)
				if not body.tree_exiting.is_connected(cleanup):
					body.tree_exiting.connect(cleanup, CONNECT_ONE_SHOT)

	for body in hitbox_collision_exception_bodies.duplicate():
		if is_instance_valid(body) and not bodies.has(body):
			_restore_projectile_hitbox_exception(body)


func _restore_projectile_hitbox_exception(body: PhysicsBody2D) -> void:
	var body_id := body.get_instance_id()
	if hitbox_exceptions_added_to_hitbox.has(body):
		if is_instance_valid(projectile_hitbox) and is_instance_valid(body):
			projectile_hitbox.remove_collision_exception_with(body)
		_remove_reference(hitbox_exceptions_added_to_hitbox, body_id)

	if hitbox_exceptions_added_to_body.has(body):
		if is_instance_valid(body) and is_instance_valid(projectile_hitbox):
			body.remove_collision_exception_with(projectile_hitbox)
		_remove_reference(hitbox_exceptions_added_to_body, body_id)

	_remove_reference(hitbox_collision_exception_bodies, body_id)


func _on_collision_body_exiting(body: PhysicsBody2D) -> void:
	if body == target_exception_body:
		_restore_target_collision_exception()
	if body is Enemy:
		_restore_ground_collision_exception(body)
	_restore_projectile_hitbox_exception(body)


func _sync_player_projectile_exceptions() -> void:
	var current_projectiles: Array[PhysicsBody2D] = []
	for node in get_tree().get_nodes_in_group("projectiles"):
		if not is_instance_valid(node):
			continue
		var projectile := node as PhysicsBody2D
		if projectile == null:
			continue
		current_projectiles.append(projectile)
		_add_player_projectile_exception(projectile)

	for projectile in player_projectile_exceptions.duplicate():
		if is_instance_valid(projectile) and not current_projectiles.has(projectile):
			_restore_player_projectile_exception(projectile)


func _add_player_projectile_exception(projectile_node: Node) -> void:
	if not is_instance_valid(projectile_node) or not is_instance_valid(projectile_hitbox):
		return
	var projectile := projectile_node as PhysicsBody2D
	if projectile == null or projectile == self or projectile == projectile_hitbox:
		return
	if projectile.get_collision_exceptions().has(self):
		return

	# Player projectiles sweep physics bodies, so skip the ground body and hit the elevated body instead.
	projectile.add_collision_exception_with(self)
	player_projectile_exceptions.append(projectile)


func _restore_player_projectile_exception(projectile: PhysicsBody2D) -> void:
	var projectile_id := projectile.get_instance_id()
	if is_instance_valid(projectile):
		projectile.remove_collision_exception_with(self)
	_remove_reference(player_projectile_exceptions, projectile_id)


func _sync_enemy_projectile_exceptions() -> void:
	var current_projectiles: Array[PhysicsBody2D] = []
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(node):
			continue
		var projectile := node as PhysicsBody2D
		if projectile == null:
			continue
		current_projectiles.append(projectile)
		_add_enemy_projectile_hitbox_exception(projectile)

	for projectile in enemy_projectile_exceptions.duplicate():
		if is_instance_valid(projectile) and not current_projectiles.has(projectile):
			_restore_enemy_projectile_exception(projectile)


func _add_enemy_projectile_hitbox_exception(projectile_node: Node) -> void:
	if not is_instance_valid(projectile_node) or not is_instance_valid(projectile_hitbox):
		return
	var projectile := projectile_node as PhysicsBody2D
	if projectile == null or projectile.get_collision_exceptions().has(projectile_hitbox):
		return

	projectile.add_collision_exception_with(projectile_hitbox)
	enemy_projectile_exceptions.append(projectile)


func _restore_enemy_projectile_exception(projectile: PhysicsBody2D) -> void:
	var projectile_id := projectile.get_instance_id()
	if is_instance_valid(projectile) and is_instance_valid(projectile_hitbox):
		projectile.remove_collision_exception_with(projectile_hitbox)
	_remove_reference(enemy_projectile_exceptions, projectile_id)


func _on_scene_node_added(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.is_in_group("projectiles"):
		_add_player_projectile_exception(node)
	elif node.is_in_group("enemy_projectiles"):
		_add_enemy_projectile_hitbox_exception(node)


func _on_contact_sensor_body_entered(body: Node2D) -> void:
	if is_instance_valid(target) and body == target:
		target_contacted.emit(body)
