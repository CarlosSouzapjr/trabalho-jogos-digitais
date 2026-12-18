extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func wait_scene(path: String) -> Node:
	for i in range(180):
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			await process_frame
			return current_scene
	assert(false, "Cena não abriu: " + path)
	return null

func tap_cancel() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func run_tests() -> void:
	var flow = root.get_node("GameFlow")
	flow.return_to_main()
	var main = await wait_scene(flow.MAIN_MENU)
	main.credits_button.pressed.emit()
	var credits = await wait_scene(flow.CREDITS_MENU)
	assert(credits.title_label.text == "CRÉDITOS" and credits.primary_button.has_focus())
	await tap_cancel()
	main = await wait_scene(flow.MAIN_MENU)
	main.primary_button.pressed.emit()
	var stage = await wait_scene(flow.GAME_SCENE)
	var menu = stage.get_node("PauseMenu")
	menu.set_open(true)
	menu.exit_menu_button.pressed.emit()
	await process_frame
	assert(paused and menu.confirmation_page.visible and menu.cancel_exit_button.has_focus())
	await tap_cancel()
	assert(paused and menu.pause_page.visible and not menu.confirmation_page.visible)
	assert(menu.exit_menu_button.has_focus() and current_scene == stage)
	menu.exit_menu_button.pressed.emit()
	menu.confirm_exit_button.pressed.emit()
	main = await wait_scene(flow.MAIN_MENU)
	assert(not paused and main.primary_button.has_focus())
	print("PASS: créditos, voltar, confirmação de saída, cancelar mantém partida e confirmar retorna ao menu.")
	quit()
