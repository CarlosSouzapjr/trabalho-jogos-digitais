extends RefCounted


static func ensure(actor: Node2D, hitbox: CollisionShape2D) -> void:
	if actor.has_node("Shadow") or actor.has_node("Visual/Shadow"):
		return
	var circle := hitbox.shape as CircleShape2D if hitbox != null else null
	var radius := circle.radius if circle != null else 16.0
	var shadow := Polygon2D.new()
	shadow.name = "Shadow"
	shadow.position = Vector2(0.0, radius * 0.65)
	shadow.color = Color(0.025, 0.035, 0.05, 0.62)
	shadow.antialiased = true
	var points := PackedVector2Array()
	for i in range(20):
		points.append(Vector2.from_angle(i * TAU / 20.0) * Vector2(1.12, 0.42) * radius)
	shadow.polygon = points
	actor.add_child(shadow)
	actor.move_child(shadow, 0)
