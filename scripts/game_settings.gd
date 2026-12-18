extends Node
## Preferências locais; cada dispositivo mantém dois vínculos por ação.

signal settings_changed

const ACTIONS := [&"move_up", &"move_down", &"move_left", &"move_right", &"aim_up", &"aim_down", &"aim_left", &"aim_right", &"pause", &"map", &"interact"]
const ACTION_LABELS := ["Mover para cima", "Mover para baixo", "Mover para esquerda", "Mover para direita", "Mirar para cima", "Mirar para baixo", "Mirar para esquerda", "Mirar para direita", "Pausar", "Abrir / fechar mapa", "Coletar / trocar item"]
const RESOLUTIONS := [Vector2i(960, 640), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

var save_path: String = "user://preferences.cfg"
var active_cam: bool = true
var volumes: Array[float] = [1.0, 1.0, 1.0]
var resolution: Vector2i = Vector2i(960, 640)
var window_mode: int = 0
var bindings: Dictionary = {}
var defaults: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	configure_menu_controls()
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for action in ACTIONS:
		var keyboard: Array = [null, null]
		var controller: Array = [null, null]
		var k := 0
		var j := 0
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and k < 2:
				keyboard[k] = event.duplicate()
				keyboard[k].device = -1
				k += 1
			elif (event is InputEventJoypadButton or event is InputEventJoypadMotion) and j < 2:
				controller[j] = event.duplicate()
				j += 1
		bindings[action] = {"keyboard": keyboard, "controller": controller}
	defaults = bindings.duplicate(true)
	load_preferences()
	for action in ACTIONS:
		rebuild_action(action)
	apply_audio()
	apply_display()


func configure_menu_controls() -> void:
	# A navegação da interface independe dos comandos remapeáveis do personagem.
	for action in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel"]:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)
				event = event.duplicate()
				event.device = -1
				InputMap.action_add_event(action, event)
	for entry in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = entry[1]
		InputMap.action_add_event(entry[0], event)


func load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	active_cam = bool(config.get_value("camera", "active", true))
	for i in range(3):
		volumes[i] = clampf(float(config.get_value("audio", str(i), 1.0)), 0.0, 1.0)
	var saved_resolution = config.get_value("display", "resolution", resolution)
	if saved_resolution is Vector2i and saved_resolution.x >= 640 and saved_resolution.y >= 480:
		resolution = saved_resolution
	window_mode = clampi(int(config.get_value("display", "mode", 0)), 0, 2)
	for action in ACTIONS:
		for family in ["keyboard", "controller"]:
			for slot in range(2):
				var key := "%s_%s_%s" % [action, family, slot]
				if not config.has_section_key("input", key):
					continue
				var event = config.get_value("input", key)
				if event is bool and not event:
					event = null
				if event == null or valid_event(event, family):
					bindings[action][family][slot] = event
		rebuild_action(action)


func valid_event(event: Variant, family: String) -> bool:
	if family == "keyboard":
		return event is InputEventKey
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


func rebuild_action(action: StringName) -> void:
	Input.action_release(action)
	InputMap.action_erase_events(action)
	for family in ["keyboard", "controller"]:
		for event in bindings[action][family]:
			if event != null:
				if event is InputEventKey:
					# Teclas não dependem do ID de dispositivo gravado pelo editor.
					event.device = -1
				InputMap.action_add_event(action, event)


func same_binding(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return a.physical_keycode == b.physical_keycode
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)
	return false


func set_binding(action: StringName, family: String, slot: int, event: InputEvent) -> void:
	# Um comando físico pertence a uma única ação: evita mover e mirar juntos por acidente.
	if event != null:
		for other in ACTIONS:
			for index in range(2):
				var previous: InputEvent = bindings[other][family][index]
				if previous != null and same_binding(previous, event):
					bindings[other][family][index] = null
					rebuild_action(other)
	bindings[action][family][slot] = event
	rebuild_action(action)
	save_preferences()
	settings_changed.emit()


func reset_bindings() -> void:
	bindings = defaults.duplicate(true)
	for action in ACTIONS:
		rebuild_action(action)
	save_preferences()
	settings_changed.emit()


func set_volume(index: int, value: float) -> void:
	volumes[index] = value
	apply_audio()
	save_preferences()


func apply_audio() -> void:
	for i in range(3):
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(["Master", "Music", "SFX"][i]), volumes[i])


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, window_mode == 2)
	DisplayServer.window_set_size(resolution)
	if window_mode == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		var screen := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen)
		DisplayServer.window_set_position(usable.position + Vector2i(Vector2(usable.size - resolution) / 2.0))


func save_preferences() -> void:
	var config := ConfigFile.new()
	config.set_value("camera", "active", active_cam)
	for i in range(3):
		config.set_value("audio", str(i), volumes[i])
	config.set_value("display", "resolution", resolution)
	config.set_value("display", "mode", window_mode)
	for action in ACTIONS:
		for family in ["keyboard", "controller"]:
			for slot in range(2):
				var event = bindings[action][family][slot]
				# ConfigFile remove chaves com null; false preserva um comando explicitamente vazio.
				config.set_value("input", "%s_%s_%s" % [action, family, slot], event if event != null else false)
	var error := config.save(save_path)
	if error != OK:
		push_error("Não foi possível salvar preferências: %s" % error_string(error))
