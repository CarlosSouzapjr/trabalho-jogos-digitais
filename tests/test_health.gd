extends SceneTree
## Godot --headless --path . --script res://tests/test_health.gd

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	var hud = stage.get_node("Instructions/Health")
	assert(player.max_health == 6 and player.current_health == 6)
	assert(hud.current_health == 6 and hud.max_health == 6)
	player.take_damage()
	assert(player.current_health == 5 and hud.current_health == 5)
	player.take_damage(2)
	assert(player.current_health == 3 and hud.current_health == 3)
	player.heal()
	assert(player.current_health == 4 and hud.current_health == 4)
	player.heal(99)
	assert(player.current_health == 6 and hud.current_health == 6)
	player.take_damage(-1)
	player.heal(-1)
	assert(player.current_health == 6)
	player.take_damage(99)
	assert(player.current_health == 0 and hud.current_health == 0)
	player.take_damage()
	assert(player.current_health == 0)
	player.heal(1)
	assert(player.current_health == 1 and hud.current_health == 1)
	await process_frame
	# Deixa a montagem assíncrona da navegação terminar antes de destruir a cena.
	for i in range(4):
		await physics_frame
	stage.queue_free()
	await physics_frame
	await physics_frame
	print("PASS: três corações iniciais, meios corações, dano, cura, limites e atualização do HUD.")
	quit()
