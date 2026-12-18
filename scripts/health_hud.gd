extends Control
## Cada coração contém duas unidades: cheio, metade esquerda ou vazio.

const HEART_SPACING := 32.0

@export var player_path: NodePath = NodePath("../../Player")

var current_health: int = 0
var max_health: int = 0
var heart_points := PackedVector2Array([
	Vector2(12, 5), Vector2(8, 1), Vector2(3, 1), Vector2(0, 4), Vector2(0, 10),
	Vector2(12, 23), Vector2(24, 10), Vector2(24, 4), Vector2(21, 1), Vector2(16, 1),
])
var left_half_points := PackedVector2Array([
	Vector2(12, 5), Vector2(8, 1), Vector2(3, 1), Vector2(0, 4), Vector2(0, 10), Vector2(12, 23),
])


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var player := get_node(player_path)
	player.health_changed.connect(update_health)
	update_health(player.current_health, player.max_health)


func update_health(current: int, maximum: int) -> void:
	current_health = current
	max_health = maximum
	custom_minimum_size = Vector2(ceil(max_health / 2.0) * HEART_SPACING + 12, 40)
	queue_redraw()


func _draw() -> void:
	draw_style_box(panel_style(), Rect2(Vector2.ZERO, custom_minimum_size))
	for i in range(ceili(max_health / 2.0)):
		draw_set_transform(Vector2(8 + i * HEART_SPACING, 8))
		draw_colored_polygon(heart_points, Color(0.22, 0.12, 0.14))
		var units := clampi(current_health - i * 2, 0, 2)
		if units > 0:
			draw_colored_polygon(heart_points if units == 2 else left_half_points, Color(0.95, 0.19, 0.28))
		var outline := heart_points.duplicate()
		outline.append(heart_points[0])
		draw_polyline(outline, Color(0.07, 0.035, 0.05), 2.0)
	draw_set_transform(Vector2.ZERO)


func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.02, 0.03, 0.8)
	style.set_corner_radius_all(4)
	return style
