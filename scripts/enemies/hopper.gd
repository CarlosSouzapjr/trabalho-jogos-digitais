extends Enemy
class_name Hopper

enum State { WINDUP, JUMP, FALLING, LANDING, RECOVERY }

const BODY_COLOR := Color(0.2, 0.9, 0.25, 1.0)
const WINDUP_COLOR := Color(1.0, 0.85, 0.1, 1.0)
const LANDING_CANDIDATE_STEPS := 20

@export var target: Node2D
@export var windup_duration: float = 0.5
@export var max_jump_distance: float = 150.0
@export var jump_height: float = 60.0
@export var jump_duration: float = 0.8
@export var fall_duration: float = 0.3
@export var fall_correction_speed: float = 300.0
@export var landing_duration: float = 0.12
@export var recovery_duration: float = 0.9
@export var separation_timeout: float = 0.6

@onready var visual: Node2D = $Visual
@onready var body_visual: Polygon2D = $Visual/Body
@onready var shadow: Polygon2D = $Shadow
@onready var projectile_hitbox: StaticBody2D = $ProjectileHitbox

var current_state: State = State.WINDUP
var state_timer: float = 0.0
var jump_start: Vector2 = Vector2.ZERO
var jump_destination: Vector2 = Vector2.ZERO
var jump_direction: Vector2 = Vector2.ZERO
var jump_elapsed: float = 0.0
var current_visual_height: float = 0.0
var fall_start_height: float = 0.0
var fall_elapsed: float = 0.0
var fall_duration_actual: float = 0.01
var fall_landing_position: Vector2 = Vector2.ZERO
var fall_landing_correction_required: bool = false
var last_safe_landing_position: Vector2 = Vector2.ZERO

var ground_exception_enemy_ids: Array[int] = []
var ground_exceptions_added_to_hopper_ids: Array[int] = []
var ground_exceptions_added_to_enemy_ids: Array[int] = []
var overflyable_obstacle_exception_ids: Array[int] = []
var separation_exception_timers: Dictionary = {}

var hitbox_exception_body_ids: Array[int] = []
var hitbox_exceptions_added_to_hitbox_ids: Array[int] = []
var hitbox_exceptions_added_to_body_ids: Array[int] = []
var player_projectile_exception_ids: Array[int] = []
var enemy_projectile_exception_ids: Array[int] = []
var scene_tree: SceneTree


func _ready() -> void:
	super._ready()
	scene_tree = get_tree()
	scene_tree.node_added.connect(_on_scene_node_added)
	body_visual.color = WINDUP_COLOR
	_update_visual_height(0.0)
	_sync_hitbox_body_exceptions()
	_sync_projectile_exceptions()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			target = player

	_sync_hitbox_body_exceptions()
	_sync_projectile_exceptions()

	if current_state != State.JUMP and not separation_exception_timers.is_empty():
		_update_separation_exceptions(delta)

	match current_state:
		State.WINDUP:
			_process_windup(delta)
		State.JUMP:
			_process_jump(delta)
		State.FALLING:
			_process_falling(delta)
		State.LANDING:
			_process_landing(delta)
		State.RECOVERY:
			_process_recovery(delta)


func can_deal_contact_damage() -> bool:
	return super.can_deal_contact_damage() and current_state not in [State.JUMP, State.FALLING]


func _exit_tree() -> void:
	if is_instance_valid(scene_tree) and scene_tree.node_added.is_connected(_on_scene_node_added):
		scene_tree.node_added.disconnect(_on_scene_node_added)

	_restore_projectile_exceptions()
	_restore_overflyable_obstacle_exceptions()

	for enemy_id in ground_exception_enemy_ids.duplicate():
		_restore_ground_enemy_exception(enemy_id)

	for body_id in hitbox_exception_body_ids.duplicate():
		_restore_hitbox_body_exception(body_id)


func _process_windup(delta: float) -> void:
	if is_instance_valid(target):
		state_timer += delta
		if state_timer >= maxf(0.0, windup_duration):
			_begin_jump()

	move_with_knockback(Vector2.ZERO, delta)


func _process_jump(delta: float) -> void:
	_sync_jump_collision_exceptions()
	jump_elapsed += delta

	var duration := maxf(0.01, jump_duration)
	var progress := clampf(jump_elapsed / duration, 0.0, 1.0)
	var arc_height := maxf(0.0, jump_height) * 4.0 * progress * (1.0 - progress)
	_update_visual_height(arc_height)

	var movement_velocity := Vector2.ZERO
	var remaining_distance := global_position.distance_to(jump_destination)
	if delta > 0.0 and remaining_distance > 0.0:
		var jump_speed := jump_start.distance_to(jump_destination) / duration
		var frame_speed := minf(jump_speed, remaining_distance / delta)
		movement_velocity = global_position.direction_to(jump_destination) * frame_speed

	move_with_knockback(movement_velocity, delta)

	var excluded_rids := _build_landing_excluded_rids()
	if _is_valid_landing_position(global_position, excluded_rids):
		last_safe_landing_position = global_position

	if _collided_with_flying_enemy():
		_begin_falling()
	elif get_slide_collision_count() > 0 or jump_elapsed >= duration:
		_begin_landing()


func _process_falling(delta: float) -> void:
	_sync_jump_collision_exceptions()
	fall_elapsed += delta
	var progress := clampf(fall_elapsed / maxf(0.01, fall_duration_actual), 0.0, 1.0)
	var excluded_rids := _build_landing_excluded_rids()
	var safe_before_move := _is_valid_landing_position(global_position, excluded_rids)
	var movement_velocity := Vector2.ZERO

	if safe_before_move:
		fall_landing_correction_required = false
		fall_landing_position = global_position
	else:
		if not fall_landing_correction_required or not _is_valid_landing_position(fall_landing_position, excluded_rids):
			fall_landing_position = _find_safe_fall_landing_position(global_position, excluded_rids)
		fall_landing_correction_required = true

	if fall_landing_correction_required and delta > 0.0:
		var to_safe_landing := fall_landing_position - global_position
		var distance := to_safe_landing.length()
		if distance > 0.0:
			var correction_speed := minf(maxf(0.0, fall_correction_speed), distance / delta)
			movement_velocity = to_safe_landing / distance * correction_speed

	var falling_height := fall_start_height * (1.0 - progress * progress)
	if not safe_before_move:
		falling_height = maxf(falling_height, minf(fall_start_height, 1.0))
	_update_visual_height(falling_height)
	move_with_knockback(movement_velocity, delta)

	var safe_after_move := _is_valid_landing_position(global_position, excluded_rids)
	if safe_after_move:
		fall_landing_correction_required = false
		fall_landing_position = global_position
	elif fall_landing_correction_required and get_slide_collision_count() > 0:
		fall_landing_position = _find_safe_fall_landing_position(global_position, excluded_rids)

	if fall_elapsed >= fall_duration_actual:
		if safe_after_move:
			_update_visual_height(0.0)
			_begin_landing()
		else:
			_update_visual_height(minf(fall_start_height, 1.0))


func _collided_with_flying_enemy() -> bool:
	for collision_index in range(get_slide_collision_count()):
		var collider: Variant = get_slide_collision(collision_index).get_collider()
		if not is_instance_valid(collider):
			continue
		var enemy := collider as Enemy
		if enemy != null and enemy.is_in_group("flying_enemies"):
			return true
	return false


func _process_landing(delta: float) -> void:
	state_timer += delta
	move_with_knockback(Vector2.ZERO, delta)
	if state_timer >= maxf(0.0, landing_duration):
		_set_state(State.RECOVERY)


func _process_recovery(delta: float) -> void:
	state_timer += delta
	move_with_knockback(Vector2.ZERO, delta)
	if state_timer >= maxf(0.0, recovery_duration):
		_set_state(State.WINDUP)


func _begin_jump() -> void:
	if not is_instance_valid(target):
		return

	jump_start = global_position
	last_safe_landing_position = global_position
	jump_destination = _find_landing_position(target.global_position)
	jump_direction = jump_start.direction_to(jump_destination)
	jump_elapsed = 0.0
	add_to_group("flying_enemies")
	_enable_airborne_enemy_collisions()
	_set_state(State.JUMP)
	_sync_jump_collision_exceptions()


func _begin_falling() -> void:
	if current_state != State.JUMP:
		return

	fall_start_height = current_visual_height
	fall_elapsed = 0.0
	var height_ratio := clampf(fall_start_height / maxf(0.001, jump_height), 0.0, 1.0)
	fall_duration_actual = maxf(0.01, maxf(0.0, fall_duration) * sqrt(height_ratio))

	var excluded_rids := _build_landing_excluded_rids()
	fall_landing_position = global_position
	fall_landing_correction_required = not _is_valid_landing_position(global_position, excluded_rids)
	if fall_landing_correction_required:
		fall_landing_position = _find_safe_fall_landing_position(global_position, excluded_rids)
		var correction_distance := global_position.distance_to(fall_landing_position)
		var correction_speed := maxf(1.0, fall_correction_speed)
		fall_duration_actual = maxf(fall_duration_actual, correction_distance / correction_speed)

	_set_state(State.FALLING)


func _begin_landing() -> void:
	if current_state != State.JUMP and current_state != State.FALLING:
		return

	_set_state(State.LANDING)
	remove_from_group("flying_enemies")
	_update_visual_height(0.0)
	_restore_overflyable_obstacle_exceptions()
	_resolve_landing_overlaps()


func _enable_airborne_enemy_collisions() -> void:
	for node in get_tree().get_nodes_in_group("flying_enemies"):
		if not is_instance_valid(node) or node == self:
			continue
		var enemy := node as PhysicsBody2D
		if enemy == null:
			continue
		Enemy.remove_body_exception(self, enemy)
		Enemy.remove_body_exception(enemy, self)


func _set_state(new_state: State) -> void:
	current_state = new_state
	state_timer = 0.0
	body_visual.color = WINDUP_COLOR if new_state == State.WINDUP else BODY_COLOR


func _update_visual_height(height: float) -> void:
	var visual_height := maxf(0.0, height)
	current_visual_height = visual_height
	visual.position.y = -visual_height
	projectile_hitbox.position.y = -visual_height

	var height_ratio := clampf(visual_height / maxf(0.001, jump_height), 0.0, 1.0)
	var shadow_scale := 1.0 - 0.4 * height_ratio
	shadow.scale = Vector2.ONE * shadow_scale


func _find_landing_position(target_position: Vector2) -> Vector2:
	var to_target := target_position - global_position
	if to_target.is_zero_approx():
		return global_position

	var direction := to_target.normalized()
	var distance := minf(maxf(0.0, max_jump_distance), to_target.length())
	var excluded_rids := _build_landing_excluded_rids()

	for step in range(LANDING_CANDIDATE_STEPS + 1):
		var fraction := 1.0 - float(step) / float(LANDING_CANDIDATE_STEPS)
		var candidate := global_position + direction * distance * fraction
		if _is_valid_landing_position(candidate, excluded_rids):
			return candidate

	return global_position


func _find_safe_fall_landing_position(origin: Vector2, excluded_rids: Array[RID]) -> Vector2:
	var side_direction := jump_direction.orthogonal().normalized()
	var directions: Array[Vector2] = [
		side_direction,
		-side_direction,
		-jump_direction,
		Vector2.RIGHT,
		Vector2.LEFT,
		Vector2.DOWN,
		Vector2.UP,
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
		Vector2(1.0, -1.0).normalized(),
		Vector2(-1.0, -1.0).normalized()
	]

	for radius_step in range(1, 21):
		var radius := float(radius_step) * 12.0
		for direction in directions:
			if direction.is_zero_approx():
				continue
			var candidate := origin + direction * radius
			if _is_valid_landing_position(candidate, excluded_rids):
				return candidate

	if _is_valid_landing_position(last_safe_landing_position, excluded_rids):
		return last_safe_landing_position
	if _is_valid_landing_position(jump_start, excluded_rids):
		return jump_start
	return origin


func _build_landing_excluded_rids() -> Array[RID]:
	var excluded_rids: Array[RID] = [get_rid()]
	if is_instance_valid(projectile_hitbox):
		_append_unique_rid(excluded_rids, projectile_hitbox.get_rid())
	_append_enemy_projectile_hitbox_rids(excluded_rids)

	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy := node as Enemy
		if enemy != null and enemy != self and not enemy.is_in_group("flying_enemies"):
			_append_unique_rid(excluded_rids, enemy.get_rid())

	return excluded_rids


func _is_valid_landing_position(candidate_position: Vector2, excluded_rids: Array[RID]) -> bool:
	var body_rid := get_rid()
	var space_state := get_world_2d().direct_space_state
	var shape_count := PhysicsServer2D.body_get_shape_count(body_rid)

	for shape_index in range(shape_count):
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape_rid = PhysicsServer2D.body_get_shape(body_rid, shape_index)
		query.transform = Transform2D(0.0, candidate_position) * PhysicsServer2D.body_get_shape_transform(body_rid, shape_index)
		query.collision_mask = collision_mask
		query.exclude = excluded_rids
		if not space_state.intersect_shape(query, 1).is_empty():
			return false

	return true


func _sync_jump_collision_exceptions() -> void:
	_sync_ground_enemy_exceptions()
	_sync_overflyable_obstacle_exceptions()


func _sync_ground_enemy_exceptions() -> void:
	var current_enemy_ids: Dictionary = {}
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue

		var enemy := node as Enemy
		if enemy == null or enemy == self or enemy.is_in_group("flying_enemies"):
			continue

		var enemy_id := enemy.get_instance_id()
		current_enemy_ids[enemy_id] = true
		_add_ground_enemy_exception(enemy)

	for enemy_id in ground_exception_enemy_ids.duplicate():
		if not current_enemy_ids.has(enemy_id) or _get_enemy_from_id(enemy_id) == null:
			_restore_ground_enemy_exception(enemy_id)


func _add_ground_enemy_exception(enemy: Enemy) -> void:
	var enemy_id := enemy.get_instance_id()
	if not has_body_exception(self, enemy):
		Enemy.add_body_exception(self, enemy)
		_add_id(ground_exceptions_added_to_hopper_ids, enemy_id)
	if not has_body_exception(enemy, self):
		Enemy.add_body_exception(enemy, self)
		_add_id(ground_exceptions_added_to_enemy_ids, enemy_id)
	_add_id(ground_exception_enemy_ids, enemy_id)
	_watch_collision_body(enemy)


func _sync_overflyable_obstacle_exceptions() -> void:
	for node in get_tree().get_nodes_in_group("overflyable_obstacles"):
		_add_overflyable_obstacle_exception(node)
	var room := get_tree().current_scene
	if room == null:
		return

	for node in room.find_children("*", "StaticBody2D", true, false):
		if is_instance_valid(node) and str(node.name).begins_with("Block"):
			_add_overflyable_obstacle_exception(node)


func _add_overflyable_obstacle_exception(node: Node) -> void:
	var obstacle := node as PhysicsBody2D
	if obstacle != null and not has_body_exception(self, obstacle):
		Enemy.add_body_exception(self, obstacle)
		_add_id(overflyable_obstacle_exception_ids, obstacle.get_instance_id())


func _restore_overflyable_obstacle_exceptions() -> void:
	for index in range(overflyable_obstacle_exception_ids.size() - 1, -1, -1):
		var obstacle_id := overflyable_obstacle_exception_ids[index]
		var obstacle := _get_physics_body_from_id(obstacle_id)
		if obstacle != null:
			Enemy.remove_body_exception(self, obstacle)
		overflyable_obstacle_exception_ids.remove_at(index)


func _resolve_landing_overlaps() -> void:
	var overlapping_enemy_ids: Dictionary = {}
	for enemy in _find_overlapping_ground_enemies():
		var enemy_id := enemy.get_instance_id()
		overlapping_enemy_ids[enemy_id] = true
		_add_ground_enemy_exception(enemy)
		separation_exception_timers[enemy_id] = 0.0
		enemy.apply_knockback(_get_lateral_knockback_direction(enemy), self)

	for enemy_id in ground_exception_enemy_ids.duplicate():
		if not overlapping_enemy_ids.has(enemy_id):
			_restore_ground_enemy_exception(enemy_id)


func _get_lateral_knockback_direction(enemy: Enemy) -> Vector2:
	var side_direction := jump_direction.orthogonal().normalized()
	if side_direction.is_zero_approx():
		side_direction = Vector2.RIGHT

	if (enemy.global_position - global_position).dot(side_direction) < 0.0:
		side_direction = -side_direction
	return side_direction


func _find_overlapping_ground_enemies() -> Array[Enemy]:
	var overlapping_enemies: Array[Enemy] = []
	var body_rid := get_rid()
	var space_state := get_world_2d().direct_space_state
	var excluded_rids: Array[RID] = [body_rid]
	_append_enemy_projectile_hitbox_rids(excluded_rids)

	for shape_index in range(PhysicsServer2D.body_get_shape_count(body_rid)):
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape_rid = PhysicsServer2D.body_get_shape(body_rid, shape_index)
		query.transform = global_transform * PhysicsServer2D.body_get_shape_transform(body_rid, shape_index)
		query.collision_mask = collision_mask
		query.exclude = excluded_rids

		for result in space_state.intersect_shape(query):
			var collider: Variant = result.get("collider")
			if not is_instance_valid(collider):
				continue
			var enemy := collider as Enemy
			if enemy == null or enemy == self or enemy.is_in_group("flying_enemies"):
				continue
			if not overlapping_enemies.has(enemy):
				overlapping_enemies.append(enemy)

	return overlapping_enemies


func _update_separation_exceptions(delta: float) -> void:
	var overlapping_enemy_ids: Dictionary = {}
	for enemy in _find_overlapping_ground_enemies():
		overlapping_enemy_ids[enemy.get_instance_id()] = true

	for enemy_id in separation_exception_timers.keys().duplicate():
		var enemy := _get_enemy_from_id(enemy_id)
		if enemy == null or not overlapping_enemy_ids.has(enemy_id):
			_restore_ground_enemy_exception(enemy_id)
			continue

		var elapsed := float(separation_exception_timers[enemy_id]) + delta
		var timeout := maxf(separation_timeout, enemy.knockback_duration + 0.1)
		if elapsed >= timeout:
			_restore_ground_enemy_exception(enemy_id)
		else:
			separation_exception_timers[enemy_id] = elapsed


func _restore_ground_enemy_exception(enemy_id: int) -> void:
	var enemy := _get_enemy_from_id(enemy_id)
	if ground_exceptions_added_to_hopper_ids.has(enemy_id):
		if enemy != null:
			Enemy.remove_body_exception(self, enemy)
		_remove_id(ground_exceptions_added_to_hopper_ids, enemy_id)

	if ground_exceptions_added_to_enemy_ids.has(enemy_id):
		if enemy != null:
			Enemy.remove_body_exception(enemy, self)
		_remove_id(ground_exceptions_added_to_enemy_ids, enemy_id)

	_remove_id(ground_exception_enemy_ids, enemy_id)
	separation_exception_timers.erase(enemy_id)


func _sync_hitbox_body_exceptions() -> void:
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

	var current_body_ids: Dictionary = {}
	for body in bodies:
		var body_id := body.get_instance_id()
		current_body_ids[body_id] = true
		if not has_body_exception(projectile_hitbox, body):
			Enemy.add_body_exception(projectile_hitbox, body)
			_add_id(hitbox_exceptions_added_to_hitbox_ids, body_id)
		if not has_body_exception(body, projectile_hitbox):
			Enemy.add_body_exception(body, projectile_hitbox)
			_add_id(hitbox_exceptions_added_to_body_ids, body_id)
		if hitbox_exceptions_added_to_hitbox_ids.has(body_id) or hitbox_exceptions_added_to_body_ids.has(body_id):
			_add_id(hitbox_exception_body_ids, body_id)
			if body != self:
				_watch_collision_body(body)

	for body_id in hitbox_exception_body_ids.duplicate():
		if not current_body_ids.has(body_id) or _get_physics_body_from_id(body_id) == null:
			_restore_hitbox_body_exception(body_id)


func _restore_hitbox_body_exception(body_id: int) -> void:
	var body := _get_physics_body_from_id(body_id)
	if hitbox_exceptions_added_to_hitbox_ids.has(body_id):
		if body != null and is_instance_valid(projectile_hitbox):
			Enemy.remove_body_exception(projectile_hitbox, body)
		_remove_id(hitbox_exceptions_added_to_hitbox_ids, body_id)

	if hitbox_exceptions_added_to_body_ids.has(body_id):
		if body != null and is_instance_valid(projectile_hitbox):
			Enemy.remove_body_exception(body, projectile_hitbox)
		_remove_id(hitbox_exceptions_added_to_body_ids, body_id)

	_remove_id(hitbox_exception_body_ids, body_id)


func _watch_collision_body(body: PhysicsBody2D) -> void:
	var cleanup := _on_collision_body_exiting.bind(body.get_instance_id())
	if not body.tree_exiting.is_connected(cleanup):
		body.tree_exiting.connect(cleanup, CONNECT_ONE_SHOT)


func _on_collision_body_exiting(body_id: int) -> void:
	_restore_hitbox_body_exception(body_id)
	_restore_ground_enemy_exception(body_id)


func _sync_projectile_exceptions() -> void:
	var current_player_projectiles: Dictionary = {}
	for node in get_tree().get_nodes_in_group("projectiles"):
		if not is_instance_valid(node):
			continue
		var projectile := node as PhysicsBody2D
		if projectile == null:
			continue

		var projectile_id := projectile.get_instance_id()
		current_player_projectiles[projectile_id] = true
		if not has_body_exception(projectile, self):
			Enemy.add_body_exception(projectile, self)
			_add_id(player_projectile_exception_ids, projectile_id)

	for index in range(player_projectile_exception_ids.size() - 1, -1, -1):
		var projectile_id := player_projectile_exception_ids[index]
		if not current_player_projectiles.has(projectile_id):
			var projectile := _get_physics_body_from_id(projectile_id)
			if projectile != null:
				Enemy.remove_body_exception(projectile, self)
			player_projectile_exception_ids.remove_at(index)

	var current_enemy_projectiles: Dictionary = {}
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(node):
			continue
		var projectile := node as PhysicsBody2D
		if projectile == null or not is_instance_valid(projectile_hitbox):
			continue

		var projectile_id := projectile.get_instance_id()
		current_enemy_projectiles[projectile_id] = true
		if not has_body_exception(projectile, projectile_hitbox):
			Enemy.add_body_exception(projectile, projectile_hitbox)
			_add_id(enemy_projectile_exception_ids, projectile_id)

	for index in range(enemy_projectile_exception_ids.size() - 1, -1, -1):
		var projectile_id := enemy_projectile_exception_ids[index]
		if not current_enemy_projectiles.has(projectile_id):
			var projectile := _get_physics_body_from_id(projectile_id)
			if projectile != null and is_instance_valid(projectile_hitbox):
				Enemy.remove_body_exception(projectile, projectile_hitbox)
			enemy_projectile_exception_ids.remove_at(index)


func _restore_projectile_exceptions() -> void:
	for index in range(player_projectile_exception_ids.size() - 1, -1, -1):
		var projectile := _get_physics_body_from_id(player_projectile_exception_ids[index])
		if projectile != null:
			Enemy.remove_body_exception(projectile, self)
		player_projectile_exception_ids.remove_at(index)

	for index in range(enemy_projectile_exception_ids.size() - 1, -1, -1):
		var projectile := _get_physics_body_from_id(enemy_projectile_exception_ids[index])
		if projectile != null and is_instance_valid(projectile_hitbox):
			Enemy.remove_body_exception(projectile, projectile_hitbox)
		enemy_projectile_exception_ids.remove_at(index)


func _append_enemy_projectile_hitbox_rids(excluded_rids: Array[RID]) -> void:
	for node in get_tree().get_nodes_in_group("enemy_projectile_hitboxes"):
		if is_instance_valid(node) and node is PhysicsBody2D:
			_append_unique_rid(excluded_rids, (node as PhysicsBody2D).get_rid())


func _append_unique_rid(rids: Array[RID], rid: RID) -> void:
	if not rids.has(rid):
		rids.append(rid)


func _on_scene_node_added(node: Node) -> void:
	if not is_instance_valid(node):
		return

	if node.is_in_group("projectiles"):
		var projectile := node as PhysicsBody2D
		if projectile != null and not has_body_exception(projectile, self):
			Enemy.add_body_exception(projectile, self)
			_add_id(player_projectile_exception_ids, projectile.get_instance_id())
	elif node.is_in_group("enemy_projectiles") and is_instance_valid(projectile_hitbox):
		var projectile := node as PhysicsBody2D
		if projectile != null and not has_body_exception(projectile, projectile_hitbox):
			Enemy.add_body_exception(projectile, projectile_hitbox)
			_add_id(enemy_projectile_exception_ids, projectile.get_instance_id())


func _get_enemy_from_id(instance_id: int) -> Enemy:
	var instance: Variant = instance_from_id(instance_id)
	if not is_instance_valid(instance):
		return null
	return instance as Enemy


func _get_physics_body_from_id(instance_id: int) -> PhysicsBody2D:
	var instance: Variant = instance_from_id(instance_id)
	if not is_instance_valid(instance):
		return null
	return instance as PhysicsBody2D


func _add_id(ids: Array[int], instance_id: int) -> void:
	if not ids.has(instance_id):
		ids.append(instance_id)


func _remove_id(ids: Array[int], instance_id: int) -> void:
	for index in range(ids.size() - 1, -1, -1):
		if ids[index] == instance_id:
			ids.remove_at(index)
