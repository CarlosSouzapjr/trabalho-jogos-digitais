extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var stage = load("res://scenes/enemies/enemy_test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	player.set_physics_process(false)
	var hopper = stage.get_node("Enemies/Hopper")
	var flyer = stage.get_node("Enemies/FlyerLeft")
	for enemy in stage.get_node("Enemies").get_children():
		enemy.set_physics_process(false)
	await physics_frame
	# O registro acompanha adicionar/remover sem converter RIDs antigos em Nodes.
	assert(Enemy.has_body_exception(hopper.projectile_hitbox, player))
	var body := StaticBody2D.new()
	stage.add_child(body)
	Enemy.add_body_exception(player, body)
	assert(Enemy.has_body_exception(player, body))
	Enemy.remove_body_exception(player, body)
	assert(not Enemy.has_body_exception(player, body))
	Enemy.add_body_exception(player, body)
	var removed_id := body.get_instance_id()
	body.queue_free()
	await process_frame
	Enemy.has_body_exception(player, hopper)
	assert(not player.get_meta("managed_collision_exceptions").has(removed_id))
	# Força criação/destruição frequente enquanto ambos os inimigos sincronizam exceções.
	for i in range(40):
		var victim = load("res://scenes/enemies/chaser.tscn").instantiate()
		victim.position = Vector2(500,350)
		stage.add_child(victim)
		victim.set_physics_process(false)
		var shot = load("res://scenes/projectile.tscn").instantiate()
		shot.position = Vector2(480,320)
		shot.add_collision_exception_with(player)
		stage.add_child(shot)
		shot.set_physics_process(false)
		hopper._sync_hitbox_body_exceptions()
		hopper._sync_projectile_exceptions()
		flyer._sync_projectile_hitbox_exceptions()
		flyer._sync_player_projectile_exceptions()
		assert(Enemy.has_body_exception(hopper.projectile_hitbox, victim))
		assert(Enemy.has_body_exception(shot, hopper))
		victim.take_damage(100)
		shot.queue_free()
		await process_frame
		hopper._sync_hitbox_body_exceptions()
		hopper._sync_projectile_exceptions()
		flyer._sync_projectile_hitbox_exceptions()
		flyer._sync_player_projectile_exceptions()
	# Destruir o voador remove sua hitbox sem quebrar as exceções do saltador/jogador.
	flyer.take_damage(100)
	await process_frame
	hopper._sync_hitbox_body_exceptions()
	hopper._sync_projectile_exceptions()
	stage.queue_free()
	await process_frame
	print("PASS: exceções adicionadas/removidas, IDs destruídos descartados e 40 ciclos de inimigos/projéteis sem referências nulas.")
	quit()
