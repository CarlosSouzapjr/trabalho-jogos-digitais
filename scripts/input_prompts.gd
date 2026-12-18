extends Node
## Dispositivo mais recente; ignora drift e entradas sem dispositivo físico.
signal device_changed
var family := "keyboard"
var controller_device := -1
var controller_style := "xbox"
const KEYBOARD = preload("res://assets/ui/gamepad_ui/gdb-keyboard-2.png")
const XBOX = preload("res://assets/ui/gamepad_ui/gdb-xbox-2.png")
const PLAYSTATION = preload("res://assets/ui/gamepad_ui/gdb-playstation-3.png")
const SWITCH = preload("res://assets/ui/gamepad_ui/gdb-switch-2.png")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(on_joy_connection_changed)

func on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and family == "controller" and controller_device == device:
		family = "keyboard"
		controller_device = -1
		device_changed.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if family != "keyboard":
			family = "keyboard"
			device_changed.emit()
	elif (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.55):
		if family == "controller" and controller_device == event.device:
			return
		family = "controller"
		controller_device = event.device
		var device_name := Input.get_joy_name(controller_device).to_lower()
		controller_style = "playstation" if ("playstation" in device_name or "dual" in device_name or "sony" in device_name or "ps4" in device_name or "ps5" in device_name) else ("switch" if ("nintendo" in device_name or "switch" in device_name or "joy-con" in device_name) else "xbox")
		device_changed.emit()

func binding(action: StringName) -> InputEvent:
	for event in GameSettings.bindings[action][family]:
		if event != null:
			return event
	return null

func visual(action: StringName, frame: int = 0) -> Dictionary:
	var event := binding(action)
	var sheet: Texture2D = KEYBOARD
	var region := Rect2(32 + (frame % 4) * 32, 576, 32, 16)
	var caption := "—"
	if event is InputEventKey:
		caption = OS.get_keycode_string(event.physical_keycode if event.physical_keycode != 0 else event.keycode)
		caption = caption.replace("Left", "Esq").replace("Right", "Dir").replace("Up", "Cima").replace("Down", "Baixo")
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		sheet = PLAYSTATION if controller_style == "playstation" else (SWITCH if controller_style == "switch" else XBOX)
		var rows := {JOY_BUTTON_A: 48, JOY_BUTTON_B: 80, JOY_BUTTON_X: 32, JOY_BUTTON_Y: 64}
		if controller_style == "switch":
			rows = {JOY_BUTTON_A: 32, JOY_BUTTON_B: 48, JOY_BUTTON_X: 64, JOY_BUTTON_Y: 80}
		if controller_style == "playstation":
			rows = {JOY_BUTTON_A: 192, JOY_BUTTON_B: 176, JOY_BUTTON_X: 208, JOY_BUTTON_Y: 160}
		if event is InputEventJoypadButton and rows.has(event.button_index):
			region = Rect2(48 + (frame % 4) * 16, rows[event.button_index], 16, 16)
			caption = ""
		elif event is InputEventJoypadButton and controller_style != "switch" and event.button_index in [JOY_BUTTON_BACK, JOY_BUTTON_START]:
			var row := (336 if event.button_index == JOY_BUTTON_BACK else 320) if controller_style == "playstation" else (96 if event.button_index == JOY_BUTTON_BACK else 112)
			region = Rect2(48 + (frame % 4) * 16, row, 16, 16)
			caption = ""
		else:
			# Botão neutro do pack para comandos sem símbolo dedicado.
			sheet = XBOX
			region = Rect2(16, 288, 16, 16)
			caption = event.as_text().replace("Joypad", "").replace("Motion", "").strip_edges()
			if event is InputEventJoypadMotion:
				caption = ["L", "L", "R", "R", "LT", "RT"][event.axis] if event.axis < 6 else "Eixo %d" % event.axis
			elif event is InputEventJoypadButton:
				caption = {JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_DPAD_UP: "Cima", JOY_BUTTON_DPAD_DOWN: "Baixo", JOY_BUTTON_DPAD_LEFT: "Esq", JOY_BUTTON_DPAD_RIGHT: "Dir"}.get(event.button_index, "B%d" % event.button_index)
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = region
	return {"texture": texture, "caption": caption}
