extends SceneTree
## Integração: entradas físicas passam pelo fluxo real da interface.

func _initialize() -> void:
	call_deferred("run_tests")

func pad(index: int, pressed: bool = true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 3
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(index: int) -> void:
	pad(index)
	await process_frame
	pad(index, false)
	await process_frame

func run_tests() -> void:
	var settings = root.get_node("GameSettings")
	settings.save_path = OS.get_temp_dir().path_join("menu-map-test-preferences.cfg")
	settings.reset_bindings()
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	var menu = stage.get_node("PauseMenu")
	var map = stage.get_node("Instructions/Minimap")
	await physics_frame
	await process_frame
	map.update_discovery()
	var initial: Node2D = stage.get_node("Rooms/Initial")
	var left: Node2D = stage.get_node("Rooms/Left")
	assert(map.discovered.size() == 4 and map.visited.size() == 1 and map.visited.has(initial))
	assert(map.room_tiles[initial] == Rect2(0, 0, 1, 1))
	assert(map.room_tiles[left] == Rect2(-2, 0, 2, 1))
	assert(map.room_tiles[stage.get_node("Rooms/Right")] == Rect2(1, -1, 1, 2))
	assert(map.room_tiles[stage.get_node("Rooms/Large")] == Rect2(0, 1, 2, 2))
	# Select alterna mapa, sem pausar e sem impedir o movimento.
	await tap(JOY_BUTTON_BACK)
	assert(map.expanded and not paused)
	assert(is_equal_approx(map.modulate.a, 0.5))
	assert(map.size.is_equal_approx(root.get_visible_rect().size))
	var before: Vector2 = player.position
	Input.action_press("move_right")
	for i in range(5): await physics_frame
	Input.action_release("move_right")
	assert(player.position.x > before.x)
	await tap(JOY_BUTTON_BACK)
	assert(not map.expanded and not paused)
	assert(map.size.is_equal_approx(Vector2(216,170)))
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	Input.flush_buffered_events()
	await process_frame
	assert(map.expanded and not paused)
	tab = tab.duplicate()
	tab.pressed = false
	Input.parse_input_event(tab)
	Input.flush_buffered_events()
	map.set_expanded(false)
	# Entradas reais de um controle com ID diferente de zero.
	await tap(JOY_BUTTON_START)
	assert(paused and menu.resume_button.has_focus())
	await tap(JOY_BUTTON_DPAD_DOWN)
	assert(menu.options_button.has_focus(), "D-pad deve mover o foco")
	await tap(JOY_BUTTON_A)
	assert(menu.options_page.visible, "A deve abrir as opções")
	assert(menu.options_tabs.get_tab_bar().has_focus())
	await tap(JOY_BUTTON_DPAD_DOWN)
	var focused = root.gui_get_focus_owner()
	assert(focused is CheckButton, "Aba deve permitir entrar nos campos")
	await tap(JOY_BUTTON_B)
	assert(menu.pause_page.visible and menu.resume_button.has_focus())
	await tap(JOY_BUTTON_A)
	assert(not paused)
	# Analógico esquerdo também navega, mantendo botões de jogo independentes.
	await tap(JOY_BUTTON_START)
	var axis := InputEventJoypadMotion.new()
	axis.device = 3
	axis.axis = JOY_AXIS_LEFT_Y
	axis.axis_value = 1.0
	Input.parse_input_event(axis)
	Input.flush_buffered_events()
	await process_frame
	assert(menu.options_button.has_focus(), "Analógico deve navegar")
	axis = axis.duplicate()
	axis.axis_value = 0.0
	Input.parse_input_event(axis)
	Input.flush_buffered_events()
	await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	assert(menu.options_tabs.current_tab == 1, "Controle deve alternar abas")
	await tap(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == menu.binding_buttons[0].button)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner() == menu.binding_buttons[1].button)
	await tap(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == menu.binding_buttons[3].button)
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_B)
	assert(not paused)
	# Salas alongadas revelam todos os seus tiles logo na entrada.
	player.position = Vector2(-40,320)
	stage.update_active_room()
	map.update_discovery()
	assert(map.visited.size() == 2 and map.visited.has(left))
	assert(map.current_room == left)
	player.position = Vector2(480,320)
	stage.update_active_room()
	map.update_discovery()
	assert(map.visited.size() == 2 and map.visited.has(left))
	assert(map.current_room == initial)
	assert(settings.bindings.has(&"map"))
	print("PASS: D-pad, analógico, confirmar/voltar, abas, campos, descoberta por sala, Tab/Select, opacidade e movimento com mapa aberto.")
	quit()
