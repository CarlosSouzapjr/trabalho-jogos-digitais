extends RefCounted

const UNIT := Vector2(960, 640)
const WALL := 24.0
const OPENING := 160.0
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const SHAPES := {
	"start": [Vector2i.ZERO],
	"boss": [Vector2i.ZERO],
	"reward": [Vector2i.ZERO],
	"standard": [Vector2i.ZERO],
	"horizontal": [Vector2i.ZERO, Vector2i.RIGHT],
	"vertical": [Vector2i.ZERO, Vector2i.DOWN],
	"large": [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE],
	"l": [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN],
}


static func generate(floor_seed: int, max_attempts: int = 32, floor_number: int = 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = floor_seed
	var kinds: Array[String] = []
	var count := rng.randi_range(5, 7) + 3 * (maxi(1, floor_number) - 1)
	for i in range(count):
		kinds.append(roll_common_kind(rng))
	for attempt in range(max_attempts):
		var layout := assemble(kinds, rng, false)
		if not layout.is_empty():
			add_obstacles_and_passages(layout, rng)
			return layout
	var fallback := assemble(kinds, rng, true)
	add_obstacles_and_passages(fallback, rng)
	return fallback


static func roll_common_kind(rng: RandomNumberGenerator) -> String:
	# Por área, da menor para a maior: 60%, 25%, 10% e 5%.
	var roll := rng.randi_range(1, 100)
	if roll <= 60:
		return "standard"
	if roll <= 85:
		return "horizontal" if rng.randi_range(0, 1) == 0 else "vertical"
	if roll <= 95:
		return "l"
	return "large"


static func assemble(kinds: Array[String], rng: RandomNumberGenerator, fallback: bool) -> Dictionary:
	var rooms := [{"kind": "start", "cells": [Vector2i.ZERO]}]
	var occupied := {Vector2i.ZERO: 0}
	var passages: Array[Dictionary] = []
	var spine_count := kinds.size() - 2
	var order := kinds.slice(0, spine_count)
	order.append("boss")
	order.append_array(kinds.slice(spine_count))
	for kind in order:
		var index := rooms.size()
		var parents: Array[int] = [index - 1]
		var direction := Vector2i.ZERO
		if index > spine_count + 1:
			parents.clear()
			for parent in range(1, spine_count + 1):
				parents.append(parent)
			if fallback:
				direction = Vector2i.UP if index == spine_count + 2 else Vector2i.DOWN
		elif fallback:
			direction = Vector2i.RIGHT
		var shape: Array = SHAPES[kind].duplicate()
		if kind == "l" and not fallback:
			for turn in range(rng.randi_range(0, 3)):
				for i in range(shape.size()):
					var p: Vector2i = shape[i]
					shape[i] = Vector2i(1 - p.y, p.x)
		var options := placements(rooms, occupied, parents, shape, direction)
		if options.is_empty():
			return {}
		var option: Dictionary = options[0] if fallback else options[rng.randi_range(0, options.size() - 1)]
		rooms.append({"kind": kind, "cells": option.cells})
		for cell in option.cells:
			occupied[cell] = index
		passages.append({"a": option.parent, "b": index, "cell": option.cell, "direction": option.direction})
	var reward := place_reward(rooms, occupied, passages, rng, fallback)
	if reward == -1:
		return {}
	return {"rooms": rooms, "passages": passages, "occupied": occupied,
		"boss": spine_count + 1, "reward": reward}


static func place_reward(rooms: Array, occupied: Dictionary, passages: Array[Dictionary],
		rng: RandomNumberGenerator, fallback: bool) -> int:
	var options: Array[Dictionary] = []
	for cell: Vector2i in occupied:
		var parent: int = occupied[cell]
		if rooms[parent].kind in ["start", "boss"]:
			continue
		for direction in DIRECTIONS:
			if fallback and direction != Vector2i.UP:
				continue
			var target := cell + direction
			if occupied.has(target):
				continue
			var contacts := 0
			for side in DIRECTIONS:
				contacts += int(occupied.has(target + side))
			if contacts == 1:
				options.append({"a": parent, "b": rooms.size(), "cell": cell, "direction": direction})
	if options.is_empty():
		return -1
	var passage: Dictionary
	if fallback:
		# A ramificação superior sempre tem uma célula no ponto mais alto do andar.
		passage = options[0]
		for option in options:
			if option.cell.y < passage.cell.y:
				passage = option
	else:
		passage = options[rng.randi_range(0, options.size() - 1)]
	var index := rooms.size()
	var cell: Vector2i = passage.cell + passage.direction
	rooms.append({"kind": "reward", "cells": [cell]})
	occupied[cell] = index
	passages.append(passage)
	return index


static func placements(rooms: Array, occupied: Dictionary, parents: Array[int], shape: Array,
		preferred_direction: Vector2i) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for parent in parents:
		for cell: Vector2i in rooms[parent].cells:
			for direction in DIRECTIONS:
				if preferred_direction != Vector2i.ZERO and direction != preferred_direction:
					continue
				var neighbor := cell + direction
				if occupied.has(neighbor):
					continue
				for anchor: Vector2i in shape:
					if preferred_direction != Vector2i.ZERO and not is_facing_edge(shape, anchor, direction):
						continue
					var cells: Array[Vector2i] = []
					for offset: Vector2i in shape:
						var target := neighbor + offset - anchor
						if occupied.has(target):
							break
						cells.append(target)
					if cells.size() == shape.size():
						options.append({"parent": parent, "cell": cell, "direction": direction, "cells": cells})
	return options


static func is_facing_edge(shape: Array, anchor: Vector2i, direction: Vector2i) -> bool:
	for cell: Vector2i in shape:
		if Vector2(cell - anchor).dot(Vector2(direction)) < 0:
			return false
	return true


static func add_obstacles_and_passages(layout: Dictionary, rng: RandomNumberGenerator) -> void:
	var reserved := {}
	for passage: Dictionary in layout.passages:
		var cell: Vector2i = passage.cell
		var direction: Vector2i = passage.direction
		if direction.x + direction.y < 0:
			cell += direction
			direction = -direction
		reserved[edge_key(cell, direction)] = true

	var obstacles := {}
	var contacts: Array[Dictionary] = []
	for cell: Vector2i in layout.occupied:
		var room: int = layout.occupied[cell]
		var kind: String = layout.rooms[room].kind
		obstacles[cell] = []
		if kind not in ["start", "reward"] and (kind != "boss" or rng.randf() < 0.5):
			var offset := Vector2(192, 152) if rng.randf() < 0.5 else UNIT - Vector2(312, 232)
			obstacles[cell].append(Rect2(offset, Vector2(120, 80)))
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var other: int = layout.occupied.get(cell + direction, -1)
			if other >= 0 and room != other and not reserved.has(edge_key(cell, direction)):
				contacts.append({"a": room, "b": other, "cell": cell, "direction": direction})

	for contact in contacts:
		var boss_contact: bool = contact.a == layout.boss or contact.b == layout.boss
		if boss_contact or rng.randf() < 0.12:
			# Só as junções extras podem receber bloqueios. O caminho original fica livre.
			var block_other: bool = contact.b == layout.boss or contact.a == 0
			if not boss_contact and contact.a != 0 and contact.b != 0:
				block_other = rng.randf() < 0.5
			var cell: Vector2i = contact.cell
			var direction: Vector2i = contact.direction
			var blocker_cell := cell + direction if block_other else cell
			var face := -direction if block_other else direction
			obstacles[blocker_cell].append(door_approach(face))

	for contact in contacts:
		var cell: Vector2i = contact.cell
		var direction: Vector2i = contact.direction
		var other := cell + direction
		if not is_blocked(obstacles[cell], direction) and not is_blocked(obstacles[other], -direction):
			layout.passages.append(contact)
	layout.obstacles = obstacles


static func edge_key(cell: Vector2i, direction: Vector2i) -> Vector4i:
	return Vector4i(cell.x, cell.y, direction.x, direction.y)


static func door_approach(direction: Vector2i) -> Rect2:
	var normal := Vector2(direction)
	var tangent := normal.abs().orthogonal().abs()
	var depth := 56.0
	var dimensions := normal.abs() * depth + tangent * OPENING
	var center := (Vector2.ONE + normal) * UNIT / 2.0 - normal * (WALL + depth / 2.0)
	return Rect2(center - dimensions / 2.0, dimensions)


static func is_blocked(obstacles: Array, direction: Vector2i) -> bool:
	var approach := door_approach(direction)
	for obstacle: Rect2 in obstacles:
		if obstacle.intersects(approach):
			return true
	return false
