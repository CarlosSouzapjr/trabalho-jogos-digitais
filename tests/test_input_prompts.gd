extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var prompts = root.get_node("InputPrompts")
	var settings = root.get_node("GameSettings")
	var stage = load("res://scenes/generated_floor.tscn").instantiate()
	stage.floor_seed = 42
	root.add_child(stage)
	await process_frame
	assert(not stage.get_node("Instructions/Title").visible)
	assert(not stage.get_node("Instructions/Controls").visible)
	assert(stage.rooms.get_child(0).has_node("FloorTutorial"))
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	prompts._input(key)
	assert(prompts.family == "keyboard")
	var joy := InputEventJoypadButton.new()
	joy.button_index = JOY_BUTTON_A
	joy.pressed = true
	joy.device = 3
	prompts._input(joy)
	assert(prompts.family == "controller" and prompts.controller_device == 3)
	var noise := InputEventJoypadMotion.new()
	noise.axis_value = 0.1
	noise.device = 2
	prompts._input(noise)
	assert(prompts.controller_device == 3)
	prompts._input(key)
	assert(prompts.family == "keyboard")
	var original: Array = settings.bindings[&"interact"].keyboard.duplicate()
	var remapped := InputEventKey.new()
	remapped.physical_keycode = KEY_F
	settings.bindings[&"interact"].keyboard = [null, remapped]
	settings.settings_changed.emit()
	assert(prompts.visual(&"interact").caption == "F", "Usa o secundário quando o primário está vazio")
	var pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = load("res://assets/items/damage_up.tres")
	stage.add_child(pickup)
	pickup.global_position = stage.player.global_position + Vector2(30, 0)
	await process_frame
	await process_frame
	assert(stage.player.pickup_prompt.visible)
	assert(stage.player.pickup_prompt.visual.caption == "F")
	assert(not stage.get_node("Instructions/Equipment").text.contains("Coletar"))
	pickup.queue_free()
	await process_frame
	await process_frame
	assert(not stage.player.pickup_prompt.visible)
	var hud = stage.get_node("Instructions/Equipment")
	assert(hud.position.y + hud.size.y <= hud.get_viewport_rect().size.y)
	assert(hud.position.y > hud.get_viewport_rect().size.y * 0.5)
	settings.bindings[&"interact"].keyboard = original
	settings.settings_changed.emit()
	print("PASS: tutorial no chão, títulos ocultos, dispositivo recente, drift, remapeamento secundário, indicador de coleta e HUD inferior.")
	quit()
