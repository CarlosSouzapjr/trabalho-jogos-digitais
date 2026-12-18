extends Enemy
class_name Charger

enum State { APPROACH, WINDUP, DASH, RECOVERY }

const APPROACH_COLOR := Color(0.58, 0.25, 0.78, 1.0)
const WINDUP_COLOR := Color(1.0, 0.85, 0.1, 1.0)
const DASH_COLOR := Color(1.0, 0.1, 0.1, 1.0)

@export var target: Node2D
@export var approach_speed: float = 85.0
@export var approach_distance: float = 180.0
@export var windup_duration: float = 0.7
@export var dash_speed: float = 420.0
@export var dash_duration: float = 0.45
@export var recovery_duration: float = 1.2
@export var overlap_exception_timeout: float = 0.5

@onready var visual: Polygon2D = $Visual

var current_state: State = State.APPROACH
var state_timer: float = 0.0
var dash_direction: Vector2 = Vector2.ZERO
var dash_collision_exception_enemies: Array[Enemy] = []
var dash_exceptions_added_to_charger: Array[Enemy] = []
var dash_exceptions_added_to_enemies: Array[Enemy] = []
var separation_exception_timers: Dictionary = {}


func _physics_process(delta: float) -> void:
	if current_state != State.DASH and not dash_collision_exception_enemies.is_empty():
		_update_separation_exceptions(delta)

	if not is_instance_valid(target):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			target = player

	if not is_instance_valid(target):
		if current_state != State.APPROACH:
			_change_state(State.APPROACH)
		move_with_knockback(Vector2.ZERO, delta)
		return

	match current_state:
		State.APPROACH:
			_process_approach(delta)
		State.WINDUP:
			_process_windup(delta)
		State.DASH:
			_process_dash(delta)
		State.RECOVERY:
			_process_recovery(delta)


func _process_approach(delta: float) -> void:
	var distance := global_position.distance_to(target.global_position)
	var movement_velocity := Vector2.ZERO
	if distance <= approach_distance and navigation.has_sight(self, global_position, target):
		_change_state(State.WINDUP)
	else:
		movement_velocity = navigation.movement(self, target.global_position, approach_speed, delta)
	move_with_knockback(movement_velocity, delta)


func _process_windup(delta: float) -> void:
	state_timer += delta
	if state_timer >= windup_duration:
		_change_state(State.DASH)
	move_with_knockback(Vector2.ZERO, delta)


func _process_dash(delta: float) -> void:
	state_timer += delta
	_ignore_enemy_collisions()
	move_with_knockback(dash_direction * dash_speed, delta)

	if get_slide_collision_count() > 0 or state_timer >= dash_duration:
		_change_state(State.RECOVERY)


func _process_recovery(delta: float) -> void:
	state_timer += delta
	if state_timer >= recovery_duration:
		_change_state(State.APPROACH)
	move_with_knockback(Vector2.ZERO, delta)


func _change_state(new_state: State) -> void:
	if current_state == State.DASH and new_state != State.DASH:
		_resolve_dash_overlaps()

	current_state = new_state
	state_timer = 0.0

	match current_state:
		State.APPROACH:
			visual.color = APPROACH_COLOR
		State.WINDUP:
			velocity = Vector2.ZERO
			visual.color = WINDUP_COLOR
		State.DASH:
			dash_direction = global_position.direction_to(target.global_position)
			visual.color = DASH_COLOR
			_ignore_enemy_collisions()
		State.RECOVERY:
			velocity = Vector2.ZERO
			visual.color = APPROACH_COLOR


func _exit_tree() -> void:
	_restore_enemy_collisions()


func _ignore_enemy_collisions() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or enemy == self:
			continue

		var added_exception := false
		if not has_body_exception(self, enemy):
			Enemy.add_body_exception(self, enemy)
			dash_exceptions_added_to_charger.append(enemy)
			added_exception = true
		if not has_body_exception(enemy, self):
			Enemy.add_body_exception(enemy, self)
			dash_exceptions_added_to_enemies.append(enemy)
			added_exception = true
		if added_exception and not dash_collision_exception_enemies.has(enemy):
			dash_collision_exception_enemies.append(enemy)


func _restore_enemy_collisions() -> void:
	for enemy in dash_collision_exception_enemies.duplicate():
		_restore_enemy_collision_pair(enemy)


func _resolve_dash_overlaps() -> void:
	var overlapping_enemies := _find_overlapping_enemies()
	var side_direction := dash_direction.orthogonal().normalized()
	if side_direction.is_zero_approx():
		side_direction = Vector2.RIGHT

	for enemy in overlapping_enemies:
		var knockback_direction := side_direction
		var relative_position := enemy.global_position - global_position
		if relative_position.dot(side_direction) < 0.0:
			knockback_direction = -side_direction
		enemy.apply_knockback(knockback_direction, self)

	for enemy in dash_collision_exception_enemies.duplicate():
		if not is_instance_valid(enemy) or not overlapping_enemies.has(enemy):
			_restore_enemy_collision_pair(enemy)
		else:
			separation_exception_timers[enemy] = 0.0


func _find_overlapping_enemies() -> Array[Enemy]:
	var overlapping_enemies: Array[Enemy] = []
	var body_rid := get_rid()
	var space_state := get_world_2d().direct_space_state

	for shape_index in range(PhysicsServer2D.body_get_shape_count(body_rid)):
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape_rid = PhysicsServer2D.body_get_shape(body_rid, shape_index)
		query.transform = global_transform * PhysicsServer2D.body_get_shape_transform(body_rid, shape_index)
		query.collision_mask = 0xFFFFFFFF
		query.exclude = [body_rid]

		for result in space_state.intersect_shape(query):
			var enemy := result["collider"] as Enemy
			if enemy != null and enemy != self and enemy.is_in_group("enemies") and not enemy.is_in_group("flying_enemies") and not overlapping_enemies.has(enemy):
				overlapping_enemies.append(enemy)

	return overlapping_enemies


func _update_separation_exceptions(delta: float) -> void:
	var overlapping_enemies := _find_overlapping_enemies()
	for enemy in dash_collision_exception_enemies.duplicate():
		if not is_instance_valid(enemy) or not overlapping_enemies.has(enemy):
			_restore_enemy_collision_pair(enemy)
			continue

		var elapsed := float(separation_exception_timers.get(enemy, 0.0)) + delta
		var timeout := maxf(overlap_exception_timeout, enemy.knockback_duration + 0.1)
		if elapsed >= timeout:
			_restore_enemy_collision_pair(enemy)
		else:
			separation_exception_timers[enemy] = elapsed


func _restore_enemy_collision_pair(enemy: Enemy) -> void:
	if dash_exceptions_added_to_charger.has(enemy):
		if is_instance_valid(enemy):
			Enemy.remove_body_exception(self, enemy)
		dash_exceptions_added_to_charger.erase(enemy)

	if dash_exceptions_added_to_enemies.has(enemy):
		if is_instance_valid(enemy):
			Enemy.remove_body_exception(enemy, self)
		dash_exceptions_added_to_enemies.erase(enemy)

	dash_collision_exception_enemies.erase(enemy)
	separation_exception_timers.erase(enemy)
