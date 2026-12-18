extends Enemy
class_name Minotaur

const Warning := preload("res://scripts/enemies/boss_warning.gd")

enum State {
	IDLE,
	CHASE,
	CLEAVE_WINDUP,
	CLEAVE,
	CHARGE_WINDUP,
	CHARGE,
	STUN,
	RECOVERY,
	ENRAGE,
	DEAD,
	DOUBLE_DASH_WINDUP,
	DOUBLE_DASH_RECOIL,
}

const BODY_COLOR := Color(0.48, 0.24, 0.16, 1.0)
const ENRAGED_COLOR := Color(0.68, 0.12, 0.08, 1.0)

@export var target: Node2D
## Overrides the inherited Enemy speed for Minotaur instances.
@export_range(0.0, 500.0, 1.0, "or_greater", "suffix:px/s") var chase_speed: float = 110.0
@export_range(1.0, 100.0, 1.0) var cleave_range: float = 65.0
@export_range(0.0, 360.0, 1.0) var cleave_arc_degrees: float = 110.0
@export var cleave_damage: int = 2
@export var cleave_windup: float = 0.55
@export var cleave_active_duration: float = 0.24
@export var attack_recovery: float = 0.55
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var charge_cooldown: float = 4.5
@export_range(0.0, 100.0, 1.0, "or_greater", "suffix:px") var charge_wall_clearance: float = 16.0
@export_range(0.0, 100.0, 1.0, "or_greater", "suffix:px") var charge_recoil_distance: float = 35.0
@export_range(0.05, 2.0, 0.05, "or_greater", "suffix:s") var charge_recoil_duration: float = 0.25
@export var charge_windup: float = 0.8
@export var charge_speed: float = 450.0
@export var charge_damage: int = 2
@export var charge_telegraph_length: float = 620.0
@export var charge_safety_timeout: float = 8.0
@export var charge_safety_distance: float = 3000.0
@export_range(0.0, 1.0, 0.01) var double_dash_chance: float = 0.8
@export_range(0.05, 2.0, 0.05, "or_greater", "suffix:s") var double_dash_first_duration: float = 0.5
@export_range(0.05, 2.0, 0.05, "or_greater", "suffix:s") var double_dash_windup: float = 0.4
@export var stun_duration: float = 1.5
@export_range(0.1, 0.9, 0.01) var enrage_health_fraction: float = 0.5
@export var enrage_duration: float = 0.8
@export var enrage_move_multiplier: float = 1.2
@export var enrage_charge_multiplier: float = 1.25
@export_range(0.1, 1.0, 0.01) var enrage_windup_multiplier: float = 0.8

@onready var body_visual: Polygon2D = $Visual/Body
@onready var left_horn: Polygon2D = $Visual/LeftHorn
@onready var right_horn: Polygon2D = $Visual/RightHorn
@onready var boss_hud: CanvasLayer = $BossHUD
@onready var health_bar: ProgressBar = $BossHUD/HealthBar

var current_state: State = State.IDLE
var state_elapsed: float = 0.0
var attack_direction: Vector2 = Vector2.RIGHT
var attack_hit_frame: int = -1
var cleave_hit_player: bool = false
var charge_hit_player: bool = false
var enrage_triggered: bool = false
var enrage_pending: bool = false
var combat_active: bool = true
var charge_cooldown_remaining: float = 0.0
var charge_recovery_pending: bool = false
var charge_recoil_normal: Vector2 = Vector2.ZERO
var double_dash_pending: bool = false
var charge_elapsed: float = 0.0
var charge_distance: float = 0.0
var charge_warning_length: float
var charge_exception_self_ids: Array[int] = []
var charge_exception_other_ids: Array[int] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	charge_warning_length = charge_telegraph_length
	speed = chase_speed
	super._ready()
	_update_health_bar()
	_update_visuals()
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if not combat_active or current_state == State.DEAD:
		return

	charge_cooldown_remaining = maxf(0.0, charge_cooldown_remaining - delta)
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D

	if enrage_pending and current_state not in [
		State.CHARGE_WINDUP, State.CHARGE, State.DOUBLE_DASH_WINDUP, State.DOUBLE_DASH_RECOIL,
		State.CLEAVE_WINDUP, State.CLEAVE, State.STUN
	]:
		_begin_enrage()

	match current_state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.CLEAVE_WINDUP:
			_process_cleave_windup(delta)
		State.CLEAVE:
			_process_cleave(delta)
		State.CHARGE_WINDUP, State.DOUBLE_DASH_WINDUP:
			_process_charge_windup(delta)
		State.CHARGE:
			_process_charge(delta)
		State.DOUBLE_DASH_RECOIL:
			_process_double_dash_recoil(delta)
		State.STUN:
			_process_stun(delta)
		State.RECOVERY:
			_process_recovery(delta)
		State.ENRAGE:
			_process_enrage(delta)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_state == State.DEAD:
		return

	super.take_damage(amount)
	_update_health_bar()
	if current_state == State.DEAD or is_queued_for_deletion():
		return

	if not enrage_triggered and current_health <= max_health * enrage_health_fraction:
		enrage_triggered = true
		enrage_pending = true
		if current_state not in [
			State.CHARGE_WINDUP, State.CHARGE, State.DOUBLE_DASH_WINDUP, State.DOUBLE_DASH_RECOIL,
			State.CLEAVE_WINDUP, State.CLEAVE, State.STUN
		]:
			_begin_enrage()


func die() -> void:
	if current_state == State.DEAD:
		return

	current_state = State.DEAD
	state_elapsed = 0.0
	velocity = Vector2.ZERO
	_restore_charge_exceptions()
	boss_hud.hide()
	super.die()


func apply_knockback(_direction: Vector2, _source: Node2D = null) -> void:
	pass


func can_deal_contact_damage() -> bool:
	return (
		combat_active
		and current_state != State.CHARGE
		and attack_hit_frame != Engine.get_physics_frames()
		and super.can_deal_contact_damage()
	)


func set_combat_active(active: bool) -> void:
	combat_active = active
	set_physics_process(active)
	boss_hud.visible = active and current_state != State.DEAD
	if not active:
		velocity = Vector2.ZERO
		_restore_charge_exceptions()


func _exit_tree() -> void:
	_restore_charge_exceptions()


func _process_idle(delta: float) -> void:
	state_elapsed += delta
	move_with_knockback(Vector2.ZERO, delta)
	if state_elapsed >= 0.3:
		_set_state(State.CHASE)


func _process_chase(delta: float) -> void:
	if not is_instance_valid(target):
		move_with_knockback(Vector2.ZERO, delta)
		return

	var to_target := target.global_position - global_position
	if to_target.length() <= cleave_range:
		_begin_cleave_windup()
		move_with_knockback(Vector2.ZERO, delta)
		return
	var direction := to_target.normalized()
	if charge_cooldown_remaining <= 0.0 and not _has_adjacent_wall(direction):
		double_dash_pending = enrage_triggered and randf() < double_dash_chance
		_begin_charge_windup()
		move_with_knockback(Vector2.ZERO, delta)
		return

	if direction.is_zero_approx():
		move_with_knockback(Vector2.ZERO, delta)
		return
	var speed_multiplier := enrage_move_multiplier if enrage_triggered else 1.0
	move_with_knockback(navigation.movement(self, target.global_position, speed * speed_multiplier, delta), delta)


func _process_cleave_windup(delta: float) -> void:
	state_elapsed += delta
	queue_redraw()
	move_with_knockback(Vector2.ZERO, delta)
	if state_elapsed >= cleave_windup * _windup_multiplier():
		cleave_hit_player = false
		_set_state(State.CLEAVE)


func _process_cleave(delta: float) -> void:
	state_elapsed += delta
	move_with_knockback(Vector2.ZERO, delta)
	if state_elapsed <= cleave_active_duration:
		_try_cleave_hit()
	else:
		_set_state(State.RECOVERY)


func _process_charge_windup(delta: float) -> void:
	state_elapsed += delta
	move_with_knockback(Vector2.ZERO, delta)
	var body_shape: CollisionShape2D = $CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = body_shape.global_transform
	query.collision_mask = 5 # Paredes e obstáculos, sem bloquear a prévia no jogador.
	if target is CollisionObject2D:
		query.exclude = [(target as CollisionObject2D).get_rid()]
	var max_length := charge_telegraph_length
	if double_dash_pending:
		var multiplier := enrage_charge_multiplier if enrage_triggered else 1.0
		max_length = minf(max_length, double_dash_first_duration * charge_speed * multiplier)
	query.motion = attack_direction * max_length
	var clearance := get_world_2d().direct_space_state.cast_motion(query)
	charge_warning_length = max_length * clearance[0] if not clearance.is_empty() else max_length
	queue_redraw()
	var duration := double_dash_windup if current_state == State.DOUBLE_DASH_WINDUP else charge_windup * _windup_multiplier()
	if state_elapsed >= duration:
		_begin_charge()


func _process_charge(delta: float) -> void:
	charge_elapsed += delta
	var start_position := global_position
	var speed_multiplier := enrage_charge_multiplier if enrage_triggered else 1.0
	move_with_knockback(attack_direction * charge_speed * speed_multiplier, delta)
	charge_distance += start_position.distance_to(global_position)
	_try_charge_hit(start_position, global_position)

	if get_slide_collision_count() > 0:
		_end_charge(get_slide_collision(0).get_normal())
	elif charge_elapsed >= charge_safety_timeout or charge_distance >= charge_safety_distance:
		push_warning("Minotaur charge safety limit reached without a blocking surface.")
		_end_charge()
	elif double_dash_pending and charge_elapsed >= double_dash_first_duration:
		_end_charge()


func _process_double_dash_recoil(delta: float) -> void:
	_move_charge_recoil(delta)
	if state_elapsed >= charge_recoil_duration:
		_begin_second_dash_windup()


func _move_charge_recoil(delta: float) -> void:
	var recoil_motion := Vector2.ZERO
	if state_elapsed < charge_recoil_duration:
		var from_progress := state_elapsed / charge_recoil_duration
		var to_progress := minf((state_elapsed + delta) / charge_recoil_duration, 1.0)
		# Distance covered this frame by a quadratic ease-out.
		var step := (to_progress - from_progress) * (2.0 - from_progress - to_progress)
		recoil_motion = charge_recoil_normal * charge_recoil_distance * step
	state_elapsed += delta
	move_with_knockback(recoil_motion / delta, delta)


func _process_stun(delta: float) -> void:
	_move_charge_recoil(delta)
	if state_elapsed >= maxf(stun_duration, charge_recoil_duration):
		velocity = Vector2.ZERO
		if enrage_pending:
			_begin_enrage()
		else:
			_set_state(State.RECOVERY)


func _process_recovery(delta: float) -> void:
	state_elapsed += delta
	move_with_knockback(Vector2.ZERO, delta)
	if state_elapsed >= attack_recovery:
		if charge_recovery_pending:
			charge_recovery_pending = false
			charge_cooldown_remaining = charge_cooldown
		if enrage_pending:
			_begin_enrage()
		else:
			_set_state(State.CHASE)


func _process_enrage(delta: float) -> void:
	state_elapsed += delta
	move_with_knockback(Vector2.ZERO, delta)
	if state_elapsed >= enrage_duration:
		_set_state(State.RECOVERY if charge_recovery_pending else State.CHASE)


func _begin_cleave_windup() -> void:
	_lock_attack_direction()
	_set_state(State.CLEAVE_WINDUP)


func _begin_charge_windup() -> void:
	_lock_attack_direction()
	_set_state(State.CHARGE_WINDUP)


func _begin_second_dash_windup() -> void:
	velocity = Vector2.ZERO
	_lock_attack_direction()
	_set_state(State.DOUBLE_DASH_WINDUP)


func _begin_charge() -> void:
	_add_charge_collision_exceptions()
	if test_move(global_transform, attack_direction * charge_wall_clearance):
		_end_charge()
		return

	charge_elapsed = 0.0
	charge_distance = 0.0
	charge_hit_player = false
	_set_state(State.CHARGE)


func _end_charge(surface_normal: Vector2 = Vector2.ZERO) -> void:
	_restore_charge_exceptions()
	velocity = Vector2.ZERO
	charge_recoil_normal = surface_normal
	var hit_surface := not surface_normal.is_zero_approx()
	if double_dash_pending:
		double_dash_pending = false
		if hit_surface:
			_set_state(State.DOUBLE_DASH_RECOIL)
		else:
			_begin_second_dash_windup()
		return

	charge_recovery_pending = true
	if hit_surface:
		_set_state(State.STUN)
	else:
		_set_state(State.RECOVERY)


func _has_adjacent_wall(direction: Vector2) -> bool:
	var collision := KinematicCollision2D.new()
	if not test_move(global_transform, direction * charge_wall_clearance, collision):
		return false
	var collider := collision.get_collider() as StaticBody2D
	return collider != null and not collider.is_in_group("enemy_projectile_hitboxes")


func _begin_enrage() -> void:
	enrage_pending = false
	_set_state(State.ENRAGE)


func _lock_attack_direction() -> void:
	if is_instance_valid(target):
		attack_direction = global_position.direction_to(target.global_position)
	if attack_direction.is_zero_approx():
		attack_direction = Vector2.RIGHT


func _windup_multiplier() -> float:
	return enrage_windup_multiplier if enrage_triggered else 1.0


func _try_cleave_hit() -> void:
	if cleave_hit_player or not is_instance_valid(target):
		return
	if not target.has_method("receive_enemy_hit"):
		return

	var offset := target.global_position - global_position
	var distance := offset.length()
	if distance > cleave_range + _collision_radius(target):
		return
	if distance > 0.0:
		var half_arc := deg_to_rad(cleave_arc_degrees * 0.5)
		if attack_direction.dot(offset / distance) < cos(half_arc):
			return

	cleave_hit_player = true
	attack_hit_frame = Engine.get_physics_frames()
	target.receive_enemy_hit(cleave_damage, true)


func _try_charge_hit(start_position: Vector2, end_position: Vector2) -> void:
	if charge_hit_player or not is_instance_valid(target):
		return
	if not target.has_method("receive_enemy_hit"):
		return

	var motion := end_position - start_position
	var closest_point := start_position
	if motion.length_squared() > 0.0:
		var progress := clampf((target.global_position - start_position).dot(motion) / motion.length_squared(), 0.0, 1.0)
		closest_point = start_position + motion * progress
	var hit_distance := _collision_radius(self) + _collision_radius(target)
	if closest_point.distance_to(target.global_position) <= hit_distance:
		charge_hit_player = true
		attack_hit_frame = Engine.get_physics_frames()
		target.receive_enemy_hit(charge_damage, true)


func _collision_radius(body: Node) -> float:
	var shape_node := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape is CircleShape2D:
		return (shape_node.shape as CircleShape2D).radius
	return 0.0


func _add_charge_collision_exceptions() -> void:
	if is_instance_valid(target):
		_add_charge_exception(target as PhysicsBody2D)

	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as PhysicsBody2D
		if enemy != null and enemy != self:
			_add_charge_exception(enemy)

	for node in get_tree().get_nodes_in_group("enemy_projectile_hitboxes"):
		_add_charge_exception(node as PhysicsBody2D)


func _add_charge_exception(other: PhysicsBody2D) -> void:
	if not is_instance_valid(other) or other == self:
		return

	var instance_id := other.get_instance_id()
	if not Enemy.has_body_exception(self, other):
		Enemy.add_body_exception(self, other)
		_add_instance_id(charge_exception_self_ids, instance_id)
	if not Enemy.has_body_exception(other, self):
		Enemy.add_body_exception(other, self)
		_add_instance_id(charge_exception_other_ids, instance_id)


func _restore_charge_exceptions() -> void:
	for index in range(charge_exception_self_ids.size() - 1, -1, -1):
		var instance_id := charge_exception_self_ids[index]
		var other := _physics_body_from_id(instance_id)
		if other != null:
			Enemy.remove_body_exception(self, other)
		charge_exception_self_ids.remove_at(index)

	for index in range(charge_exception_other_ids.size() - 1, -1, -1):
		var instance_id := charge_exception_other_ids[index]
		var other := _physics_body_from_id(instance_id)
		if other != null:
			Enemy.remove_body_exception(other, self)
		charge_exception_other_ids.remove_at(index)


func _physics_body_from_id(instance_id: int) -> PhysicsBody2D:
	var instance: Variant = instance_from_id(instance_id)
	if not is_instance_valid(instance):
		return null
	return instance as PhysicsBody2D


func _add_instance_id(ids: Array[int], instance_id: int) -> void:
	if not ids.has(instance_id):
		ids.append(instance_id)


func _set_state(new_state: State) -> void:
	current_state = new_state
	state_elapsed = 0.0
	_update_visuals()
	queue_redraw()


func _update_health_bar() -> void:
	if not is_instance_valid(health_bar):
		return
	health_bar.max_value = max_health
	health_bar.value = current_health


func _update_visuals() -> void:
	if not is_instance_valid(body_visual):
		return

	var base_color := ENRAGED_COLOR if enrage_triggered else BODY_COLOR
	match current_state:
		State.CLEAVE_WINDUP, State.CHARGE_WINDUP, State.DOUBLE_DASH_WINDUP:
			body_visual.color = Color(1.0, 0.72, 0.12, 1.0)
		State.CLEAVE, State.CHARGE:
			body_visual.color = Color(0.9, 0.12, 0.08, 1.0) if enrage_triggered else Color(0.72, 0.19, 0.12, 1.0)
		State.STUN:
			body_visual.color = Color(0.45, 0.78, 0.88, 1.0)
		State.ENRAGE:
			body_visual.color = Color(1.0, 0.28, 0.04, 1.0)
		State.DEAD:
			body_visual.color = Color(0.18, 0.16, 0.16, 1.0)
		_:
			body_visual.color = base_color

	left_horn.color = Color(0.95, 0.72, 0.34, 1.0)
	right_horn.color = left_horn.color


func _draw() -> void:
	if current_state in [State.CLEAVE_WINDUP, State.CLEAVE]:
		var windup := current_state == State.CLEAVE_WINDUP
		var fill := Warning.progress(state_elapsed, cleave_windup * _windup_multiplier()) if windup else 1.0
		var tint := Color(1.0, 0.74, 0.24, 0.78) if windup else Color(1.0, 0.30, 0.18, 0.88)
		Warning.cone(self, attack_direction.angle(), deg_to_rad(cleave_arc_degrees * 0.5), cleave_range, fill, tint)
	elif current_state in [State.CHARGE_WINDUP, State.DOUBLE_DASH_WINDUP]:
		var duration := double_dash_windup if current_state == State.DOUBLE_DASH_WINDUP else charge_windup * _windup_multiplier()
		Warning.lane(self, Vector2.ZERO, attack_direction.angle(), charge_warning_length, 52.0,
			Warning.progress(state_elapsed, duration), Color(1.0, 0.72, 0.20, 0.82))
	elif current_state == State.ENRAGE:
		Warning.marker(self, Vector2.ZERO, 42.0, 1.0, Color(1.0, 0.24, 0.12, 0.78), Warning.RING)
