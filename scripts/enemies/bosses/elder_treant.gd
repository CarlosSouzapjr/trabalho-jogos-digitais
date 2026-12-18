extends Enemy
class_name ElderTreant

const Warning := preload("res://scripts/enemies/boss_warning.gd")

enum State { MOVE, BRANCH, ROOTS, LEAVES, LEAF_BARRAGE, GENERAL_ERUPTION, IMPACT, PHASE_SHIFT, RECOVERY, DEAD }

const PROJECTILE := preload("res://scenes/enemies/enemy_projectile.tscn")
const BRANCH_COLOR := Color(1.0, 0.73, 0.30)
const ROOT_COLOR := Color(0.96, 0.39, 0.28)
const LEAF_COLOR := Color(0.69, 0.91, 0.27)
const ERUPTION_COLOR := Color(0.86, 0.28, 0.53)

@export var target: CharacterBody2D
@export var arena_bounds: Rect2
@export var attack_recovery := 1.1
@export var impact_duration := 0.18
@export_range(0.1, 0.9, 0.01) var phase_health_fraction := 0.5
@export var phase_shift_duration := 0.8
@export var phase_speed_multiplier := 1.2
@export var phase_interval_multiplier := 0.8

@export_group("Golpe de galhos")
@export var branch_range := 105.0
@export var phase_branch_range := 142.0
@export_range(1.0, 180.0, 1.0) var branch_arc_degrees := 108.0
@export var branch_damage := 2
@export var branch_windup := 0.7
@export var branch_cooldown := 3.0

@export_group("Raízes")
@export_range(1, 12, 1) var root_count := 3
@export_range(1, 12, 1) var chasing_root_count := 5
@export var root_radius := 52.0
@export var root_spacing := 48.0
@export var root_windup := 0.8
@export var root_damage := 1
@export var root_cooldown := 6.0

@export_group("Tempestade de folhas")
@export var leaf_windup := 0.8
@export var leaf_cooldown := 8.0
@export_range(1, 60, 1) var leaves_per_spiral := 26
@export_range(0.04, 0.5, 0.01) var leaf_interval := 0.085
@export var leaf_angle_step_degrees := 23.0
@export var leaf_speed := 265.0
@export var leaf_damage := 1

@export_group("Erupção Generalizada")
@export_range(0.1, 0.85, 0.01) var eruption_coverage := 0.7
@export var eruption_windup := 1.5
@export var eruption_cooldown := 12.0
@export var eruption_damage := 2
@export_range(32.0, 96.0, 1.0) var eruption_cell_size := 48.0
@export_range(0.0, 1.5, 0.05) var reaction_time_margin := 0.4
@export_range(0.5, 1.0, 0.05) var safe_walk_speed_factor := 0.85
@export_range(1.0, 20.0, 1.0) var refuge_margin := 8.0

@onready var body_visual: Polygon2D = $Visual/Body
@onready var canopy_visual: Polygon2D = $Visual/Canopy
@onready var boss_hud: CanvasLayer = $BossHUD
@onready var health_bar: TextureProgressBar = $BossHUD/HealthBar
@onready var leaves: Node2D = $Leaves

var state := State.MOVE
var state_elapsed := 0.0
var phase_two := false
var combat_active := true
var aim_direction := Vector2.RIGHT
var last_attack := State.MOVE
var impact_attack := State.MOVE
var cooldowns := {State.BRANCH: 0.0, State.ROOTS: 0.9, State.LEAVES: 2.0, State.GENERAL_ERUPTION: 0.0}
var root_points: Array[Vector2] = []
var roots_remaining := 0
var leaves_fired := 0
var danger_tiles: Array[Rect2] = []
var refuge_centers: Array[Vector2] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	super._ready()
	health_bar.max_value = max_health
	health_bar.value = current_health


func set_combat_active(active: bool) -> void:
	combat_active = active and state != State.DEAD
	set_physics_process(combat_active)
	boss_hud.visible = combat_active
	if not combat_active:
		velocity = Vector2.ZERO


func can_deal_contact_damage() -> bool:
	return combat_active and super.can_deal_contact_damage()


func take_damage(amount: float) -> void:
	super.take_damage(amount)
	health_bar.value = current_health


func die() -> void:
	if state == State.DEAD:
		return
	root_points.clear()
	danger_tiles.clear()
	refuge_centers.clear()
	_set_state(State.DEAD)
	set_combat_active(false)
	for projectile in leaves.get_children():
		projectile.set_physics_process(false)
		projectile.queue_free()
	super.die()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as CharacterBody2D
	for attack in cooldowns:
		cooldowns[attack] = maxf(0.0, cooldowns[attack] - delta)
	state_elapsed += delta
	if state != State.MOVE:
		queue_redraw()

	if not phase_two and current_health <= max_health * phase_health_fraction and state in [State.MOVE, State.RECOVERY]:
		phase_two = true
		body_visual.color = Color(0.51, 0.24, 0.18)
		canopy_visual.color = Color(0.77, 0.36, 0.14)
		for attack in [State.BRANCH, State.ROOTS, State.LEAVES]:
			cooldowns[attack] *= phase_interval_multiplier
		_set_state(State.PHASE_SHIFT)

	if state == State.RECOVERY and state_elapsed >= attack_recovery * _interval_multiplier():
		_set_state(State.MOVE)
	if state == State.MOVE:
		_choose_attack()
	if state in [State.MOVE, State.RECOVERY]:
		_move_toward_target(delta)
		return

	velocity = Vector2.ZERO
	_knockback_active = false
	match state:
		State.BRANCH:
			if state_elapsed >= branch_windup:
				_hit_with_branches()
				_begin_impact(State.BRANCH)
		State.ROOTS:
			if state_elapsed >= root_windup:
				_hit_with_roots()
				_begin_impact(State.ROOTS)
		State.LEAVES:
			if state_elapsed >= leaf_windup:
				leaves_fired = 0
				_set_state(State.LEAF_BARRAGE)
				_advance_leaf_barrage()
		State.LEAF_BARRAGE:
			_advance_leaf_barrage()
		State.GENERAL_ERUPTION:
			if state_elapsed >= eruption_windup:
				_resolve_general_eruption()
				_begin_impact(State.GENERAL_ERUPTION)
		State.IMPACT:
			if state_elapsed >= impact_duration:
				_finish_impact()
		State.PHASE_SHIFT:
			if state_elapsed >= phase_shift_duration:
				_set_state(State.RECOVERY)


func _choose_attack() -> void:
	if not is_instance_valid(target) or not arena_bounds.has_point(target.global_position):
		return
	var options: Array[State] = []
	if cooldowns[State.BRANCH] <= 0.0 and global_position.distance_to(target.global_position) <= _branch_range():
		options.append(State.BRANCH)
	for attack in [State.ROOTS, State.LEAVES]:
		if cooldowns[attack] <= 0.0:
			options.append(attack)
	if phase_two and cooldowns[State.GENERAL_ERUPTION] <= 0.0 and leaves.get_child_count() == 0:
		options.append(State.GENERAL_ERUPTION)
	options.shuffle()
	if last_attack in options:
		options.erase(last_attack)
		options.append(last_attack)
	for attack in options:
		if attack == State.GENERAL_ERUPTION and not _plan_general_eruption():
			cooldowns[attack] = 1.0
			continue
		var toward := global_position.direction_to(target.global_position)
		aim_direction = toward if not toward.is_zero_approx() else Vector2.RIGHT
		if attack == State.ROOTS:
			roots_remaining = chasing_root_count if phase_two else 1
			_mark_roots()
		_set_state(attack)
		return


func _move_toward_target(delta: float) -> void:
	var movement := Vector2.ZERO
	if is_instance_valid(target) and arena_bounds.has_point(target.global_position):
		var offset := target.global_position - global_position
		if offset.length() > _branch_range() * 0.8 or not navigation.has_sight(self, global_position, target):
			var movement_speed := speed * (phase_speed_multiplier if phase_two else 1.0)
			movement = navigation.movement(self, target.global_position, movement_speed, delta)
	move_with_knockback(movement, delta)


func _hit_with_branches() -> void:
	if not _can_hit_target():
		return
	var offset := _player_hitbox().global_position - global_position
	if offset.length() <= _branch_range() + _player_radius() and absf(aim_direction.angle_to(offset)) <= deg_to_rad(branch_arc_degrees * 0.5):
		target.receive_enemy_hit(branch_damage, true, target.global_position - global_position)


func _mark_roots() -> void:
	root_points.clear()
	if not is_instance_valid(target):
		return
	var center := target.global_position
	if phase_two or root_count == 1:
		root_points.append(center)
		return
	var angle := center.direction_to(arena_bounds.get_center()).angle()
	for i in range(root_count):
		var point := center + Vector2.from_angle(angle + TAU * float(i) / root_count) * root_spacing
		root_points.append(point.clamp(arena_bounds.position, arena_bounds.end))


func _hit_with_roots() -> void:
	if _can_hit_target():
		var center := _player_hitbox().global_position
		var radius := root_radius + _player_radius()
		for point in root_points:
			if point.distance_to(center) <= radius:
				target.receive_enemy_hit(root_damage, false, target.global_position - global_position)
				break


func _advance_leaf_barrage() -> void:
	while leaves_fired < leaves_per_spiral and state_elapsed >= leaves_fired * leaf_interval:
		var sweep := deg_to_rad(leaf_angle_step_degrees) * leaves_fired
		_launch_leaf(aim_direction.angle() + sweep)
		if phase_two:
			_launch_leaf(aim_direction.angle() + PI - sweep)
		leaves_fired += 1
	if leaves_fired >= leaves_per_spiral:
		_finish_attack(State.LEAVES, leaf_cooldown)


func _launch_leaf(angle: float) -> void:
	var projectile := PROJECTILE.instantiate() as EnemyProjectile
	projectile.position = leaves.to_local(global_position)
	projectile.direction = Vector2.from_angle(angle)
	projectile.speed = leaf_speed
	projectile.damage = leaf_damage
	projectile.lifetime = arena_bounds.size.length() / maxf(leaf_speed, 1.0) + 0.25
	projectile.room_limit.initialized = true
	projectile.room_limit.enforced = true
	projectile.room_limit.regions.append(arena_bounds)
	projectile.shot_style = EnemyProjectile.Art.Style.LEAF
	leaves.add_child(projectile)


func _plan_general_eruption() -> bool:
	danger_tiles.clear()
	refuge_centers.clear()
	var hitbox := _player_hitbox()
	if hitbox == null or not hitbox.shape is CircleShape2D or not target.has_method("stat_bonus"):
		return false
	var base_speed := float(target.get("move_speed"))
	var current_speed := base_speed + float(target.call("stat_bonus", "speed_bonus"))
	var budget := (eruption_windup - reaction_time_margin) * minf(base_speed, current_speed) * safe_walk_speed_factor
	if budget <= 0.0:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	var footprint := CircleShape2D.new()
	query.shape = footprint
	query.exclude = [target.get_rid()]
	var walk_mask := target.collision_mask
	if float(target.get("dash_remaining")) > 0.0:
		walk_mask = int(target.get("dash_original_mask"))
	query.collision_mask = walk_mask
	var space := get_world_2d().direct_space_state
	var start := hitbox.global_position
	var radius := _player_radius()
	footprint.radius = radius + 1.0
	query.transform = Transform2D(0.0, start)
	if not space.intersect_shape(query, 1).is_empty():
		return false

	var grid := Vector2i(ceili(arena_bounds.size.x / eruption_cell_size), ceili(arena_bounds.size.y / eruption_cell_size))
	var cell_size := arena_bounds.size / Vector2(grid)
	var walkable: Dictionary[Vector2i, Rect2] = {}
	footprint.radius = 1.0
	query.exclude = [target.get_rid(), get_rid()]
	for y in range(grid.y):
		for x in range(grid.x):
			var key := Vector2i(x, y)
			var tile := Rect2(arena_bounds.position + Vector2(key) * cell_size, cell_size)
			query.transform = Transform2D(0.0, tile.get_center())
			if space.intersect_shape(query, 1).is_empty():
				walkable[key] = tile
	query.exclude = [target.get_rid()]
	footprint.radius = radius + refuge_margin
	var candidates: Array[Vector2] = []
	for tile: Rect2 in walkable.values():
		var point := tile.get_center()
		query.transform = Transform2D(0.0, point)
		if arena_bounds.grow(-footprint.radius).has_point(point) and space.intersect_shape(query, 1).is_empty():
			candidates.append(point)
	candidates.shuffle()
	footprint.radius = radius + 1.0
	query.transform = Transform2D(0.0, start)
	# A swept hitbox certifies a straight walking route. If none fits, skip the attack.
	for point in candidates:
		var motion := point - start
		if motion.length() > budget:
			continue
		query.motion = motion
		var fractions := space.cast_motion(query)
		if fractions.size() == 2 and fractions[0] >= 1.0:
			refuge_centers.append(point)
			break
	if refuge_centers.is_empty():
		return false

	var spacing := 2.0 * (radius + refuge_margin) + maxf(cell_size.x, cell_size.y) * 2.0
	for point in candidates:
		if refuge_centers.any(func(center: Vector2) -> bool:
			var offset := (point - center).abs()
			return maxf(offset.x, offset.y) < spacing):
			continue
		refuge_centers.append(point)
		if refuge_centers.size() == 3:
			break
	if refuge_centers.size() < 2:
		return false
	return _select_danger_tiles(walkable, radius + refuge_margin)


func _select_danger_tiles(walkable: Dictionary[Vector2i, Rect2], clearance: float) -> bool:
	var safe: Dictionary[Vector2i, int] = {}
	var tile_order := walkable.keys()
	for key in tile_order:
		for i in range(refuge_centers.size()):
			var refuge := Rect2(refuge_centers[i] - Vector2.ONE * clearance, Vector2.ONE * clearance * 2.0)
			if walkable[key].intersects(refuge):
				safe[key] = i
				break
	var safe_target := ceili(walkable.size() * (1.0 - eruption_coverage))
	tile_order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _distance_to_refuge(walkable[a].get_center()) < _distance_to_refuge(walkable[b].get_center()))
	for key in tile_order:
		if safe.size() >= safe_target:
			break
		if not safe.has(key):
			var owner_id := _neighboring_refuge(key, safe)
			if owner_id >= 0:
				safe[key] = owner_id
	if safe.size() < safe_target:
		return false
	for key in tile_order:
		if not safe.has(key):
			danger_tiles.append(walkable[key])
	return not danger_tiles.is_empty()


func _distance_to_refuge(point: Vector2) -> float:
	var closest := INF
	for center in refuge_centers:
		closest = minf(closest, point.distance_squared_to(center))
	return closest


func _neighboring_refuge(key: Vector2i, safe: Dictionary[Vector2i, int]) -> int:
	var owner_id := -1
	for y in range(-1, 2):
		for x in range(-1, 2):
			var neighbor := key + Vector2i(x, y)
			if not safe.has(neighbor):
				continue
			if owner_id >= 0 and owner_id != safe[neighbor]:
				return -1
			owner_id = safe[neighbor]
	return owner_id


func _resolve_general_eruption() -> void:
	if not _can_hit_target():
		return
	var center := _player_hitbox().global_position
	var radius := _player_radius()
	for tile in danger_tiles:
		if tile.grow(radius).has_point(center):
			target.receive_enemy_hit(eruption_damage, false, target.global_position - global_position)
			return


func _player_hitbox() -> CollisionShape2D:
	if not is_instance_valid(target):
		return null
	return target.get_node_or_null("CollisionShape2D") as CollisionShape2D


func _player_radius() -> float:
	var hitbox := _player_hitbox()
	if hitbox != null and hitbox.shape is CircleShape2D:
		var transform_scale := hitbox.global_scale.abs()
		return (hitbox.shape as CircleShape2D).radius * maxf(transform_scale.x, transform_scale.y)
	return 0.0


func _can_hit_target() -> bool:
	return _player_hitbox() != null and target.has_method("receive_enemy_hit") and arena_bounds.has_point(target.global_position)


func _branch_range() -> float:
	return phase_branch_range if phase_two else branch_range


func _interval_multiplier() -> float:
	return phase_interval_multiplier if phase_two else 1.0


func _begin_impact(attack: State) -> void:
	impact_attack = attack
	_set_state(State.IMPACT)


func _finish_impact() -> void:
	match impact_attack:
		State.BRANCH:
			_finish_attack(State.BRANCH, branch_cooldown)
		State.ROOTS:
			roots_remaining -= 1
			if roots_remaining > 0 and is_instance_valid(target):
				_mark_roots()
				_set_state(State.ROOTS)
			else:
				_finish_attack(State.ROOTS, root_cooldown)
		State.GENERAL_ERUPTION:
			_finish_attack(State.GENERAL_ERUPTION, eruption_cooldown)


func _finish_attack(attack: State, cooldown: float) -> void:
	cooldowns[attack] = cooldown if attack == State.GENERAL_ERUPTION else cooldown * _interval_multiplier()
	last_attack = attack
	root_points.clear()
	danger_tiles.clear()
	refuge_centers.clear()
	_set_state(State.RECOVERY)


func _set_state(next: State) -> void:
	state = next
	state_elapsed = 0.0
	queue_redraw()


func _draw() -> void:
	var impact := state == State.IMPACT
	var display_state := impact_attack if impact else state
	var opacity := 0.92 if impact else 0.72
	match display_state:
		State.BRANCH:
			var fill := 1.0 if impact else Warning.progress(state_elapsed, branch_windup)
			Warning.cone(self, aim_direction.angle(), deg_to_rad(branch_arc_degrees * 0.5), _branch_range(),
				fill, Color(BRANCH_COLOR, opacity))
		State.ROOTS:
			var fill := 1.0 if impact else Warning.progress(state_elapsed, root_windup)
			for point in root_points:
				Warning.marker(self, to_local(point), root_radius, fill, Color(ROOT_COLOR, opacity))
		State.LEAVES, State.LEAF_BARRAGE:
			var fill := Warning.progress(state_elapsed, leaf_windup) if state == State.LEAVES else 1.0
			Warning.marker(self, Vector2.ZERO, 72.0, fill, Color(LEAF_COLOR, opacity), Warning.RING)
		State.GENERAL_ERUPTION:
			var fill := 1.0 if impact else Warning.progress(state_elapsed, eruption_windup)
			for tile in danger_tiles:
				Warning.tile(self, Rect2(to_local(tile.position), tile.size), fill, Color(ERUPTION_COLOR, opacity))
			for center in refuge_centers:
				Warning.marker(self, to_local(center), 19.0, 1.0, Color(0.40, 1.0, 0.69, 0.9), Warning.RING)
		State.PHASE_SHIFT:
			Warning.marker(self, Vector2.ZERO, 92.0, Warning.progress(state_elapsed, phase_shift_duration),
				Color(1.0, 0.48, 0.21, 0.8), Warning.RING)
