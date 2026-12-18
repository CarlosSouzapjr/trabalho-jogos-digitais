extends Control
## Modelo visual compartilhado pelos menus principal, de derrota e de vitória.

enum Mode { MAIN, GAME_OVER, VICTORY }

@export var mode: Mode = Mode.MAIN

var primary_button: Button
var options_button: Button
var menu_button: Button
var quit_button: Button
var options_menu: CanvasLayer
var title_label: Label
var buttons: Array[Control] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	build_screen()
	primary_button.grab_focus()
	if mode == Mode.MAIN:
		MusicDirector.play_menu()
	else:
		MusicDirector.stop_music()


func style(color: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box


func make_button(caption: String, parent: Node, action: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.custom_minimum_size.y = 48
	item.add_theme_font_size_override("font_size", 20)
	item.add_theme_stylebox_override("normal", style(Color(0.10, 0.14, 0.21), Color(0.22, 0.29, 0.39)))
	item.add_theme_stylebox_override("hover", style(Color(0.15, 0.21, 0.29), Color(0.5, 0.66, 0.8)))
	item.add_theme_stylebox_override("pressed", style(Color(0.06, 0.1, 0.16), Color(0.9, 0.73, 0.3)))
	var focus := style(Color.TRANSPARENT, Color(1, 0.82, 0.35))
	item.add_theme_stylebox_override("focus", focus)
	parent.add_child(item)
	item.pressed.connect(action)
	buttons.append(item)
	return item


func build_screen() -> void:
	var background := ColorRect.new()
	background.color = Color(0.025, 0.035, 0.06)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560
	panel.add_theme_stylebox_override("panel", style(Color(0.055, 0.075, 0.115), Color(0.20, 0.27, 0.36)))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/icon.svg")
	logo.custom_minimum_size.y = 64
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(logo)
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.custom_minimum_size.y = 50
	title_label.add_theme_font_size_override("font_size", 34)
	content.add_child(title_label)
	var subtitle := Label.new()
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_color_override("font_color", Color(0.72, 0.79, 0.88))
	content.add_child(subtitle)
	match mode:
		Mode.MAIN:
			title_label.text = str(ProjectSettings.get_setting("application/config/name")).to_upper()
			subtitle.text = "Explore as salas. Enfrente os chefes."
			primary_button = make_button("Jogar", content, GameFlow.start_game)
			options_button = make_button("Opções", content, open_options)
			options_menu = preload("res://scripts/pause_menu.gd").new()
			options_menu.options_only = true
			add_child(options_menu)
			options_menu.options_closed.connect(func(): options_button.grab_focus())
		Mode.GAME_OVER:
			title_label.text = "FIM DE JOGO"
			subtitle.text = "Você foi derrotado no andar %d. Tente novamente!" % GameFlow.result_floor
			primary_button = make_button("Tentar novamente", content, GameFlow.start_game)
			menu_button = make_button("Menu principal", content, GameFlow.return_to_main)
		Mode.VICTORY:
			title_label.text = "VITÓRIA!"
			subtitle.text = "Você derrotou o último chefe e concluiu a jornada!"
			primary_button = make_button("Jogar novamente", content, GameFlow.start_game)
			menu_button = make_button("Menu principal", content, GameFlow.return_to_main)
	quit_button = make_button("Sair do jogo", content, func(): get_tree().quit())
	for i in range(buttons.size()):
		var previous: Control = buttons[posmod(i - 1, buttons.size())]
		var next: Control = buttons[(i + 1) % buttons.size()]
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(previous)
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(next)
		buttons[i].focus_previous = buttons[i].get_path_to(previous)
		buttons[i].focus_next = buttons[i].get_path_to(next)



func open_options() -> void:
	options_menu.set_open(true)


func _unhandled_input(event: InputEvent) -> void:
	if mode != Mode.MAIN and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		GameFlow.return_to_main()
