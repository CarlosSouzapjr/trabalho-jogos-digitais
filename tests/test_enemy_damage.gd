extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	player.position = Vector2(800,400)
	var enemy: Node2D
	for kind in ["chaser", "shooter", "charger", "flyer", "hopper"]:
		if is_instance_valid(enemy):
			enemy.queue_free()
			await process_frame
		player.set_health(6)
		player.enemy_hit_grace_remaining = 0
		enemy = load("res://scenes/enemies/%s.tscn" % kind).instantiate()
		enemy.position = player.position + Vector2(30,0)
		enemy.target = player
		root.add_child(enemy)
		enemy.set_physics_process(false)
		for i in range(5): await physics_frame
		assert(player.current_health == 5, "Contato deve retirar meio coração: " + kind)
		for i in range(5): await physics_frame
		assert(player.current_health == 5, "Contato contínuo não deve causar dano por frame")
		player.update_item_timers(0.76)
		await physics_frame
		await physics_frame
		assert(player.current_health == 4, "Contato contínuo volta a causar dano após proteção")
	# Saltador não causa contato durante o salto/queda, apenas quando retorna ao chão.
	player.set_health(6)
	player.enemy_hit_grace_remaining = 0
	enemy.current_state = enemy.State.JUMP
	for i in range(4): await physics_frame
	assert(player.current_health == 6)
	enemy.current_state = enemy.State.FALLING
	for i in range(4): await physics_frame
	assert(player.current_health == 6)
	enemy.current_state = enemy.State.LANDING
	await physics_frame
	await physics_frame
	assert(player.current_health == 5)
	# Durante o dash atravessa inimigos sem contato, mas projéteis ainda são perigosos.
	player.set_health(6)
	player.enemy_hit_grace_remaining = 0
	player.dash_remaining = 0.1
	for i in range(4): await physics_frame
	assert(player.current_health == 6)
	var shot = load("res://scenes/enemies/enemy_projectile.tscn").instantiate()
	shot.direction = Vector2.UP
	shot.position = player.position + Vector2(0,60)
	root.add_child(shot)
	shot.set_physics_process(false)
	await physics_frame
	for i in range(30):
		if shot.is_queued_for_deletion(): break
		shot._physics_process(1.0 / 60.0)
	assert(player.current_health == 5 and shot.is_queued_for_deletion())
	player.dash_remaining = 0
	enemy.queue_free()
	await process_frame
	# Escudo protege tanto contato quanto projétil e o intervalo impede dano duplo.
	player.set_health(6)
	player.enemy_hit_grace_remaining = 0
	var pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = load("res://assets/items/shield.tres")
	root.add_child(pickup)
	player.collect_pickup(pickup)
	assert(player.receive_enemy_hit(1, true))
	assert(player.current_health == 6 and player.shield_remaining() == 5)
	assert(not player.receive_enemy_hit(1))
	assert(player.current_health == 6)
	player.update_item_timers(0.76)
	assert(player.receive_enemy_hit(1))
	assert(player.current_health == 5)
	player.update_item_timers(5)
	assert(player.receive_enemy_hit(1))
	assert(player.current_health == 5)
	player.set_health(0)
	assert(not player.receive_enemy_hit(1))
	print("PASS: cinco inimigos causam contato, proteção entre hits, salto/aterrissagem, dash, projéteis e escudo.")
	quit()
