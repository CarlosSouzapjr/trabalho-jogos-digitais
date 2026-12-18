extends SceneTree

const Generator := preload("res://scripts/floor_generator.gd")


func _initialize() -> void:
	call_deferred("run_tests")


func run_tests() -> void:
	var orientations := {}
	var has_missing_format := false
	var has_extra_passages := false
	var has_blocked_contact := false
	var has_multiple_doors := false
	var rooms_by_area := [0, 0, 0, 0, 0]
	for floor_seed in range(200):
		var layout := Generator.generate(floor_seed)
		assert(layout == Generator.generate(floor_seed), "A seed deve reproduzir o andar")
		check_layout(layout)
		check_layout(Generator.generate(floor_seed, 0))
		has_extra_passages = has_extra_passages or layout.passages.size() > layout.rooms.size() - 1
		var doors_per_pair := {}
		for passage: Dictionary in layout.passages:
			var pair := Vector2i(mini(passage.a, passage.b), maxi(passage.a, passage.b))
			has_multiple_doors = has_multiple_doors or doors_per_pair.has(pair)
			doors_per_pair[pair] = true
		for cell: Vector2i in layout.occupied:
			for direction: Vector2i in Generator.DIRECTIONS:
				var neighbor: int = layout.occupied.get(cell + direction, -1)
				if neighbor >= 0 and neighbor != layout.occupied[cell]:
					has_blocked_contact = has_blocked_contact or Generator.is_blocked(layout.obstacles[cell], direction)
		var formats := {}
		for room: Dictionary in layout.rooms:
			formats[room.kind] = true
			if room.kind not in ["start", "boss", "reward"]:
				rooms_by_area[room.cells.size()] += 1
			if room.kind == "l":
				var corner: Vector2i = room.cells[0].min(room.cells[1]).min(room.cells[2])
				for offset: Vector2i in Generator.SHAPES.large:
					if not room.cells.has(corner + offset):
						orientations[offset] = true
		has_missing_format = has_missing_format or formats.size() < Generator.SHAPES.size()
	assert(orientations.size() == 4)
	assert(has_missing_format)
	assert(has_extra_passages and has_blocked_contact and has_multiple_doors)
	for area in range(1, 4):
		assert(rooms_by_area[area] > rooms_by_area[area + 1])
	assert(rooms_by_area[4] > 0)

	var stage = load("res://scenes/generated_floor.tscn").instantiate()
	stage.floor_seed = 42
	root.add_child(stage)
	await physics_frame
	await physics_frame
	var map = stage.get_node("Instructions/Minimap")
	assert(map.visited.size() == 1 and map.visited.has(stage.room_nodes[0]))
	var revealed := {0: true}
	var player: CharacterBody2D = stage.get_node("Player")
	var open_edges := {}
	for passage: Dictionary in stage.layout.passages:
		var cell: Vector2i = passage.cell
		var direction: Vector2i = passage.direction
		var center := (Vector2(cell) + Vector2.ONE / 2.0) * Generator.UNIT
		if passage.a == 0:
			revealed[passage.b] = true
		elif passage.b == 0:
			revealed[passage.a] = true
		var blocked := player.test_move(Transform2D(0, center), Vector2(direction) * Generator.UNIT)
		assert(blocked == (passage.b == stage.layout.reward))
		open_edges[Vector4i(cell.x, cell.y, direction.x, direction.y)] = true
		cell += direction
		open_edges[Vector4i(cell.x, cell.y, -direction.x, -direction.y)] = true
	for id in range(stage.room_nodes.size()):
		assert(map.discovered.has(stage.room_nodes[id]) == revealed.has(id))
	for cell: Vector2i in stage.layout.occupied:
		for direction: Vector2i in Generator.DIRECTIONS:
			var same_room: bool = stage.layout.occupied.get(cell + direction, -1) == stage.layout.occupied[cell]
			if same_room or open_edges.has(Vector4i(cell.x, cell.y, direction.x, direction.y)):
				continue
			var boundary := Vector2(cell) + (Vector2.ONE + Vector2(direction)) / 2.0
			var center := boundary * Generator.UNIT
			assert(player.test_move(Transform2D(0, center - Vector2(direction) * 100),
				Vector2(direction) * 200), "Perímetro precisa de uma parede quando não há passagem")

	for id in range(stage.room_nodes.size()):
		for cell: Vector2i in stage.layout.rooms[id].cells:
			player.position = (Vector2(cell) + Vector2(0.5, 0.5)) * Generator.UNIT
			stage.update_active_room()
			map.update_discovery()
			assert(stage.active_room == stage.room_nodes[id])
			assert(map.discovered.has(stage.active_room))
			var focus: Vector2 = stage.camera_target()
			var camera_cell := Vector2i((focus / Generator.UNIT).floor())
			assert(stage.layout.rooms[id].cells.has(camera_cell))
	assert(map.discovered.size() == stage.layout.rooms.size())
	assert(map.visited.size() == stage.layout.rooms.size())
	assert(await check_progression(stage, player, map))
	print("PASS: 200 seeds, montagem garantida, passagens e paredes físicas, câmera e descoberta.")
	quit()


func check_progression(stage, player, map) -> bool:
	player.equipped_item = load("res://assets/items/shield.tres")
	player.set_health(4)
	player.set_physics_process(false)
	assert(stage.boss_scene_for_floor(1) == preload("res://scenes/enemies/bosses/minotaur.tscn"))
	assert(stage.boss_scene_for_floor(2) == preload("res://scenes/enemies/bosses/lich.tscn"))
	assert(stage.boss_scene_for_floor(3) == preload("res://scenes/enemies/bosses/elder_treant.tscn"))

	for floor in range(1, 4):
		assert(stage.floor_number == floor)
		var path_prefix: String = ["res://assets/dungeon/", "res://assets/winter/", "res://assets/forest/"][floor - 1]
		var tiles: TileMapLayer = stage.room_nodes[0].get_node("FloorTiles")
		assert(tiles.tile_set.resource_path.begins_with(path_prefix))
		var boss_room: Node2D = stage.room_nodes[stage.layout.boss]
		assert(not boss_room.has_node("FloorExit"))
		player.global_position = boss_room.to_global(Generator.UNIT / 2.0)
		for _frame in range(20):
			await physics_frame
			if is_instance_valid(stage.active_boss):
				break
		assert(stage.boss_spawned and not stage.boss_defeated)
		assert(stage.active_encounter == stage.layout.boss)
		assert(regular_rewards().size() == 1)
		var boss: Enemy = stage.active_boss
		assert(boss.has_node("Shadow") or boss.has_node("Visual/Shadow"))
		var bar := boss.get_node("BossHUD/HealthBar") as TextureProgressBar
		assert(bar != null and bar.max_value == boss.max_health and bar.value == boss.current_health)
		assert(bar.texture_progress.resource_path.ends_with("bar_fill_hp.png"))
		boss.take_damage(1)
		assert(bar.value == boss.current_health and bar.value < bar.max_value)
		match floor:
			1: assert(boss is Minotaur)
			2: assert(boss is Lich)
			3: assert(boss is ElderTreant)

		var summoned: Enemy
		if boss is Lich:
			var lich := boss as Lich
			lich.summon_positions = lich._find_positions(1, Lich.SUMMON_RADIUS, 125.0, 65.0)
			assert(lich.summon_positions.size() == 1)
			lich._summon_enemies()
			summoned = lich.summoned_enemies[0]
			assert(summoned.get_node("DungeonSprite").art.resource_path.begins_with(path_prefix))
			assert(stage.enemies_remaining == 2)
		force_heal_drop(stage.heal_drop_rng, stage.BOSS_HEAL_DROP_CHANCE)
		boss.take_damage(1000.0)
		await process_frame
		await physics_frame
		assert(heal_drops_in(boss_room).size() == 1)
		if floor == 2:
			assert(is_instance_valid(summoned), "A invocação deve permanecer viva após a morte do Lich.")
			assert(summoned.is_physics_processing() and stage.enemies_remaining == 1)
			assert(stage.boss_defeated and stage.active_encounter == stage.layout.boss)
			assert(not boss_room.has_node("FloorExit"))
			assert(regular_rewards().size() == 1)
			for door: StaticBody2D in stage.room_doors[stage.layout.boss]:
				assert(not (door.get_child(0) as CollisionShape2D).disabled)
			summoned.take_damage(1000.0)
			await process_frame
			await physics_frame

		assert(stage.boss_defeated and stage.active_encounter == -1)
		assert(boss_room.get_children().any(func(node: Node) -> bool: return node.is_in_group("death_animations")))
		assert(stage.cleared_rooms.has(stage.layout.boss))
		assert(regular_rewards().size() == 2)
		var boss_pickups := regular_rewards().filter(
			func(pickup: Node) -> bool: return pickup.get_parent() == boss_room)
		assert(boss_pickups.size() == 1 and boss_pickups[0].get("item") != null)

		var previous_rooms: int = stage.layout.rooms.size()
		var previous_seed: int = stage.floor_seed
		var exit: Area2D = boss_room.get_node("FloorExit")
		player.global_position = exit.global_position
		for _frame in range(4):
			await physics_frame
		assert(stage.floor_number == floor and is_instance_valid(exit))
		assert(not stage.changing_floor)
		assert(stage.try_use_floor_exit())
		if floor == 3:
			for _frame in range(5):
				await physics_frame
			assert(stage.floor_number == 3 and stage.floor_seed == previous_seed)
			assert(not is_instance_valid(exit) and stage.room_label.text.contains("VITÓRIA"))
			assert(regular_rewards().size() == 2)
			break

		for _frame in range(20):
			await physics_frame
			if stage.floor_number == floor + 1:
				break
		assert(stage.floor_number == floor + 1 and stage.floor_seed != previous_seed)
		assert(stage.layout.rooms.size() > previous_rooms)
		assert(player.position.is_equal_approx(Generator.UNIT / 2.0))
		assert(player.current_health == 4 and player.equipped_item.id == &"shield")
		assert(map.visited.size() == 1 and map.visited.has(stage.room_nodes[0]))
		assert(get_nodes_in_group("item_pickups").size() == 1)
		check_layout(stage.layout, floor + 1)

		var first_room: Vector2i = stage.layout.rooms[1].cells[0]
		player.global_position = (Vector2(first_room) + Vector2.ONE / 2.0) * Generator.UNIT
		for _frame in range(12):
			await physics_frame
			if stage.active_encounter == 1:
				break
		assert(stage.active_encounter == 1, "A primeira sala comum do novo andar deve iniciar o encontro.")
		var enemies := get_nodes_in_group("enemies")
		assert(enemies.size() == stage.encounter_spawns[1].size())
		force_heal_drop(stage.heal_drop_rng, stage.HEAL_DROP_CHANCE)
		var expected_prefix := "res://assets/winter/" if floor == 1 else "res://assets/forest/"
		for enemy: Enemy in enemies:
			var art: Resource = enemy.find_child("DungeonSprite", true, false).get("art")
			assert(art.resource_path.begins_with(expected_prefix))
			enemy.take_damage(1000.0)
		await process_frame
		await physics_frame
		assert(stage.active_encounter == -1 and stage.cleared_rooms.has(1))
		var drops := heal_drops_in(stage.room_nodes[1])
		assert(not drops.is_empty())
		player.global_position = drops[0].global_position
		player.set_health(4)
		assert(player.nearest_pickup() == drops[0])
		player.collect_pickup(drops[0])
		assert(player.current_health == 6)
		player.set_health(4)

	for floor_seed in range(20):
		check_layout(Generator.generate(floor_seed, 0, 6), 6)
	print("PASS: três bosses, invocados bloqueando a saída, recompensa única e vitória no terceiro andar.")
	return true


func regular_rewards() -> Array:
	return get_nodes_in_group("item_pickups").filter(func(node: Node) -> bool: return node.item.id != &"heal")


func heal_drops_in(room: Node2D) -> Array:
	return get_nodes_in_group("item_pickups").filter(
		func(node: Node) -> bool: return node.get_parent() == room and node.item.id == &"heal")


func force_heal_drop(rng: RandomNumberGenerator, chance: float) -> void:
	for seed_value in range(1000):
		rng.seed = seed_value
		if rng.randf() < chance:
			rng.seed = seed_value
			return
	assert(false, "Nenhuma seed de teste gerou uma cura.")


func check_layout(layout: Dictionary, floor_number: int = 1) -> void:
	assert(not layout.is_empty())
	var rooms: Array = layout.rooms
	var extra_rooms := 3 * (floor_number - 1)
	assert(rooms.size() >= 8 + extra_rooms and rooms.size() <= 10 + extra_rooms)
	assert(rooms[0].kind == "start" and rooms[0].cells == [Vector2i.ZERO])
	assert(rooms[layout.boss].kind == "boss" and rooms[layout.boss].cells.size() == 1)
	assert(rooms[layout.reward].kind == "reward" and rooms[layout.reward].cells.size() == 1)
	var kinds := {}
	var cells := {}
	for id in range(rooms.size()):
		var room: Dictionary = rooms[id]
		kinds[room.kind] = kinds.get(room.kind, 0) + 1
		assert(room.cells.size() == Generator.SHAPES[room.kind].size())
		for cell: Vector2i in room.cells:
			assert(not cells.has(cell), "Salas não podem ocupar a mesma célula")
			cells[cell] = id
	assert(cells == layout.occupied)
	assert(kinds.start == 1 and kinds.boss == 1 and kinds.reward == 1)

	var adjacency := {}
	var open_edges := {}
	for id in range(rooms.size()):
		adjacency[id] = []
	for passage: Dictionary in layout.passages:
		assert(Generator.DIRECTIONS.has(passage.direction))
		assert(cells[passage.cell] == passage.a)
		assert(cells[passage.cell + passage.direction] == passage.b)
		var cell: Vector2i = passage.cell
		var direction: Vector2i = passage.direction
		assert(not open_edges.has(Generator.edge_key(cell, direction)))
		open_edges[Generator.edge_key(cell, direction)] = true
		open_edges[Generator.edge_key(cell + direction, -direction)] = true
		adjacency[passage.a].append(passage.b)
		adjacency[passage.b].append(passage.a)
	assert(layout.passages.size() >= rooms.size() - 1)
	assert(adjacency[layout.boss].size() == 1)
	assert(adjacency[layout.reward].size() == 1)
	var reward_neighbor: int = adjacency[layout.reward][0]
	assert(rooms[reward_neighbor].kind not in ["start", "boss", "reward"])
	var reward_cell: Vector2i = rooms[layout.reward].cells[0]
	assert(layout.obstacles[reward_cell].is_empty())
	var reward_contacts := 0
	for direction in Generator.DIRECTIONS:
		reward_contacts += int(cells.has(reward_cell + direction))
	assert(reward_contacts == 1)
	assert(layout.obstacles[Vector2i.ZERO].is_empty())
	for cell: Vector2i in cells:
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor := cell + direction
			if not cells.has(neighbor) or cells[neighbor] == cells[cell]:
				continue
			var free := not Generator.is_blocked(layout.obstacles[cell], direction)
			free = free and not Generator.is_blocked(layout.obstacles[neighbor], -direction)
			assert(open_edges.has(Generator.edge_key(cell, direction)) == free)
	var distance := {0: 0}
	var frontier: Array[int] = [0]
	while not frontier.is_empty():
		var id: int = frontier.pop_front()
		for neighbor: int in adjacency[id]:
			if not distance.has(neighbor):
				distance[neighbor] = distance[id] + 1
				frontier.append(neighbor)
	assert(distance.size() == rooms.size())
	assert(distance[layout.boss] > 1)
