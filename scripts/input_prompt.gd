extends Control
## Ícone com ciclo de pressão, reutilizado no chão e acima do jogador.
@export var action: StringName = &"interact"
@export var animated := false
const FONT = preload("res://assets/ui/hearthmark/font/hearthmark5x7.ttf")
var elapsed := 0.0
var visual: Dictionary

@onready var input_prompts: Node = get_node("/root/InputPrompts")
@onready var game_settings: Node = get_node("/root/GameSettings")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(64, 36)
	input_prompts.device_changed.connect(refresh)
	game_settings.settings_changed.connect(refresh)
	refresh()

func refresh() -> void:
	visual = input_prompts.visual(action, int(elapsed * 6.0) if animated else 0)
	queue_redraw()

func _process(delta: float) -> void:
	if animated and is_visible_in_tree():
		elapsed += delta
		refresh()

func _draw() -> void:
	if visual.is_empty(): return
	var pressed := animated and int(elapsed * 6.0) % 4 in [1, 2]
	var base_width: float = visual.texture.region.size.x * 2.0
	var width := maxf(base_width, FONT.get_string_size(visual.caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14)
	var rect := Rect2((size.x - width) / 2, 2 if pressed else 0, width, 32)
	draw_texture_rect(visual.texture, rect, false)
	if not visual.caption.is_empty():
		draw_string(FONT, rect.position + Vector2(0, 21), visual.caption, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 10, Color.WHITE)
