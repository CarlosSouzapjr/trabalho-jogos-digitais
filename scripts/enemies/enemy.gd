extends CharacterBody2D
class_name Enemy

signal died(enemy: Enemy)

@export var max_health: int = 3
@export var speed: float = 100.0
@export var contact_damage: int = 1
@export var knockback_duration: float = 0.2
@export var knockback_speed: float = 300.0

var current_health: float
var _knockback_direction: Vector2 = Vector2.ZERO
var _knockback_elapsed: float = 0.0
var _knockback_active: bool = false


func _ready() -> void:
	current_health = max_health


func take_damage(amount: float) -> void:
	if amount <= 0 or is_queued_for_deletion():
		return

	current_health -= amount
	if current_health <= 0:
		die()
	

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

	died.emit(self)
	queue_free()
