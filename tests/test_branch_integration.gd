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
	var pickups := get_nodes_in_group("item_pickups")
	assert(pickups.size() == 1 and pickups[0].get_parent() == floor.room_nodes[floor.layout.reward])
	while not floor.pending_navigation.is_empty():
		await physics_frame
	await process_frame
	floor.queue_free()
	await process_frame
	assert(await check_reward_room())
	print("PASS: recompensa única sem cura, porta trancada até limpar a sala, troca de equipamento e alcance.")
	var stage = load("res://scenes/enemies/enemy_test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	assert(player.has_node("Shadow"))
	player.set_physics_process(false)
	stage.get_node("DamageZone").set_physics_process(false)
	var enemies = stage.get_node("Enemies").get_children()
	for enemy in enemies:
		assert(enemy.has_node("Shadow"))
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
		assert(enemy.find_child("DungeonSprite", true, false).active_clip.ends_with("_hurt"))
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


func check_reward_room() -> bool:
	var controller = load("res://scripts/generated_floor.gd")
	var ids := {}
	for floor_seed in range(1, 201):
		var item: Resource = controller.reward_for_seed(floor_seed)
		assert(item == controller.reward_for_seed(floor_seed))
		assert(item.id != &"heal")
		ids[item.id] = floor_seed
	assert(ids.size() == 8)

	for reward_id in [&"spectral", &"range_up"]:
		var floor = load("res://scenes/generated_floor.tscn").instantiate()
		floor.floor_seed = ids[reward_id]
		root.add_child(floor)
		for frame in range(5):
			await physics_frame
		var reward_room: int = floor.layout.reward
		var gate: StaticBody2D = floor.room_doors[reward_room][0]
		var entrance: Dictionary
		for passage: Dictionary in floor.layout.passages:
			if passage.b == reward_room:
				entrance = passage
				break
		var player = floor.get_node("Player")
		var direction := Vector2(entrance.direction)
		var walk := direction * 200.0
		var approach := gate.global_position - direction * 100.0
		assert(gate.visible and player.test_move(Transform2D(0, approach), walk))
		player.global_position = approach
		for frame in range(3):
			await physics_frame
		assert(floor.active_encounter == entrance.a and gate.visible)
		var enemies := get_nodes_in_group("enemies")
		assert(enemies.size() > 1)
		for i in range(enemies.size() - 1):
			enemies[i].take_damage(1000)
		await physics_frame
		assert(gate.visible)
		enemies.back().take_damage(1000)
		await process_frame
		await physics_frame
		assert(not gate.visible and not player.test_move(Transform2D(0, approach), walk))
		var pickup: Node2D = floor.room_nodes[reward_room].get_children().filter(
			func(node: Node) -> bool: return node.is_in_group("item_pickups"))[0]
		assert(pickup.get("item").id == reward_id)
		player.global_position = pickup.global_position
		player.equipped_item = load("res://assets/items/shield.tres")
		assert(player.nearest_pickup() == pickup)
		player.collect_pickup(pickup)
		await process_frame
		var remaining := get_nodes_in_group("item_pickups").filter(
			func(node: Node) -> bool: return node.item.id != &"heal")
		if reward_id == &"spectral":
			assert(player.equipped_item.id == &"spectral")
			assert(remaining.size() == 1 and remaining[0].item.id == &"shield")
		else:
			assert(player.equipped_item.id == &"shield")
			assert(remaining.is_empty() and player.attack_range() == 320.0)
		var reward_position: Vector2 = player.global_position
		player.global_position = approach
		await physics_frame
		player.global_position = reward_position
		await physics_frame
		await physics_frame
		assert(floor.active_encounter == -1 and not gate.visible)
		assert(get_nodes_in_group("item_pickups").filter(
			func(node: Node) -> bool: return node.item.id != &"heal") == remaining)
		floor.queue_free()
		await process_frame
	return true
