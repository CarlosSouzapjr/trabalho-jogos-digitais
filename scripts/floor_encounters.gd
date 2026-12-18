extends RefCounted

const Generator := preload("res://scripts/floor_generator.gd")
const ENEMIES: Array[PackedScene] = [
	preload("res://scenes/enemies/chaser.tscn"),
	preload("res://scenes/enemies/flyer.tscn"),
	preload("res://scenes/enemies/shooter.tscn"),
	preload("res://scenes/enemies/hopper.tscn"),
	preload("res://scenes/enemies/charger.tscn"),
]
const ENEMY_WEIGHTS := [35.0, 25.0, 18.0, 13.0, 9.0]
const CHASER := 0
const SHOOTER := 2
const GRID := 80
const BORDER := 96
const SPACING := 96.0
const OBSTACLE_MARGIN := 32.0
const DOOR_DEPTH := 160.0
const ENEMIES_PER_CELL := Vector2i(5, 6)


static func generate(layout: Dictionary, floor_seed: int, open_edges: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = floor_seed ^ 0x5EEDC0DE
	var weights := PackedFloat32Array(ENEMY_WEIGHTS)
	var encounters := {}
	for id in range(layout.rooms.size()):
		var room: Dictionary = layout.rooms[id]
		if room.kind in ["start", "boss", "reward"]:
			continue
		var cell_count: int = room.cells.size()
		var limits := ENEMIES_PER_CELL * cell_count
		var count := rng.randi_range(limits.x, limits.y)
		var candidates: Array[Array] = []
		for cell: Vector2i in room.cells:
			var positions := cell_positions(cell, layout.obstacles[cell], open_edges)
			shuffle(positions, rng)
			candidates.append(positions)
		shuffle(candidates, rng)
		var spawns: Array[Dictionary] = []
		while spawns.size() < count and not candidates.is_empty():
			var positions: Array = candidates.pop_front()
			while not positions.is_empty():
				var position: Vector2 = positions.pop_back()
				if is_separated(position, spawns):
					spawns.append({"position": position, "kind": rng.rand_weighted(weights)})
					break
			if not positions.is_empty():
				candidates.append(positions)
		encounters[id] = spawns
	return encounters


static func cell_positions(cell: Vector2i, obstacles: Array, open_edges: Dictionary) -> Array[Vector2]:
	var reserved: Array[Rect2] = []
	for obstacle: Rect2 in obstacles:
		reserved.append(obstacle.grow(OBSTACLE_MARGIN))
	for direction in Generator.DIRECTIONS:
		if open_edges.has(Generator.edge_key(cell, direction)):
			reserved.append(entrance_area(direction))
	var positions: Array[Vector2] = []
	for x in range(BORDER, int(Generator.UNIT.x) - BORDER + 1, GRID):
		for y in range(BORDER, int(Generator.UNIT.y) - BORDER + 1, GRID):
			var position := Vector2(x, y)
			var available := true
			for area in reserved:
				if area.has_point(position):
					available = false
					break
			if available:
				positions.append(Vector2(cell) * Generator.UNIT + position)
	return positions


static func entrance_area(direction: Vector2i) -> Rect2:
	var normal := Vector2(direction)
	var tangent := normal.orthogonal().abs()
	var boundary := (Vector2.ONE + normal) * Generator.UNIT / 2.0
	var center := boundary - normal * DOOR_DEPTH / 2.0
	var size := normal.abs() * DOOR_DEPTH + tangent * (Generator.OPENING + 2 * OBSTACLE_MARGIN)
	return Rect2(center - size / 2.0, size)


static func is_separated(position: Vector2, spawns: Array[Dictionary]) -> bool:
	for spawn in spawns:
		if position.distance_squared_to(spawn.position) < SPACING * SPACING:
			return false
	return true


static func shuffle(values: Array, rng: RandomNumberGenerator) -> void:
	for i in range(values.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var value = values[i]
		values[i] = values[other]
		values[other] = value
