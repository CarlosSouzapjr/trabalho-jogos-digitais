extends RefCounted
class_name EnemyRoute

const TACTICAL_ANGLES := [0.0, 35.0, -35.0, 75.0, -75.0, 120.0, -120.0, 180.0]

var path := PackedVector2Array()
var waypoint := 0
var last_focus := Vector2.INF
var repath_timer := 0.0
var progress_origin := Vector2.ZERO
var progress_time := 0.0
var last_frame := -2
var previous_position := Vector2.ZERO
var last_destination := Vector2.INF


func movement(body, goal: Vector2, speed: float, delta: float, airborne: bool = false) -> Vector2:
	var origin: Vector2 = body.global_position
	if not is_instance_valid(body.navigation_region):
		return steer(body, origin.direction_to(goal), speed, airborne)
	var map: RID = body.navigation_map(airborne)
	if not _map_ready(map):
		return Vector2.ZERO
	var stalled := _update_progress(body, delta)
	if _should_repath(goal, stalled):
		_set_path(body, goal, NavigationServer2D.map_get_path(map, origin, goal, true))
	return _follow(body, speed, delta, airborne)


func maintain_distance(body, target: Node2D, near: float, far: float, speed: float, delta: float, orbit: bool, require_sight: bool) -> Vector2:
	var origin: Vector2 = body.global_position
	var focus := target.global_position
	var offset := origin - focus
	var distance := offset.length()
	var outward := offset.normalized() if distance > 0.0 else Vector2.RIGHT
	if not orbit and distance >= near and distance <= far and (not require_sight or has_sight(body, origin, target)):
		return Vector2.ZERO
	if not is_instance_valid(body.navigation_region):
		var direct := -outward if distance > far else outward
		if distance >= near and distance <= far:
			direct = outward.orthogonal()
		return steer(body, direct, speed, false)
	var map: RID = body.navigation_map(false)
	if not _map_ready(map) or not body.navigation_region.contains_position(focus):
		return Vector2.ZERO
	var stalled := _update_progress(body, delta)
	if _should_repath(focus, stalled):
		_plan_tactical_route(body, target, map, outward, near, far, orbit, require_sight, stalled)
	return _follow(body, speed, delta, false)


func _plan_tactical_route(body, target: Node2D, map: RID, outward: Vector2, near: float, far: float, orbit: bool, require_sight: bool, stalled: bool) -> void:
	var origin: Vector2 = body.global_position
	var focus := target.global_position
	var desired_distance := (near + far) * 0.5
	var orbit_offset := 48.0 if orbit else 0.0
	var best_path := PackedVector2Array()
	var best_score := INF
	for degrees in TACTICAL_ANGLES:
		var desired := focus + outward.rotated(deg_to_rad(degrees + orbit_offset)) * desired_distance
		var destination := NavigationServer2D.map_get_closest_point(map, desired)
		if origin.distance_to(destination) < 12.0:
			continue
		var candidate := NavigationServer2D.map_get_path(map, origin, destination, true)
		if candidate.size() < 2 or candidate[-1].distance_to(destination) > 4.0:
			continue
		var score := absf(destination.distance_to(focus) - desired_distance) * 2.0 + absf(degrees) * 0.6
		for i in range(1, candidate.size()):
			score += candidate[i - 1].distance_to(candidate[i])
		if require_sight and not has_sight(body, destination, target):
			score += 600.0
		if stalled and destination.distance_to(last_destination) < 42.0:
			score += 500.0
		if score < best_score:
			best_score = score
			best_path = candidate
	_set_path(body, focus, best_path)


func has_sight(body, origin: Vector2, target: Node2D) -> bool:
	var excluded: Array[RID] = [body.get_rid()]
	if target is PhysicsBody2D:
		excluded.append(target.get_rid())
	var ray := PhysicsRayQueryParameters2D.create(origin, target.global_position, 5, excluded)
	return body.get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _map_ready(map: RID) -> bool:
	return map.is_valid() and NavigationServer2D.map_get_iteration_id(map) > 0


func _update_progress(body, delta: float) -> bool:
	var frame := Engine.get_physics_frames()
	var origin: Vector2 = body.global_position
	repath_timer -= delta
	if frame != last_frame + 1 or origin.distance_to(previous_position) > 64.0:
		progress_origin = origin
		progress_time = 0.0
		repath_timer = 0.0
		waypoint = path.size()
	last_frame = frame
	previous_position = origin
	if origin.distance_to(progress_origin) > 6.0 or waypoint >= path.size():
		progress_origin = origin
		progress_time = 0.0
	else:
		progress_time += delta
	return progress_time >= body.navigation_stuck_time


func _should_repath(focus: Vector2, stalled: bool) -> bool:
	return stalled or (repath_timer <= 0.0 and (waypoint >= path.size() or focus.distance_to(last_focus) > 12.0))


func _set_path(body, focus: Vector2, next_path: PackedVector2Array) -> void:
	path = next_path
	waypoint = 0
	last_focus = focus
	last_destination = path[-1] if not path.is_empty() else Vector2.INF
	repath_timer = body.navigation_repath_interval
	progress_time = 0.0
	progress_origin = body.global_position


func _follow(body, speed: float, delta: float, airborne: bool) -> Vector2:
	var origin: Vector2 = body.global_position
	while waypoint < path.size() and origin.distance_to(path[waypoint]) <= (5.0 if waypoint == path.size() - 1 else 7.0):
		waypoint += 1
	if waypoint >= path.size():
		return Vector2.ZERO
	var offset := path[waypoint] - origin
	var step_speed := minf(speed, offset.length() / maxf(delta, 0.001))
	return steer(body, offset.normalized(), step_speed, airborne)


func steer(body, direction: Vector2, speed: float, airborne: bool = false) -> Vector2:
	if direction.is_zero_approx() or body.navigation_separation <= 0.0:
		return direction * speed
	var tangent := direction.orthogonal()
	var pressure := 0.0
	var crowded := false
	for node in body.get_tree().get_nodes_in_group("enemies"):
		if node == body or node.is_in_group("flying_enemies") != airborne:
			continue
		var offset: Vector2 = node.global_position - body.global_position
		var distance := offset.length()
		var clearance: float = body.navigation_clearance() + node.navigation_clearance() + body.navigation_separation
		if distance >= clearance or offset.dot(direction) < -6.0:
			continue
		crowded = true
		# Both actors yield to their own right when meeting head-on.
		var side := -1.0 if offset.dot(tangent) > 4.0 else 1.0
		pressure += side * (1.0 - distance / clearance)
	if not crowded:
		return direction * speed
	var preferred := (direction + tangent * clampf(pressure * 2.0, -1.2, 1.2)).normalized()
	var side := -1.0 if pressure < 0.0 else 1.0
	for option: Vector2 in [preferred, direction, direction.rotated(side * PI / 3.0), direction.rotated(-side * PI / 3.0)]:
		var motion := option * 12.0
		if is_instance_valid(body.navigation_region) and not body.navigation_region.contains_position(body.global_position + motion):
			continue
		if not body.test_move(body.global_transform, motion):
			return option * speed
	return direction * speed
