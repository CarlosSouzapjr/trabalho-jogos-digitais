extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	var encounter = stage.get_node("LargeRoomEncounter")
	var player = stage.get_node("Player")
	var enemies = encounter.enemies.get_children()
	var bounds := Rect2(stage.get_node("Rooms/Large").position, Vector2(1920,1280))
	assert(enemies.size() == 5)
	var types := {}
	for enemy in enemies:
		types[enemy.get_script().resource_path] = true
		assert(bounds.grow(-48).has_point(enemy.global_position))
		assert(enemy.target == player and not enemy.can_process())
		for other in enemies:
			if enemy != other: assert(enemy.position.distance_to(other.position) > 450)
	assert(types.size() == 5)
	await encounter.get_node("Navigation").navigation_baked
	assert(encounter.get_node("Navigation").navigation_polygon.get_vertices().size() > 0)
	var chaser = encounter.get_node("Enemies/Chaser")
	var start: Vector2 = chaser.global_position
	player.position = Vector2(600,1000)
	for i in range(35): await physics_frame
	assert(encounter.encounter_active and chaser.can_process())
	assert(chaser.global_position.distance_to(start) > 1, "Perseguidor deve navegar na sala grande")
	player.position = Vector2(480,320)
	await physics_frame
	await physics_frame
	assert(not encounter.encounter_active)
	start = chaser.global_position
	for i in range(10): await physics_frame
	assert(chaser.global_position == start)
	for enemy in enemies: assert(bounds.has_point(enemy.global_position))
	stage.queue_free()
	await process_frame
	assert(await check_air_and_ground_routes())
	print("PASS: cinco tipos separados na sala inferior, navegação, ativação na entrada e pausa na saída.")
	quit()


func check_air_and_ground_routes() -> bool:
	var stage := load("res://scenes/enemies/enemy_test_room.tscn").instantiate() as Node2D
	root.add_child(stage)
	var region := stage.get_node("EnemyNavigationRegion") as EnemyNavigationRegion
	await region.navigation_baked
	var shooter := stage.get_node("Enemies/Shooter") as Shooter
	var flyer := stage.get_node("Enemies/FlyerLeft") as Flyer
	assert(shooter.navigation_region == region and flyer.navigation_region == region)
	var ground := shooter.navigation_map()
	var air := flyer.navigation_map(true)
	var start := Vector2(390, 245)
	var end := Vector2(530, 245)
	var walking := PackedVector2Array()
	var flying := PackedVector2Array()
	for _frame in range(60):
		await physics_frame
		if NavigationServer2D.map_get_iteration_id(ground) == 0 or NavigationServer2D.map_get_iteration_id(air) == 0:
			continue
		walking = NavigationServer2D.map_get_path(ground, start, end, true)
		flying = NavigationServer2D.map_get_path(air, start, end, true)
		if not walking.is_empty() and not flying.is_empty():
			break
	assert(ground != air)
	assert(walking.size() > 2, "A rota terrestre deve contornar o obstáculo interno: %s" % [walking])
	assert(flying.size() == 2, "O Flyer deve atravessar o mesmo trecho sem contornar o obstáculo: %s" % [flying])
	print("PASS: mapas diferentes para movimento aéreo e terrestre no corredor de testes.")
	stage.queue_free()
	await process_frame
	return true
