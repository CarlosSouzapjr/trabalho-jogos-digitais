extends Node2D
## Instruções no mundo: acompanham a sala, não a câmera.
const PROMPT = preload("res://scripts/input_prompt.gd")

@onready var input_prompts: Node = get_node("/root/InputPrompts")
@onready var game_settings: Node = get_node("/root/GameSettings")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	modulate = Color(0.85, 0.83, 0.73, 0.8)
	var box := VBoxContainer.new()
	box.position = Vector2(-240, -56)
	box.size.x = 480
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var actions := [
		["Mover", [&"move_up", &"move_left", &"move_down", &"move_right"]],
		["Mirar / atacar", [&"aim_up", &"aim_left", &"aim_down", &"aim_right"]],
		["Coletar", [&"interact"]], ["Mapa", [&"map"]], ["Pausar", [&"pause"]],
	]
	for entry in actions:
		var row := HBoxContainer.new()
		box.add_child(row)
		var label := Label.new()
		label.text = entry[0]
		label.custom_minimum_size.x = 160
		label.add_theme_font_size_override("font_size", 20)
		row.add_child(label)
		for action in entry[1]:
			var prompt := PROMPT.new()
			prompt.action = action
			row.add_child(prompt)
	input_prompts.device_changed.connect(update_icons)
	game_settings.settings_changed.connect(update_icons)
	update_icons()

func update_icons() -> void:
	for row in get_child(0).get_children():
		var shown := {}
		for prompt in row.get_children():
			if not prompt is PROMPT:
				continue
			var event: InputEvent = input_prompts.binding(prompt.action)
			var key := str(prompt.action)
			if event is InputEventJoypadMotion and event.axis < 4:
				key = "stick_left" if event.axis < 2 else "stick_right"
			prompt.visible = not shown.has(key)
			shown[key] = true
