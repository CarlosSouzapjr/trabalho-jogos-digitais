extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func wait_scene(path: String) -> Node:
	for i in range(240):
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path and current_scene.is_node_ready():
			await process_frame
			return current_scene
	assert(false, "Cena não abriu: " + path)
	return null

func tap(button_index: int) -> void:
	for pressed in [true,false]:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button_index
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame

func wait_navigation(stage: Node) -> void:
	for i in range(120):
		await physics_frame
		if stage.pending_navigation.is_empty(): return
	assert(false,"Navegação não ficou pronta")

func run_tests() -> void:
	var flow = root.get_node("GameFlow")
	var music = root.get_node("MusicDirector")
	assert(ProjectSettings.get_setting("application/run/main_scene") == flow.MAIN_MENU)
	flow.return_to_main()
	var main = await wait_scene(flow.MAIN_MENU)
	assert(music.current_track.ends_with("/Dungeon Area.wav"))
	assert(main.title_label.text != "" and main.primary_button.text == "Jogar")
	assert(main.primary_button.has_focus() and not paused)
	# Navegação real do controle: abre opções, troca aba, volta e inicia partida.
	await tap(JOY_BUTTON_DPAD_DOWN)
	assert(main.options_button.has_focus())
	await tap(JOY_BUTTON_A)
	assert(main.options_menu.overlay.visible and main.options_menu.options_page.visible and not paused)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	assert(main.options_menu.options_tabs.current_tab == 1)
	await tap(JOY_BUTTON_B)
	assert(not main.options_menu.overlay.visible and main.options_button.has_focus())
	await tap(JOY_BUTTON_DPAD_UP)
	assert(main.primary_button.has_focus())
	await tap(JOY_BUTTON_A)
	var stage = await wait_scene(flow.GAME_SCENE)
	assert(flow.state == flow.State.PLAYING and not paused)
	assert(music.current_track.ends_with("/Cave Area Alternate.wav"))
	var player = stage.get_node("Player")
	assert(player.current_health == 6)
	player.take_damage(1)
	assert(player.get_node("Sprite2D").active_clip.ends_with("_hurt"))
	player.take_damage(5)
	assert(player.get_node("Sprite2D").active_clip.ends_with("_death"))
	assert(current_scene == stage and not flow.transition_pending)
	var result = await wait_scene(flow.GAME_OVER_MENU)
	assert(result.title_label.text == "FIM DE JOGO" and result.primary_button.has_focus())
	assert(flow.state == flow.State.GAME_OVER and not paused)
	result.primary_button.pressed.emit()
	stage = await wait_scene(flow.GAME_SCENE)
	player = stage.get_node("Player")
	assert(stage.floor_number == 1 and player.current_health == 6 and player.equipped_item == null)
	assert(player.global_damage_bonus == 0 and player.range_bonus_tiles == 0)
	# Pause continua funcionando depois de reiniciar.
	await tap(JOY_BUTTON_START)
	assert(paused and stage.get_node("PauseMenu").overlay.visible)
	await tap(JOY_BUTTON_START)
	assert(not paused)
	player.set_health(0)
	result = await wait_scene(flow.GAME_OVER_MENU)
	result.menu_button.pressed.emit()
	main = await wait_scene(flow.MAIN_MENU)
	main.primary_button.pressed.emit()
	stage = await wait_scene(flow.GAME_SCENE)
	# Chefe final real: derrotá-lo libera a saída, sem vencer antes de usá-la.
	await wait_navigation(stage)
	stage.advance_floor()
	await wait_navigation(stage)
	assert(music.current_track.ends_with("/Sewers Area.wav"))
	stage.advance_floor()
	await wait_navigation(stage)
	assert(stage.floor_number == 3)
	assert(music.current_track.ends_with("/Water Area.wav"))
	if music.fade.is_running():
		await music.fade.finished
	var floor_stream: AudioStreamWAV = music.players[music.active_slot].stream
	assert(floor_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and floor_stream.loop_end > 0)
	player = stage.get_node("Player")
	player.global_position = stage.room_nodes[stage.layout.boss].to_global(Vector2(480,320))
	for i in range(20):
		await physics_frame
		if is_instance_valid(stage.active_boss): break
	assert(stage.active_boss is ElderTreant)
	assert(music.current_track.ends_with("/Factory Area.wav") and music.fade.is_running())
	assert(music.players[0].playing and music.players[1].playing)
	for i in range(12):
		await process_frame
	assert(music.gains[0] > 0.0 and music.gains[1] > 0.0)
	stage.active_boss.take_damage(100000)
	for i in range(20):
		await process_frame
		if stage.active_encounter == -1: break
	assert(stage.boss_defeated and is_instance_valid(stage.floor_exit))
	assert(music.current_track.ends_with("/Water Area.wav") and music.fade.is_running())
	assert(current_scene == stage and flow.state == flow.State.PLAYING)
	player.global_position = stage.floor_exit.global_position
	for i in range(4):
		await physics_frame
	assert(current_scene == stage and flow.state == flow.State.PLAYING)
	var heal := preload("res://scripts/item_pickup.gd").new()
	heal.item = preload("res://assets/items/heal.tres")
	heal.position = player.position
	stage.add_child(heal)
	player.set_health(4)
	Input.action_press("interact")
	for i in range(3):
		await physics_frame
	Input.action_release("interact")
	assert(player.current_health == 6 and current_scene == stage and not stage.changing_floor)
	await physics_frame
	Input.action_press("interact")
	for i in range(3):
		await physics_frame
	Input.action_release("interact")
	result = await wait_scene(flow.VICTORY_MENU)
	assert(flow.state == flow.State.VICTORY and result.title_label.text == "VITÓRIA!")
	assert(result.primary_button.has_focus() and not paused)
	result.primary_button.pressed.emit()
	stage = await wait_scene(flow.GAME_SCENE)
	assert(stage.floor_number == 1 and stage.get_node("Player").current_health == 6)
	await wait_navigation(stage)
	flow.return_to_main()
	main = await wait_scene(flow.MAIN_MENU)
	assert(main.primary_button.has_focus() and not paused)
	assert(music.current_track.ends_with("/Dungeon Area.wav"))
	music.stop_music()
	await music.fade.finished
	assert(not music.players[0].playing and not music.players[1].playing)
	print("PASS: menu principal, opções/controle, jogar, morte, game over, reinício limpo, pause, chefe final, saída, vitória e retorno ao menu.")
	quit()
