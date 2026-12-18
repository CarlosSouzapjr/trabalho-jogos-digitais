extends Control
## Cada coração contém duas unidades: cheio, metade esquerda ou vazio.

const HEART_SPACING := 32.0
const HEARTS: Array[Texture2D] = [
	preload("res://assets/ui/elements/icon_heart_empty.png"),
	preload("res://assets/ui/elements/icon_heart_half.png"),
	preload("res://assets/ui/elements/icon_heart_full.png"),
]

@export var player_path: NodePath = NodePath("../../Player")

var current_health: int = 0
var max_health: int = 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		var units := clampi(current_health - i * 2, 0, 2)
		draw_texture_rect(HEARTS[units], Rect2(8 + i * HEART_SPACING, 5, 28, 28), false)


func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.02, 0.03, 0.8)
	style.set_corner_radius_all(4)
	return style
