extends SceneTree

const Generator := preload("res://scripts/floor_generator.gd")
const Encounters := preload("res://scripts/floor_encounters.gd")


func _initialize() -> void:
	call_deferred("run_tests")


func run_tests() -> void:
	var double_door_case := {}
	var l_case := {}
	var kinds := {}
	for floor_seed in range(200):
		var layout := Generator.generate(floor_seed)
		var edges := {}
		var pairs := {}
		for passage: Dictionary in layout.passages:
			var cell: Vector2i = passage.cell
			var direction: Vector2i = passage.direction
			edges[Generator.edge_key(cell, direction)] = true
			edges[Generator.edge_key(cell + direction, -direction)] = true
			var pair := Vector2i(mini(passage.a, passage.b), maxi(passage.a, passage.b))
			pairs[pair] = pairs.get(pair, 0) + 1
		var encounters := Encounters.generate(layout, floor_seed, edges)
		assert(encounters == Encounters.generate(layout, floor_seed, edges))
		assert(encounters.size() == layout.rooms.size() - 3)
		assert(not encounters.has(0) and not encounters.has(layout.boss) and not encounters.has(layout.reward))
		for id: int in encounters:
			var cells: Array = layout.rooms[id].cells
			var spawns: Array = encounters[id]
			var occupied_cells := {}
			assert(spawns.size() >= 5 * cells.size() and spawns.size() <= 6 * cells.size())
			for i in range(spawns.size()):
				var spawn: Dictionary = spawns[i]
				var cell := Vector2i((spawn.position / Generator.UNIT).floor())
				assert(cells.has(cell))
				occupied_cells[cell] = true
				kinds[spawn.kind] = kinds.get(spawn.kind, 0) + 1
				var local: Vector2 = spawn.position - Vector2(cell) * Generator.UNIT
				assert(Rect2(Vector2.ONE * 96, Generator.UNIT - Vector2.ONE * 192).grow(0.1).has_point(local))
				for obstacle: Rect2 in layout.obstacles[cell]:
					assert(not obstacle.grow(32).has_point(local))
				for direction in Generator.DIRECTIONS:
					if edges.has(Generator.edge_key(cell, direction)):
						assert(not Encounters.entrance_area(direction).has_point(local))
				for previous in range(i):
					assert(spawn.position.distance_to(spawns[previous].position) >= 96)
				if l_case.is_empty() and layout.rooms[id].kind == "l" and spawn.kind == Encounters.CHASER:
					l_case = {"seed": floor_seed, "room": id}
			assert(occupied_cells.size() == cells.size())
		for passage: Dictionary in layout.passages:
			var pair := Vector2i(mini(passage.a, passage.b), maxi(passage.a, passage.b))
			if double_door_case.is_empty() and pairs[pair] > 1 and encounters.get(passage.b, []).size() > 1:
				double_door_case = {"seed": floor_seed, "passage": passage}

	assert(kinds.size() == Encounters.ENEMIES.size())
	for kind in range(1, Encounters.ENEMIES.size()):
		assert(kinds[kind - 1] > kinds[kind])
	assert(not double_door_case.is_empty() and not l_case.is_empty())
	assert(await check_doors(double_door_case, false))
	assert(await check_doors(double_door_case, true))
	assert(await check_navigation(l_case))
	print("PASS: 200 seeds, posições seguras, portas múltiplas, entrada com dash, revisita e navegação em L.")
	quit()


func check_doors(scenario: Dictionary, dash: bool) -> bool:
	var stage = load("res://scenes/generated_floor.tscn").instantiate()
	stage.floor_seed = scenario.seed
	root.add_child(stage)
	var player = stage.get_node("Player")
	for i in range(5):
		await physics_frame
	assert(get_nodes_in_group("enemies").is_empty())

	var passage: Dictionary = scenario.passage
	var direction := Vector2(passage.direction)
	var edge := (Vector2(passage.cell) + (Vector2.ONE + direction) / 2.0) * Generator.UNIT
	var id: int = passage.b
	stage.cleared_rooms[passage.a] = true
	player.position = edge + direction * 10.0
	await physics_frame
	await physics_frame
	assert(stage.active_encounter == -1, "O corpo ainda ocupa a abertura")
	player.position = edge - direction * 65.0
	if dash:
		player.equipped_item = load("res://assets/items/dash.tres")
		player.facing_direction = direction
		player.start_dash()
	else:
		var action: StringName = {Vector2.UP: &"move_up", Vector2.DOWN: &"move_down",
			Vector2.LEFT: &"move_left", Vector2.RIGHT: &"move_right"}[direction]
		Input.action_press(action)
		for frame in range(30):
			await physics_frame
			if stage.active_encounter == id:
				break
		Input.action_release(action)
	for frame in range(25):
		await physics_frame
		if stage.active_encounter == id:
			break
	assert(stage.active_encounter == id and stage.room_doors[id].size() >= 2)
	assert((player.position - edge).dot(direction) >= 44.0)
	for door: StaticBody2D in stage.room_doors[id]:
		assert(door.visible and not door.get_child(0).disabled)
	assert(player.test_move(Transform2D(0, edge + direction * 100), -direction * 200))

	var enemies := get_nodes_in_group("enemies")
	assert(enemies.size() > 1)
	var projectile := preload("res://scenes/enemies/enemy_projectile.tscn").instantiate()
	stage.encounter_contents.add_child(projectile)
	(enemies.pop_back() as Enemy).take_damage(1000)
	await physics_frame
	assert(stage.active_encounter == id and is_instance_valid(projectile))
	for enemy: Enemy in enemies:
		enemy.take_damage(1000)
	await process_frame
	await physics_frame
	assert(stage.active_encounter == -1 and stage.cleared_rooms.has(id))
	assert(not is_instance_valid(projectile))
	for door: StaticBody2D in stage.room_doors[id]:
		assert(not door.visible and door.get_child(0).disabled)
	assert(not player.test_move(Transform2D(0, edge + direction * 100), -direction * 200))
	player.position = edge - direction * 100
	await physics_frame
	player.position = edge + direction * 100
	await physics_frame
	await physics_frame
	assert(stage.active_encounter == -1 and get_nodes_in_group("enemies").is_empty())
	stage.queue_free()
	await process_frame
	return true


func check_navigation(scenario: Dictionary) -> bool:
	var stage = load("res://scenes/generated_floor.tscn").instantiate()
	stage.floor_seed = scenario.seed
	root.add_child(stage)
	var id: int = scenario.room
	var cells: Array = stage.layout.rooms[id].cells
	var tips: Array[Vector2i] = []
	for cell: Vector2i in cells:
		var adjacent := 0
		for direction in Generator.DIRECTIONS:
			adjacent += int(cells.has(cell + direction))
		if adjacent == 1:
			tips.append(cell)
	var player: CharacterBody2D = stage.get_node("Player")
	player.position = (Vector2(tips[0]) + Vector2.ONE / 2.0) * Generator.UNIT
	for frame in range(12):
		await physics_frame
		if stage.active_encounter == id:
			break
	assert(stage.active_encounter == id)
	var chaser: Chaser
	for enemy: Enemy in get_nodes_in_group("enemies"):
		if chaser == null and enemy is Chaser:
			chaser = enemy
		else:
			enemy.take_damage(1000)
	assert(chaser != null)
	chaser.global_position = (Vector2(tips[1]) + Vector2.ONE / 2.0) * Generator.UNIT
	var start := chaser.global_position
	for frame in range(60):
		await physics_frame
	assert(chaser.navigation_agent.is_target_reachable())
	assert(chaser.navigation_agent.get_current_navigation_path().size() > 2)
	assert(chaser.global_position.distance_to(start) > 30.0)
	var current_cell := Vector2i((chaser.global_position / Generator.UNIT).floor())
	assert(cells.has(current_cell))
	stage.queue_free()
	await process_frame
	return true
