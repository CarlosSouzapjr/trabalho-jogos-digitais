extends Area2D
## Piso de teste identificado: meio coração a cada segundo de contato.

var cooldown: float = 0.0

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if cooldown > 0.0:
		return
	for body in get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(1, body.global_position - global_position)
			cooldown = 1.0

func _draw() -> void:
	draw_rect(Rect2(-32,-32,64,64), Color(0.65,0.15,0.2,0.8))
	for x in [-22,0,22]:
		draw_colored_polygon(PackedVector2Array([Vector2(x-8,12),Vector2(x,-12),Vector2(x+8,12)]),Color(1,0.65,0.65))
