extends Enemy
class_name Lich

const Warning := preload("res://scripts/enemies/boss_warning.gd")

enum State { MOVE, VOLLEY, NOVA, NOVA_GAP, SUMMON, TELEPORT, HIDDEN, RECOVERY, PHASE_SHIFT, DEAD }

const PROJECTILE := preload("res://scenes/enemies/enemy_projectile.tscn")
const CHASER := preload("res://scenes/enemies/chaser.tscn")
const SHOOTER := preload("res://scenes/enemies/shooter.tscn")
const VOLLEY_COLOR := Color(0.85, 0.48, 1.0)
const NOVA_COLOR := Color(0.32, 1.0, 0.82)
const SUMMON_COLOR := Color(1.0, 0.67, 0.28)
const TELEPORT_COLOR := Color(0.62, 0.77, 1.0)
const SUMMON_RADIUS := 22.0
const TELEPORT_RADIUS := 34.0

@export var target: Node2D
## Bounds of the arena in world coordinates.
@export var arena_bounds: Rect2
var summon_chaser_art: Resource
var summon_shooter_art: Resource
@export var retreat_distance := 185.0
@export var approach_distance := 330.0
@export var attack_recovery := 1.15
@export_range(0.1, 0.9, 0.01) var phase_health_fraction := 0.5
@export var phase_speed_multiplier := 1.2
@export var phase_interval_multiplier := 0.8
@export var phase_shift_duration := 0.8

@export_group("Rajada")
@export var volley_cooldown := 3.2
@export var volley_windup := 0.845
@export_range(1, 30, 1) var volley_count := 5
@export_range(1, 30, 1) var phase_volley_count := 7
@export var volley_spread_degrees := 60.0
@export var volley_speed := 340.0
@export var volley_damage := 1

@export_group("Nova")
@export var nova_cooldown := 6.0
@export var nova_windup := 1.105
@export_range(1, 36, 1) var nova_count := 12
@export var nova_speed := 290.0
@export var nova_damage := 1
@export var nova_wave_interval := 0.70

@export_group("Invocação")
@export var summon_cooldown := 9.0
@export var summon_windup := 1.235
@export_range(0.1, 1.0, 0.01) var summon_distance_multiplier := 0.7
@export_range(1, 12, 1) var summon_count := 2
@export_range(1, 12, 1) var phase_summon_count := 3
@export_range(1, 12, 1) var summon_limit := 4
@export_range(1, 12, 1) var phase_summon_limit := 6
@export_range(0.0, 1.0, 0.01) var phase_shooter_chance := 0.6

@export_group("Teletransporte")
@export var teleport_cooldown := 7.0
@export var phase_teleport_multiplier := 0.7
@export var teleport_trigger_distance := 115.0
@export var teleport_min_distance := 235.0
@export var teleport_windup := 0.585
@export var teleport_hidden_duration := 0.26

@onready var visual: Node2D = $Visual
@onready var body_visual: Polygon2D = $Visual/Body
@onready var boss_hud: CanvasLayer = $BossHUD
@onready var health_bar: TextureProgressBar = $BossHUD/HealthBar
@onready var conjured: Node2D = $Conjured

var state := State.MOVE
var state_elapsed := 0.0
var phase_two := false
var combat_active := true
var aim_angle := 0.0
var marked_positions: Array[Vector2] = []
var summon_positions: Array[Vector2] = []
var summoned_enemies: Array[Enemy] = []
var summon_shooter := false
var last_attack := State.MOVE
var cooldowns := {State.VOLLEY: 0.0, State.NOVA: 1.1, State.SUMMON: 2.0, State.TELEPORT: 0.0}
var location_shape := CircleShape2D.new()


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
	return combat_active and state != State.HIDDEN and super.can_deal_contact_damage()


func take_damage(amount: float) -> void:
	super.take_damage(amount)
	health_bar.value = current_health


func die() -> void:
	if state == State.DEAD:
		return
	summon_positions.clear()
	marked_positions.clear()
	_set_state(State.DEAD)
	set_combat_active(false)
	conjured.process_mode = Node.PROCESS_MODE_DISABLED
	conjured.queue_free()
	super.die()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
	for action in cooldowns:
		cooldowns[action] = maxf(0.0, cooldowns[action] - delta)
	state_elapsed += delta
	if state != State.MOVE:
		queue_redraw()
	if state != State.SUMMON and not summon_positions.is_empty():
		_summon_enemies()
		queue_redraw()

	if not phase_two and current_health <= max_health * phase_health_fraction and state in [State.MOVE, State.RECOVERY]:
		phase_two = true
		body_visual.color = Color(0.69, 0.18, 0.42)
		for action in cooldowns:
			cooldowns[action] *= phase_interval_multiplier
		cooldowns[State.TELEPORT] *= phase_teleport_multiplier
		_set_state(State.PHASE_SHIFT)

	if state == State.RECOVERY and state_elapsed >= attack_recovery * _interval_multiplier():
		_set_state(State.MOVE)
	if state == State.MOVE:
		_choose_action()
	if state in [State.MOVE, State.RECOVERY]:
		_move_relative_to_player(delta)
		return

	velocity = Vector2.ZERO
	_knockback_active = false
	match state:
		State.VOLLEY:
			if state_elapsed >= volley_windup:
				_cast_volley()
				_finish_action(State.VOLLEY, volley_cooldown)
		State.NOVA:
			if state_elapsed >= nova_windup:
				_cast_nova(0.0)
				if phase_two:
					_set_state(State.NOVA_GAP)
				else:
					_finish_action(State.NOVA, nova_cooldown)
		State.NOVA_GAP:
			if state_elapsed >= nova_wave_interval:
				_cast_nova(_nova_wave_offset())
				_finish_action(State.NOVA, nova_cooldown)
		State.SUMMON:
			if state_elapsed >= summon_windup:
				_summon_enemies()
				_finish_action(State.SUMMON, summon_cooldown)
		State.TELEPORT:
			if state_elapsed >= teleport_windup:
				visual.hide()
				_set_state(State.HIDDEN)
		State.HIDDEN:
			if state_elapsed >= teleport_hidden_duration:
				_finish_teleport()
		State.PHASE_SHIFT:
			if state_elapsed >= phase_shift_duration:
				_set_state(State.RECOVERY)


func _choose_action() -> void:
	if not is_instance_valid(target):
		return
	if cooldowns[State.TELEPORT] <= 0.0 and global_position.distance_to(target.global_position) <= teleport_trigger_distance:
		marked_positions = _find_positions(1, TELEPORT_RADIUS, teleport_min_distance, teleport_trigger_distance)
		if not marked_positions.is_empty():
			_set_state(State.TELEPORT)
			return

	var options: Array[State] = []
	for attack in [State.VOLLEY, State.NOVA]:
		if cooldowns[attack] <= 0.0:
			options.append(attack)
	var summon_slots := 0
	if cooldowns[State.SUMMON] <= 0.0 and summon_positions.is_empty():
		summon_slots = _summon_capacity()
		if summon_slots > 0:
			options.append(State.SUMMON)
	options.shuffle()
	if last_attack in options:
		options.erase(last_attack)
		options.append(last_attack)
	for attack in options:
		if attack == State.SUMMON:
			summon_positions = _find_positions(summon_slots, SUMMON_RADIUS, 125.0, 65.0, summon_distance_multiplier)
			if summon_positions.is_empty():
				continue
			summon_shooter = phase_two and randf() < phase_shooter_chance
		aim_angle = global_position.direction_to(target.global_position).angle()
		_set_state(attack)
		return


func _move_relative_to_player(delta: float) -> void:
	if not is_instance_valid(target):
		move_with_knockback(Vector2.ZERO, delta)
		return
	var speed_multiplier := phase_speed_multiplier if phase_two else 1.0
	var movement := navigation.maintain_distance(self, target, retreat_distance, approach_distance, speed * speed_multiplier, delta, true, false)
	move_with_knockback(movement, delta)


func _cast_volley() -> void:
	var count := phase_volley_count if phase_two else volley_count
	for i in range(count):
		_launch_projectile(_volley_angle(i, count), volley_speed, volley_damage, false)


func _volley_angle(index: int, count: int) -> float:
	var offset := float(index) / float(count - 1) - 0.5 if count > 1 else 0.0
	return aim_angle + offset * deg_to_rad(volley_spread_degrees)


func _cast_nova(offset: float) -> void:
	for i in range(nova_count):
		_launch_projectile(aim_angle + offset + TAU * float(i) / nova_count, nova_speed, nova_damage, true)


func _nova_wave_offset() -> float:
	return PI / nova_count


func _launch_projectile(angle: float, projectile_speed: float, projectile_damage: int, nova: bool) -> void:
	var projectile := PROJECTILE.instantiate() as EnemyProjectile
	projectile.position = conjured.to_local(global_position)
	projectile.direction = Vector2.from_angle(angle)
	projectile.speed = projectile_speed
	projectile.damage = projectile_damage
	projectile.lifetime = arena_bounds.size.length() / maxf(projectile_speed, 1.0) + 0.25
	projectile.room_limit.initialized = true
	projectile.room_limit.enforced = true
	projectile.room_limit.regions.append(arena_bounds)
	projectile.shot_style = EnemyProjectile.Art.Style.NOVA if nova else EnemyProjectile.Art.Style.ARCANE
	if nova:
		projectile.set_collision_mask_value(3, false) # Obstáculos internos usam a camada 3.
	conjured.add_child(projectile)


func _summon_capacity() -> int:
	var living := 0
	for enemy in summoned_enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			living += 1
	var limit := phase_summon_limit if phase_two else summon_limit
	var count := phase_summon_count if phase_two else summon_count
	return clampi(limit - living, 0, count)


func _summon_enemies() -> void:
	# An occupied mark stays visible until the actor blocking the spawn moves away.
	var blocked: Array[Vector2] = []
	var arena := get_parent() as Node2D
	for point in summon_positions:
		if not _location_is_free(point, SUMMON_RADIUS):
			blocked.append(point)
			continue
		var enemy := (SHOOTER if summon_shooter else CHASER).instantiate() as Enemy
		var skin := summon_shooter_art if summon_shooter else summon_chaser_art
		if skin != null:
			enemy.get_node("DungeonSprite").set("art", skin)
		enemy.set("target", target)
		enemy.navigation_region = navigation_region
		enemy.position = arena.to_local(point)
		summoned_enemies.append(enemy)
		enemy.died.connect(_on_summoned_enemy_died, CONNECT_ONE_SHOT)
		# The encounter owns materialized summons, so they outlive the Lich.
		arena.add_child(enemy)
		summon_shooter = false
	summon_positions = blocked


func _on_summoned_enemy_died(enemy: Enemy) -> void:
	summoned_enemies.erase(enemy)


func _finish_teleport() -> void:
	var destination := marked_positions[0]
	if _location_is_free(destination, TELEPORT_RADIUS, teleport_min_distance):
		global_position = destination
		reset_physics_interpolation()
	visual.show()
	var cooldown := teleport_cooldown * (phase_teleport_multiplier if phase_two else 1.0)
	_finish_action(State.TELEPORT, cooldown)


func _find_positions(count: int, radius: float, player_clearance: float, origin_clearance: float, distance_multiplier: float = 1.0) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var safe_bounds := arena_bounds.grow(-56.0)
	if not safe_bounds.has_area():
		return positions
	var candidates: Array[Vector2] = []
	for row in range(5):
		for column in range(7):
			candidates.append(safe_bounds.position + safe_bounds.size * Vector2(column / 6.0, row / 4.0))
	candidates.shuffle()
	for candidate in candidates:
		var point := global_position.lerp(candidate, distance_multiplier)
		if not arena_bounds.grow(-radius).has_point(point):
			continue
		if global_position.distance_to(point) < origin_clearance or not _location_is_free(point, radius, player_clearance):
			continue
		if positions.any(func(other: Vector2) -> bool: return other.distance_to(point) < 68.0):
			continue
		positions.append(point)
		if positions.size() >= count:
			break
	return positions


func _location_is_free(point: Vector2, radius: float, player_clearance: float = 0.0) -> bool:
	if player_clearance > 0.0 and (not is_instance_valid(target) or point.distance_to(target.global_position) < player_clearance):
		return false
	location_shape.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = location_shape
	query.transform = Transform2D(0.0, point)
	query.collision_mask = collision_mask
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _finish_action(action: State, cooldown: float) -> void:
	cooldowns[action] = cooldown * _interval_multiplier()
	if action != State.TELEPORT:
		last_attack = action
	marked_positions.clear()
	_set_state(State.RECOVERY)


func _interval_multiplier() -> float:
	return phase_interval_multiplier if phase_two else 1.0


func _set_state(next: State) -> void:
	state = next
	state_elapsed = 0.0
	queue_redraw()


func _draw() -> void:
	for point in summon_positions:
		var fill := Warning.progress(state_elapsed, summon_windup) if state == State.SUMMON else 1.0
		Warning.marker(self, to_local(point), SUMMON_RADIUS, fill, Color(SUMMON_COLOR, 0.8), Warning.TARGET)
	match state:
		State.VOLLEY:
			var count := phase_volley_count if phase_two else volley_count
			var fill := Warning.progress(state_elapsed, volley_windup)
			for i in range(count):
				_draw_ray(_volley_angle(i, count), 200.0, 18.0, fill, VOLLEY_COLOR)
		State.NOVA, State.NOVA_GAP:
			var offset := _nova_wave_offset() if state == State.NOVA_GAP else 0.0
			var fill := Warning.progress(state_elapsed, nova_windup) if state == State.NOVA else 1.0
			for i in range(nova_count):
				_draw_ray(aim_angle + offset + TAU * float(i) / nova_count, 90.0, 14.0, fill, NOVA_COLOR)
			Warning.marker(self, Vector2.ZERO, 48.0, fill, Color(NOVA_COLOR, 0.7), Warning.RING)
		State.TELEPORT, State.HIDDEN:
			var fill := Warning.progress(state_elapsed, teleport_windup) if state == State.TELEPORT else 1.0
			Warning.marker(self, Vector2.ZERO, 36.0, fill, Color(TELEPORT_COLOR, 0.8), Warning.TARGET)
			if not marked_positions.is_empty():
				Warning.marker(self, to_local(marked_positions[0]), TELEPORT_RADIUS, fill,
					Color(TELEPORT_COLOR, 0.8), Warning.TARGET)
		State.PHASE_SHIFT:
			Warning.marker(self, Vector2.ZERO, 64.0, Warning.progress(state_elapsed, phase_shift_duration),
				Color(1.0, 0.32, 0.57, 0.8), Warning.RING)


func _draw_ray(angle: float, length: float, width: float, fill: float, color: Color) -> void:
	Warning.lane(self, Vector2.from_angle(angle) * 28.0, angle, length - 28.0, width, fill, Color(color, 0.82))
