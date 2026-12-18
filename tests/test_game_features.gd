extends SceneTree
## Godot --headless --path . --script res://tests/test_game_features.gd

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var settings = root.get_node("GameSettings")
	settings.save_path = "/tmp/test-game-preferences.cfg"
	settings.reset_bindings()
	settings.active_cam = true
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	stage.set_physics_process(false)
	var player = stage.get_node("Player")
	player.set_physics_process(false)
	await physics_frame
	var menu = stage.get_node("PauseMenu")
	var map = stage.get_node("Instructions/Minimap")
	map.set_physics_process(false)
	map.update_discovery()
	assert(map.cells.size() == 216)
	assert(map.discovered.size() > 0 and map.discovered.size() < map.cells.size())
	for cell in map.discovered:
		assert(map.cells[cell].name == "Initial")
	var initial_discovered: int = map.discovered.size()
	var shot = load("res://scenes/projectile.tscn").instantiate()
	shot.position = Vector2(480, 350)
	stage.add_child(shot)
	menu.set_open(true)
	assert(paused and menu.resume_button.has_focus())
	var before: Vector2 = shot.position
	await physics_frame
	await physics_frame
	assert(shot.position == before)
	menu.options_button.pressed.emit()
	assert(menu.options_page.visible and not menu.pause_page.visible)
	menu.back_button.pressed.emit()
	assert(menu.pause_page.visible)
	menu.resume_button.pressed.emit()
	assert(not paused)
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	menu._input(escape)
	assert(paused)
	menu.show_options()
	menu._input(escape)
	assert(paused and menu.pause_page.visible)
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	start.pressed = true
	menu._input(start)
	assert(not paused)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_I
	settings.set_binding(&"aim_up", "keyboard", 1, event)
	assert(InputMap.event_is_action(event, "aim_up"))
	settings.set_binding(&"move_up", "keyboard", 1, event)
	assert(InputMap.event_is_action(event, "move_up"))
	assert(not InputMap.event_is_action(event, "aim_up"))
	var dpad := InputEventJoypadButton.new()
	dpad.button_index = JOY_BUTTON_DPAD_UP
	assert(InputMap.event_is_action(dpad, "move_up"))
	menu.set_open(true)
	menu.show_options()
	menu.begin_capture(&"aim_right", "keyboard", 1, menu.binding_buttons[0].button)
	menu.capture_delay = 0
	event = InputEventKey.new()
	event.physical_keycode = KEY_L
	event.pressed = true
	menu._input(event)
	assert(menu.capture_family.is_empty())
	assert(InputMap.event_is_action(event, "aim_right"))
	menu.begin_capture(&"aim_right", "controller", 1, menu.binding_buttons[0].button)
	menu.capture_delay = 0
	menu.capture_neutral = false
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	menu._input(stick)
	assert(not menu.capture_family.is_empty())
	menu.capture_neutral = true
	menu._input(stick)
	assert(menu.capture_family.is_empty())
	assert(InputMap.event_is_action(stick, "aim_right"))
	assert(not InputMap.event_is_action(stick, "move_right"))
	menu.set_open(false)
	settings.active_cam = false
	settings.set_volume(0, 0.4)
	settings.set_volume(1, 0.2)
	settings.set_volume(2, 0.0)
	settings.resolution = Vector2i(1280, 720)
	settings.window_mode = 2
	settings.save_preferences()
	settings.active_cam = true
	settings.resolution = Vector2i(960, 640)
	settings.window_mode = 0
	settings.bindings = settings.defaults.duplicate(true)
	settings.load_preferences()
	settings.apply_audio()
	assert(not settings.active_cam)
	assert(settings.resolution == Vector2i(1280, 720) and settings.window_mode == 2)
	assert(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.4))
	assert(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("SFX")), 0.0))
	assert(InputMap.event_is_action(event, "aim_right"))
	assert(InputMap.event_is_action(stick, "aim_right"))
	assert(not InputMap.event_is_action(stick, "move_right"), "Vínculo removido não deve reaparecer após carregar")
	settings.reset_bindings()
	player.position = Vector2(-1000, 320)
	stage.update_active_room()
	player.facing_direction = Vector2.RIGHT
	Input.action_press("aim_right")
	assert(stage.camera_target().is_equal_approx(Vector2(-1000, 320)))
	settings.active_cam = true
	assert(stage.camera_target().is_equal_approx(Vector2(-860, 320)))
	player.position = Vector2(-100, 320)
	assert(stage.camera_target().is_equal_approx(Vector2(-480, 320)))
	player.position = Vector2(1440, -100)
	stage.update_active_room()
	player.facing_direction = Vector2.UP
	assert(stage.camera_target().is_equal_approx(Vector2(1440, -240)))
	player.position = Vector2(480, 320)
	stage.update_active_room()
	assert(stage.camera_target().is_equal_approx(Vector2(480, 320)))
	Input.action_release("aim_right")
	player.position = Vector2(-1000, 320)
	stage.update_active_room()
	map.update_discovery()
	assert(map.discovered.size() > initial_discovered)
	var visited_cell := Vector2i(-7, 2)
	assert(map.discovered.has(visited_cell))
	for cell in map.discovered:
		assert(map.cells[cell].name != "Right" and map.cells[cell].name != "Large")
	player.position = Vector2(480, 320)
	stage.update_active_room()
	map.update_discovery()
	assert(map.discovered.has(visited_cell))
	settings.reset_bindings()
	print("PASS: pausa, navegação, remapeamento, conflitos, persistência, áudio, Active Cam e exploração do minimapa.")
	quit()
