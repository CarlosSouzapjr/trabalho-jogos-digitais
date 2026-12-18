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
	print("PASS: 200 seeds, montagem garantida, passagens e paredes físicas, câmera e descoberta.")
	quit()


func check_layout(layout: Dictionary) -> void:
	assert(not layout.is_empty())
	var rooms: Array = layout.rooms
	assert(rooms.size() >= 8 and rooms.size() <= 10)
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
