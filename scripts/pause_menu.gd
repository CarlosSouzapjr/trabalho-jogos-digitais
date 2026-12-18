extends CanvasLayer
## Interface criada em código; continua recebendo entradas enquanto a fase está pausada.

signal options_closed

@export var options_only: bool = false

var overlay: ColorRect
var panel: PanelContainer
var pause_page: VBoxContainer
var confirmation_page: VBoxContainer
var exit_menu_button: Button
var cancel_exit_button: Button
var confirm_exit_button: Button
var options_page: VBoxContainer
var options_tabs: TabContainer
var resume_button: Button
var options_button: Button
var back_button: Button
var binding_buttons: Array[Dictionary] = []
var capture_dialog: AcceptDialog
var capture_action: StringName
var capture_family: String = ""
var capture_slot: int = 0
var capture_delay: float = 0.0
var capture_neutral: bool = false
var capture_source: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	build_menu()
	GameSettings.settings_changed.connect(refresh_bindings)
	set_open(false)


func _process(delta: float) -> void:
	capture_delay = maxf(0.0, capture_delay - delta)
	if not capture_family.is_empty() and capture_delay <= 0.0 and not capture_neutral:
		capture_neutral = true
		for device in Input.get_connected_joypads():
			for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				if absf(Input.get_joy_axis(device, axis)) > 0.35:
					capture_neutral = false


func _input(event: InputEvent) -> void:
	if (options_only and not overlay.visible) or GameFlow.transition_pending:
		return
	if not capture_family.is_empty():
		if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
			return
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			cancel_capture()
			return
		if capture_delay > 0.0:
			return
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_DELETE:
			finish_capture(null)
			return
		if capture_family == "keyboard" and event is InputEventKey and event.pressed and not event.echo:
			var key := InputEventKey.new()
			key.physical_keycode = event.physical_keycode if event.physical_keycode != 0 else event.keycode
			finish_capture(key)
		elif capture_family == "controller":
			if event is InputEventJoypadButton and event.pressed:
				var button_event := InputEventJoypadButton.new()
				button_event.device = -1
				button_event.button_index = event.button_index
				finish_capture(button_event)
			elif event is InputEventJoypadMotion and capture_neutral and absf(event.axis_value) >= 0.65:
				var motion := InputEventJoypadMotion.new()
				motion.device = -1
				motion.axis = event.axis
				motion.axis_value = signf(event.axis_value)
				finish_capture(motion)
		return
	# Escape e Start continuam como atalhos de recuperação mesmo após remapeamento.
	var fallback: bool = (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)
	if overlay.visible and confirmation_page.visible and (fallback or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		cancel_exit()
		return
	if fallback or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if overlay.visible and options_page.visible:
			show_pause_page()
		else:
			set_open(not overlay.visible)
	elif overlay.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if options_page.visible:
			show_pause_page()
		else:
			set_open(false)


func set_open(open: bool) -> void:
	overlay.visible = open
	panel.visible = open
	if not options_only:
		get_tree().paused = open
	if open:
		if options_only:
			show_options()
		else:
			show_pause_page()
	else:
		get_viewport().gui_release_focus()
		if options_only:
			options_closed.emit()


func show_pause_page() -> void:
	if options_only:
		set_open(false)
		return
	pause_page.show()
	confirmation_page.hide()
	options_page.hide()
	update_panel_layout.call_deferred()
	resume_button.grab_focus()


func show_options() -> void:
	pause_page.hide()
	confirmation_page.hide()
	options_page.show()
	update_panel_layout.call_deferred()
	options_tabs.current_tab = 0
	configure_options_focus()
	options_tabs.get_tab_bar().grab_focus()


func show_exit_confirmation() -> void:
	pause_page.hide()
	options_page.hide()
	confirmation_page.show()
	update_panel_layout.call_deferred()
	cancel_exit_button.grab_focus()


func cancel_exit() -> void:
	show_pause_page()
	exit_menu_button.grab_focus()


func update_panel_layout() -> void:
	if options_page.visible:
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		panel.offset_left = 52
		panel.offset_top = 32
		panel.offset_right = -52
		panel.offset_bottom = -32
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.offset_left = -220
		panel.offset_top = -170
		panel.offset_right = 220
		panel.offset_bottom = 170


func link_vertical(controls: Array[Control]) -> void:
	for i in range(controls.size()):
		var previous: Control = controls[posmod(i - 1, controls.size())]
		var next: Control = controls[(i + 1) % controls.size()]
		controls[i].focus_neighbor_top = controls[i].get_path_to(previous)
		controls[i].focus_neighbor_bottom = controls[i].get_path_to(next)
		controls[i].focus_previous = controls[i].get_path_to(previous)
		controls[i].focus_next = controls[i].get_path_to(next)


func collect_focusable(node: Node, result: Array[Control]) -> void:
	if node is Window:
		return
	if node is BaseButton or node is HSlider:
		result.append(node)
	for child in node.get_children():
		collect_focusable(child, result)


func configure_options_focus(_tab: int = 0) -> void:
	if not is_instance_valid(back_button):
		return
	var controls: Array[Control] = [options_tabs.get_tab_bar()]
	collect_focusable(options_tabs.get_current_tab_control(), controls)
	controls.append(back_button)
	link_vertical(controls)
	# No grid, cima/baixo mantém a coluna primária ou secundária.
	var tab := options_tabs.current_tab
	if tab > 0:
		var family := "keyboard" if tab == 1 else "controller"
		var grid_buttons: Array[Control] = []
		for entry in binding_buttons:
			if entry.family == family:
				grid_buttons.append(entry.button)
		for i in range(grid_buttons.size()):
			var current := grid_buttons[i]
			var other: Control = grid_buttons[i + 1 if i % 2 == 0 else i - 1]
			current.focus_neighbor_left = current.get_path_to(other)
			current.focus_neighbor_right = current.get_path_to(other)
			current.focus_neighbor_top = current.get_path_to(grid_buttons[i - 2] if i >= 2 else controls[0])
			if i + 2 < grid_buttons.size():
				current.focus_neighbor_bottom = current.get_path_to(grid_buttons[i + 2])


func label(text_value: String, parent: Node, font_size: int = 16) -> Label:
	var node := Label.new()
	node.text = text_value
	node.add_theme_font_size_override("font_size", font_size)
	parent.add_child(node)
	return node


func button(text_value: String, parent: Node, callback: Callable) -> Button:
	var node := Button.new()
	node.text = text_value
	node.custom_minimum_size.y = 40
	parent.add_child(node)
	node.pressed.connect(callback)
	return node


func build_menu() -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0.015, 0.02, 0.03, 0.85)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	panel = PanelContainer.new()
	panel.theme = preload("res://scripts/menu_theme.gd").create()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 52
	panel.offset_top = 32
	panel.offset_right = -52
	panel.offset_bottom = -32
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 0)
	preload("res://scripts/menu_theme.gd").parchment(panel).add_child(margin)
	var pages := VBoxContainer.new()
	margin.add_child(pages)
	pause_page = VBoxContainer.new()
	pause_page.add_theme_constant_override("separation", 18)
	pages.add_child(pause_page)
	pause_page.alignment = BoxContainer.ALIGNMENT_CENTER
	label("PAUSADO", pause_page, 30).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume_button = button("Retomar", pause_page, func(): set_open(false))
	options_button = button("Opções", pause_page, show_options)
	exit_menu_button = button("Sair para o menu", pause_page, show_exit_confirmation)
	link_vertical([resume_button, options_button, exit_menu_button])
	confirmation_page = VBoxContainer.new()
	confirmation_page.alignment = BoxContainer.ALIGNMENT_CENTER
	confirmation_page.add_theme_constant_override("separation", 18)
	pages.add_child(confirmation_page)
	var question := label("Quer mesmo voltar ao menu principal?", confirmation_page, 20)
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_exit_button = button("Sim, voltar ao menu", confirmation_page, GameFlow.return_to_main)
	cancel_exit_button = button("Cancelar", confirmation_page, cancel_exit)
	link_vertical([cancel_exit_button, confirm_exit_button])
	confirmation_page.hide()
	options_page = VBoxContainer.new()
	options_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_child(options_page)
	label("OPÇÕES", options_page, 30)
	options_tabs = TabContainer.new()
	options_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options_page.add_child(options_tabs)
	build_general_options()
	build_bindings("Teclado", "keyboard")
	build_bindings("Controle", "controller")
	back_button = button("Voltar ao menu principal" if options_only else "Voltar ao pause", options_page, show_pause_page)
	options_tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL
	options_tabs.tab_changed.connect(configure_options_focus)
	configure_options_focus()
	capture_dialog = AcceptDialog.new()
	capture_dialog.title = "Configurar comando"
	capture_dialog.dialog_text = ""
	capture_dialog.get_ok_button().text = "Cancelar"
	capture_dialog.confirmed.connect(cancel_capture)
	capture_dialog.canceled.connect(cancel_capture)
	capture_dialog.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	capture_dialog.theme = panel.theme
	add_child(capture_dialog)
	refresh_bindings()


func build_general_options() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Geral"
	scroll.follow_focus = true
	options_tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	scroll.add_child(box)
	var active := CheckButton.new()
	active.text = "Active Cam — olhar na direção da mira em salas grandes"
	active.button_pressed = GameSettings.active_cam
	box.add_child(active)
	active.toggled.connect(func(value: bool):
		GameSettings.active_cam = value
		GameSettings.save_preferences())
	for i in range(3):
		var row := HBoxContainer.new()
		box.add_child(row)
		label(["Volume geral", "Música", "Efeitos"][i], row).custom_minimum_size.x = 140
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.value = GameSettings.volumes[i] * 100.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 32
		row.add_child(slider)
		var percent := label("%d%%" % slider.value, row)
		percent.custom_minimum_size.x = 48
		slider.value_changed.connect(func(value: float):
			GameSettings.set_volume(i, value / 100.0)
			percent.text = "%d%%" % value)
	label("Resolução da janela (o zoom do jogo permanece constante)", box)
	var resolution := OptionButton.new()
	for size_value in GameSettings.RESOLUTIONS:
		resolution.add_item("%d × %d" % [size_value.x, size_value.y])
	resolution.select(maxi(0, GameSettings.RESOLUTIONS.find(GameSettings.resolution)))
	box.add_child(resolution)
	label("Modo de exibição", box)
	var mode := OptionButton.new()
	for title in ["Janela", "Tela cheia", "Janela sem borda"]:
		mode.add_item(title)
	mode.select(GameSettings.window_mode)
	box.add_child(mode)
	button("Aplicar vídeo", box, func():
		GameSettings.resolution = GameSettings.RESOLUTIONS[resolution.selected]
		GameSettings.window_mode = mode.selected
		GameSettings.apply_display()
		GameSettings.save_preferences())
	label("Preferências são salvas automaticamente. Música e efeitos aguardam os assets de áudio.", box, 13)


func build_bindings(title: String, family: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.follow_focus = true
	options_tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var tip := "Selecione um comando e pressione a nova tecla." if family == "keyboard" else "Selecione um comando; solte os analógicos e mova um eixo ou pressione um botão."
	label(tip, box, 13)
	label("Esc cancela • Delete limpa • Comandos repetidos são transferidos para a nova ação.", box, 13)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	box.add_child(grid)
	label("Ação", grid).custom_minimum_size.x = 190
	label("Primário", grid)
	label("Secundário", grid)
	for i in range(GameSettings.ACTIONS.size()):
		var action: StringName = GameSettings.ACTIONS[i]
		label(GameSettings.ACTION_LABELS[i], grid)
		for slot in range(2):
			var binding_button := Button.new()
			binding_button.custom_minimum_size = Vector2(235, 34)
			binding_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(binding_button)
			binding_buttons.append({"button": binding_button, "action": action, "family": family, "slot": slot})
			binding_button.pressed.connect(begin_capture.bind(action, family, slot, binding_button))
	button("Restaurar controles padrão (teclado e controle)", box, GameSettings.reset_bindings)


func binding_text(event: InputEvent) -> String:
	if event == null:
		return "Não definido"
	if event is InputEventKey:
		return OS.get_keycode_string(event.physical_keycode)
	if event is InputEventJoypadButton:
		var names := {JOY_BUTTON_A: "A / Cruz", JOY_BUTTON_B: "B / Círculo", JOY_BUTTON_X: "X / Quadrado", JOY_BUTTON_Y: "Y / Triângulo", JOY_BUTTON_START: "Start / Options", JOY_BUTTON_BACK: "Back / Share", JOY_BUTTON_DPAD_UP: "D-pad ↑", JOY_BUTTON_DPAD_DOWN: "D-pad ↓", JOY_BUTTON_DPAD_LEFT: "D-pad ←", JOY_BUTTON_DPAD_RIGHT: "D-pad →"}
		return names.get(event.button_index, "Botão %d" % event.button_index)
	if event is InputEventJoypadMotion:
		var names := ["Analógico E horizontal", "Analógico E vertical", "Analógico D horizontal", "Analógico D vertical", "Gatilho E", "Gatilho D"]
		var axis_name: String = names[event.axis] if event.axis < names.size() else "Eixo %d" % event.axis
		return axis_name + (" −" if event.axis_value < 0 else " +")
	return event.as_text()


func refresh_bindings() -> void:
	for entry in binding_buttons:
		entry.button.text = binding_text(GameSettings.bindings[entry.action][entry.family][entry.slot])


func begin_capture(action: StringName, family: String, slot: int, source: Button) -> void:
	capture_action = action
	capture_family = family
	capture_slot = slot
	capture_source = source
	capture_delay = 0.25
	capture_neutral = false
	capture_dialog.dialog_text = "Pressione uma tecla." if family == "keyboard" else "Solte os analógicos; depois mova um eixo ou pressione um botão."
	capture_dialog.dialog_text += "\nEsc: cancelar • Delete: limpar comando"
	capture_dialog.popup_centered(Vector2i(580, 160))


func finish_capture(event: InputEvent) -> void:
	GameSettings.set_binding(capture_action, capture_family, capture_slot, event)
	cancel_capture()


func cancel_capture() -> void:
	capture_family = ""
	capture_dialog.hide()
	if is_instance_valid(capture_source):
		capture_source.grab_focus()
