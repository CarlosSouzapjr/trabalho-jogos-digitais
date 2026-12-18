extends CharacterBody2D
## Movimentação vista de cima, com resposta imediata e sem gravidade.

signal health_changed(current: int, maximum: int)

@export var move_speed: float = 240.0
@export var shot_interval: float = 0.25
## Vida em meios corações: 6 unidades equivalem a 3 corações completos.
@export_range(1, 40, 1) var max_health: int = 6

const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")

var facing_direction: Vector2 = Vector2.DOWN
var shot_cooldown: float = 0.0
var current_health: int = 6

@onready var aim_indicator: Node2D = $AimIndicator


func _ready() -> void:
	current_health = max_health
	aim_indicator.rotation = facing_direction.angle()
	health_changed.emit(current_health, max_health)


func take_damage(amount: int = 1) -> void:
	if amount <= 0:
		return
	set_health(current_health - amount)


func heal(amount: int = 1) -> void:
	if amount <= 0:
		return
	set_health(current_health + amount)


func set_health(value: int) -> void:
	var new_health := clampi(value, 0, max_health)
	if new_health == current_health:
		return
	current_health = new_health
	health_changed.emit(current_health, max_health)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aim_direction := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if not aim_direction.is_zero_approx():
		# Setores de 45 graus dão ao analógico as mesmas oito direções do teclado.
		var aim_angle := snappedf(aim_direction.angle(), PI / 4.0)
		facing_direction = Vector2.from_angle(aim_angle)
		aim_indicator.rotation = facing_direction.angle()
	velocity = direction * move_speed
	move_and_slide()
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	if not aim_direction.is_zero_approx() and shot_cooldown <= 0.0:
		shoot()
		shot_cooldown = shot_interval


func shoot() -> void:
	var projectile = PROJECTILE_SCENE.instantiate()
	projectile.direction = facing_direction
	projectile.add_collision_exception_with(self)
	get_parent().add_child(projectile)
	projectile.global_position = global_position
