extends CharacterBody2D
## Projétil provisório: desaparece ao atingir o cenário ou esgotar a duração.

@export var speed: float = 480.0
@export var lifetime: float = 2.0

var direction: Vector2 = Vector2.DOWN


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, Color(1.0, 0.85, 0.25))


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if move_and_collide(direction * speed * delta):
		queue_free()
