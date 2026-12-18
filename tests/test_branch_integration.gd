extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func advance_projectile(projectile: Node2D) -> void:
	projectile.set_physics_process(false)
	await physics_frame
	for i in range(100):
		if projectile.is_queued_for_deletion(): break
		projectile._physics_process(1.0 / 60.0)
	await process_frame

func run_tests() -> void:
	var floor = load("res://scenes/generated_floor.tscn").instantiate()
	floor.floor_seed = 42
	root.add_child(floor)
	await physics_frame
	assert(floor.get_node("Instructions/Health").current_health == 6)
	assert(floor.has_node("Instructions/Equipment"))
	assert(get_nodes_in_group("item_pickups").size() == 9)
	floor.queue_free()
	await process_frame
	var stage = load("res://scenes/enemies/enemy_test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	player.set_physics_process(false)
	stage.get_node("DamageZone").set_physics_process(false)
	var enemies = stage.get_node("Enemies").get_children()
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.position = Vector2(-5000,-5000)
	await stage.get_node("EnemyNavigationRegion").navigation_baked
	assert(stage.get_node("EnemyNavigationRegion").navigation_polygon.get_vertices().size() > 0)
	for enemy in enemies:
		enemy.position = Vector2(800,350)
		enemy.current_health = 10
		player.position = Vector2(800,440)
		player.facing_direction = Vector2.UP
		assert(enemy.collision_layer == 2 and enemy.collision_mask == 7)
		await physics_frame
		await physics_frame
		player.shoot(2.5)
		var shot = get_nodes_in_group("projectiles")[0]
		await advance_projectile(shot)
		assert(is_equal_approx(enemy.current_health,7.5), "Tiro deve atingir o inimigo e preservar dano fracionário: " + enemy.name)
		enemy.position = Vector2(-5000,-5000)
	# Dash deve atravessar o inimigo real, e aplicar dano uma única vez.
	var chaser = enemies[0]
	chaser.position = Vector2(800,350)
	chaser.current_health = 10
	player.position = Vector2(800,440)
	player.collect_pickup(stage.get_node("DashItem"))
	await physics_frame
	await physics_frame
	player.start_dash()
	for i in range(12): player.advance_dash(1.0 / 60.0)
	assert(chaser.current_health == 8 and player.position.y < chaser.position.y)
	chaser.position = Vector2(-5000,-5000)
	# Projéteis inimigos se integram aos corações e ao escudo.
	player.position = Vector2(480,320)
	player.collect_pickup(stage.get_node("ShieldItem"))
	for i in range(2):
		player.update_item_timers(0.8)
		var shot = load("res://scenes/enemies/enemy_projectile.tscn").instantiate()
		shot.direction = Vector2.UP
		shot.position = Vector2(480,390)
		stage.add_child(shot)
		await advance_projectile(shot)
		assert(player.current_health == (6 if i == 0 else 5))
	print("PASS: mapa gerado com HUD/itens, navegação, seis instâncias de inimigos recebem dano fracionário, dash e escudo contra tiros inimigos.")
	quit()
