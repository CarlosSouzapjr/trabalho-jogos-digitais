extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func victim_at(position_value: Vector2) -> Enemy:
	var victim = load("res://scenes/enemies/shooter.tscn").instantiate()
	victim.position = position_value
	root.add_child(victim)
	victim.set_physics_process(false)
	return victim

func run_tests() -> void:
	var player = load("res://scenes/player.tscn").instantiate()
	player.position = Vector2(1000,1000)
	root.add_child(player)
	player.set_physics_process(false)
	var charger = load("res://scenes/enemies/charger.tscn").instantiate()
	charger.position = Vector2(200,200)
	charger.target = player
	root.add_child(charger)
	charger.set_physics_process(false)
	# Reproduz exatamente a falha: outro inimigo morre entre o dash e a recuperação.
	for i in range(40):
		var victim := victim_at(Vector2(500,500))
		var id := victim.get_instance_id()
		charger.current_state = charger.State.DASH
		charger.dash_direction = Vector2.RIGHT
		charger._ignore_enemy_collisions()
		assert(charger.dash_collision_exception_ids.has(id))
		victim.take_damage(100)
		await process_frame
		assert(not is_instance_id_valid(id))
		charger._change_state(charger.State.RECOVERY)
		assert(charger.dash_collision_exception_ids.is_empty())
		assert(charger.dash_exceptions_added_to_charger.is_empty())
		assert(charger.dash_exceptions_added_to_enemy_ids.is_empty())
	# Também cobre morte enquanto o Charger aguarda separação de corpos sobrepostos.
	var victim := victim_at(charger.position + Vector2(10,0))
	await physics_frame
	await physics_frame
	charger.current_state = charger.State.DASH
	charger._ignore_enemy_collisions()
	charger._change_state(charger.State.RECOVERY)
	assert(not charger.separation_exception_timers.is_empty())
	victim.queue_free()
	await process_frame
	charger._update_separation_exceptions(0.1)
	assert(charger.dash_collision_exception_ids.is_empty() and charger.separation_exception_timers.is_empty())
	# Corpos vivos continuam recuperando a colisão normalmente.
	victim = victim_at(Vector2(500,500))
	charger._ignore_enemy_collisions()
	assert(Enemy.has_body_exception(charger,victim))
	charger._restore_enemy_collisions()
	assert(not Enemy.has_body_exception(charger,victim))
	assert(not Enemy.has_body_exception(victim,charger))
	# Destruição do próprio Charger também limpa uma lista contendo um inimigo já liberado.
	charger._ignore_enemy_collisions()
	victim.queue_free()
	await process_frame
	charger.queue_free()
	await process_frame
	print("PASS: 40 mortes durante dash, morte na separação, restauração de corpos vivos e saída do Charger sem referência liberada.")
	quit()
