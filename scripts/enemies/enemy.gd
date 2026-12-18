extends CharacterBody2D
class_name Enemy

signal died(enemy: Enemy)

const CONTACT_SCRIPT := preload("res://scripts/enemies/contact_damage.gd")
const ActorShadow := preload("res://scripts/actor_shadow.gd")

@export var max_health: int = 3
@export var speed: float = 100.0
@export var contact_damage: int = 1
@export var knockback_duration: float = 0.2
@export var knockback_speed: float = 300.0

@export_group("Navegação")
@export var navigation_region: EnemyNavigationRegion
@export_range(0.05, 2.0, 0.05) var navigation_repath_interval := 0.3
@export_range(0.2, 3.0, 0.05) var navigation_stuck_time := 0.65
@export_range(0.0, 20.0, 0.5) var navigation_clearance_margin := 2.0
@export_range(0.0, 64.0, 1.0) var navigation_separation := 20.0

@onready var movement_hitbox := get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var visual_sprite := find_child("DungeonSprite", true, false)

var navigation := EnemyRoute.new()
var current_health: float
var _knockback_direction: Vector2 = Vector2.ZERO
var _knockback_elapsed: float = 0.0
var _knockback_active: bool = false


func _ready() -> void:
	current_health = max_health
	ActorShadow.ensure(self, movement_hitbox)
	if is_instance_valid(navigation_region):
		navigation_map(is_in_group("flying_enemies"))
	var sensor := get_node_or_null("ContactSensor") as Area2D
	if sensor == null:
		sensor = Area2D.new()
		sensor.name = "ContactSensor"
		var body_shape := get_node("CollisionShape2D") as CollisionShape2D
		var contact_shape := CollisionShape2D.new()
		contact_shape.shape = body_shape.shape.duplicate()
		contact_shape.position = body_shape.position
		if contact_shape.shape is CircleShape2D:
			contact_shape.shape.radius += 1.0
		sensor.add_child(contact_shape)
		add_child(sensor)
	sensor.collision_layer = 0
	sensor.collision_mask = 1
	sensor.set_script(CONTACT_SCRIPT)
	sensor.set_physics_process(true)


func can_deal_contact_damage() -> bool:
	return not is_queued_for_deletion() and current_health > 0.0


func navigation_clearance() -> float:
	var hitbox := movement_hitbox
	if hitbox == null or hitbox.shape == null:
		return navigation_clearance_margin
	var scale_factor := hitbox.global_scale.abs()
	if hitbox.shape is CircleShape2D:
		return (hitbox.shape as CircleShape2D).radius * maxf(scale_factor.x, scale_factor.y) + navigation_clearance_margin
	return (hitbox.shape.get_rect().size * scale_factor).length() * 0.5 + navigation_clearance_margin


func navigation_map(airborne: bool = false) -> RID:
	if not is_instance_valid(navigation_region):
		return RID()
	return navigation_region.map_for(navigation_clearance(), airborne)


func take_damage(amount: float) -> void:
	if amount <= 0 or is_queued_for_deletion():
		return

	current_health -= amount
	if current_health <= 0:
		die()
	elif visual_sprite != null:
		visual_sprite.play_once("hurt", Vector2.ZERO, 0.26)
	

static func has_body_exception(body: PhysicsBody2D, other: PhysicsBody2D) -> bool:
	if not is_instance_valid(body) or not is_instance_valid(other):
		return false
	# Consultar get_collision_exceptions() converte toda a lista em Nodes,
	# inclusive referências físicas de corpos já destruídos naquele frame.
	# Registramos IDs, sem manter referências aos objetos removidos.
	var ids: Dictionary = body.get_meta("managed_collision_exceptions", {})
	for id in ids.keys():
		if not is_instance_id_valid(id):
			ids.erase(id)
	return ids.has(other.get_instance_id())


static func add_body_exception(body: PhysicsBody2D, other: PhysicsBody2D) -> void:
	if not is_instance_valid(body) or not is_instance_valid(other):
		return
	var ids: Dictionary = body.get_meta("managed_collision_exceptions", {})
	if not ids.has(other.get_instance_id()):
		body.add_collision_exception_with(other)
		ids[other.get_instance_id()] = true
		body.set_meta("managed_collision_exceptions", ids)


static func remove_body_exception(body: PhysicsBody2D, other: PhysicsBody2D) -> void:
	if not is_instance_valid(body) or not is_instance_valid(other):
		return
	body.remove_collision_exception_with(other)
	var ids: Dictionary = body.get_meta("managed_collision_exceptions", {})
	ids.erase(other.get_instance_id())


func apply_knockback(direction: Vector2, source: Node2D = null) -> void:
	var source_enemy := source as Enemy
	if is_in_group("flying_enemies") and source_enemy != null and not source_enemy.is_in_group("flying_enemies"):
		return
	if direction.is_zero_approx() or knockback_duration <= 0.0 or knockback_speed <= 0.0:
		return

	_knockback_direction = direction.normalized()
	_knockback_elapsed = 0.0
	_knockback_active = true


func move_with_knockback(normal_velocity: Vector2, delta: float) -> void:
	if _knockback_active and knockback_duration > 0.0 and delta > 0.0:
		var remaining_time := maxf(0.0, knockback_duration - _knockback_elapsed)
		var frame_time := minf(delta, remaining_time)
		if frame_time > 0.0:
			var speed_ratio := 1.0 - ((_knockback_elapsed + frame_time * 0.5) / knockback_duration)
			velocity = _knockback_direction * knockback_speed * maxf(0.0, speed_ratio) * (frame_time / delta)
			_knockback_elapsed += frame_time
			if _knockback_elapsed >= knockback_duration:
				_knockback_active = false
		else:
			_knockback_active = false
			velocity = normal_velocity
	else:
		_knockback_active = false
		velocity = normal_velocity

	move_and_slide()


func die() -> void:
	if is_queued_for_deletion():
		return

	if visual_sprite != null:
		var parent := get_parent() as Node2D
		if parent != null and parent.is_in_group("encounter_contents"):
			parent = parent.get_parent() as Node2D
		if parent != null:
			visual_sprite.spawn_death_visual(parent)
	died.emit(self)
	queue_free()
