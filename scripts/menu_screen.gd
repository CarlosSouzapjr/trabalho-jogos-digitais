extends Control
## Modelo visual compartilhado pelos menus principal, de derrota e de vitória.

enum Mode { MAIN, GAME_OVER, VICTORY, CREDITS }

@export var mode: Mode = Mode.MAIN

var primary_button: Button
var credits_button: Button
var options_button: Button
var menu_button: Button
var quit_button: Button
var options_menu: CanvasLayer
var title_label: Label
var buttons: Array[Control] = []


func _ready() -> void:
	theme = preload("res://scripts/menu_theme.gd").create()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	build_screen()
	primary_button.grab_focus()
	if mode == Mode.MAIN:
		MusicDirector.play_menu()
	else:
		MusicDirector.stop_music()


func make_button(caption: String, parent: Node, action: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.custom_minimum_size.y = 48
	item.add_theme_font_size_override("font_size", 20)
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
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	preload("res://scripts/menu_theme.gd").parchment(panel).add_child(content)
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
	title_label.add_theme_font_size_override("font_size", 30)
	content.add_child(title_label)
	var subtitle := Label.new()
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_color_override("font_color", Color("6b3d27"))
	content.add_child(subtitle)
	match mode:
		Mode.MAIN:
			title_label.text = str(ProjectSettings.get_setting("application/config/name")).to_upper()
			subtitle.text = "Explore as salas. Enfrente os chefes."
			primary_button = make_button("Jogar", content, GameFlow.start_game)
			options_button = make_button("Opções", content, open_options)
			credits_button = make_button("Créditos", content, GameFlow.open_credits)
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
		Mode.CREDITS:
			logo.hide()
			title_label.text = "CRÉDITOS"
			subtitle.text = "Programação\nEnrico Uchoa\nJosé Carlos Souza\nMateus Alves\n\nSprites\nCole Foster\n\nMúsica\nJack Fox"
			primary_button = make_button("Voltar ao menu principal", content, GameFlow.return_to_main)
	if mode != Mode.CREDITS:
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
