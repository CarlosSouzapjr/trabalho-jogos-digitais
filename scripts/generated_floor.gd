extends "res://scripts/test_room.gd"

const Generator := preload("res://scripts/floor_generator.gd")
const UNIT := Generator.UNIT
const WALL := Generator.WALL
const OPENING := Generator.OPENING
const TITLES := {
	"start": "SALA INICIAL",
	"standard": "SALA COMUM",
	"horizontal": "SALA HORIZONTAL",
	"vertical": "SALA VERTICAL",
	"large": "SALA GRANDE",
	"l": "SALA EM L",
	"boss": "SALA DO BOSS",
}

@export var floor_seed: int = 0

var layout: Dictionary
var room_nodes: Array[Node2D] = []
var camera_regions: Array[Rect2] = []


func _ready() -> void:
	if floor_seed == 0:
		floor_seed = randi()
	layout = Generator.generate(floor_seed)
	build_floor()
	player.position = UNIT / 2.0
	super._ready()
	$Instructions/Minimap.build_map()
	$Instructions/Minimap.update_discovery()


func build_floor() -> void:
	var open_edges := {}
	for passage: Dictionary in layout.passages:
		var cell: Vector2i = passage.cell
		var direction: Vector2i = passage.direction
		open_edges[Generator.edge_key(cell, direction)] = true
		var other := cell + direction
		open_edges[Generator.edge_key(other, -direction)] = true

	for data: Dictionary in layout.rooms:
		var room := Node2D.new()
		room.name = "Room%d" % room_nodes.size()
		var bounds := Rect2i(data.cells[0], Vector2i.ONE)
		for cell: Vector2i in data.cells:
			bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
		room.position = Vector2(bounds.position) * UNIT
		room.set_meta("size", Vector2(bounds.size) * UNIT)
		room.set_meta("title", TITLES[data.kind])
		room.set_meta("kind", data.kind)
		var local_cells: Array[Vector2i] = []
		for cell: Vector2i in data.cells:
			local_cells.append(cell - bounds.position)
			build_cell(room, cell, bounds.position, data.kind, open_edges)
		room.set_meta("map_cells", local_cells)
		rooms.add_child(room)
		room_nodes.append(room)

	for passage: Dictionary in layout.passages:
		var source := room_nodes[passage.a]
		var target := room_nodes[passage.b]
		var edge := Vector2(passage.cell) + (Vector2.ONE + Vector2(passage.direction)) / 2.0
		var passages: Dictionary = source.get_meta("map_passages", {})
		var offsets: Array = passages.get(String(target.name), [])
		offsets.append(edge - source.position / UNIT)
		passages[String(target.name)] = offsets
		source.set_meta("map_passages", passages)


func build_cell(room: Node2D, cell: Vector2i, origin: Vector2i, kind: String,
		open_edges: Dictionary) -> void:
	var corner := Vector2(cell - origin) * UNIT
	var floor_color := Color(0.12, 0.15, 0.20)
	if kind == "start":
		floor_color = Color(0.12, 0.19, 0.21)
	elif kind == "boss":
		floor_color = Color(0.24, 0.13, 0.17)
	add_rectangle(room, Rect2(corner, UNIT), floor_color)
	var grid_color := floor_color.lightened(0.07)
	for x in range(0, int(UNIT.x), 160):
		add_rectangle(room, Rect2(corner + Vector2(x, 0), Vector2(2, UNIT.y)), grid_color)
	for y in range(0, int(UNIT.y), 160):
		add_rectangle(room, Rect2(corner + Vector2(0, y), Vector2(UNIT.x, 2)), grid_color)

	for direction: Vector2i in Generator.DIRECTIONS:
		if layout.occupied.get(cell + direction, -1) == layout.occupied[cell]:
			continue
		var opening := open_edges.has(Generator.edge_key(cell, direction))
		build_wall(room, corner, direction, opening)

	for obstacle: Rect2 in layout.obstacles[cell]:
		add_solid(room, Rect2(corner + obstacle.position, obstacle.size), Color(0.32, 0.37, 0.44), 4)


func build_wall(room: Node2D, corner: Vector2, direction: Vector2i, opening: bool) -> void:
	var across := Vector2.DOWN if direction.x != 0 else Vector2.RIGHT
	var inward := Vector2(abs(direction.x), abs(direction.y))
	var length := across.dot(UNIT)
	var edge := corner
	if direction.x > 0 or direction.y > 0:
		edge += inward * (UNIT - Vector2.ONE * WALL)
	var segment := (length - OPENING) / 2.0 if opening else length
	var dimensions := across * segment + inward * WALL
	var wall_color := Color(0.29, 0.34, 0.41)
	add_solid(room, Rect2(edge, dimensions), wall_color)
	if opening:
		add_solid(room, Rect2(edge + across * (segment + OPENING), dimensions), wall_color)
		add_rectangle(room, Rect2(edge + across * segment, across * OPENING + inward * WALL),
			Color(0.21, 0.31, 0.35))


func add_rectangle(parent: Node2D, rect: Rect2, color: Color) -> void:
	var polygon := Polygon2D.new()
	polygon.position = rect.position
	polygon.color = color
	polygon.polygon = PackedVector2Array([Vector2.ZERO, Vector2(rect.size.x, 0),
		rect.size, Vector2(0, rect.size.y)])
	parent.add_child(polygon)


func add_solid(parent: Node2D, rect: Rect2, color: Color, layer: int = 1) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	add_rectangle(body, Rect2(-rect.size / 2.0, rect.size), color)
	parent.add_child(body)


func update_active_room() -> void:
	var local_player := rooms.to_local(player.global_position)
	var cell := Vector2i((local_player / UNIT).floor())
	var id: int = layout.occupied.get(cell, -1)
	if id < 0:
		return
	if active_room != room_nodes[id]:
		active_room = room_nodes[id]
		transitioning = true
		room_label.text = active_room.get_meta("title")
	var size_in_cells: Vector2 = active_room.get_meta("size") / UNIT
	var cells: Array = layout.rooms[id].cells
	camera_regions.clear()
	if cells.size() == int(size_in_cells.x * size_in_cells.y):
		camera_regions.append(Rect2(active_room.global_position, size_in_cells * UNIT))
		return
	for direction: Vector2i in Generator.DIRECTIONS:
		var neighbor := cell + direction
		if layout.occupied.get(neighbor, -1) == id:
			camera_regions.append(Rect2(rooms.to_global(Vector2(cell.min(neighbor)) * UNIT),
				(Vector2.ONE + Vector2(direction.abs())) * UNIT))


func clamp_camera(point: Vector2) -> Vector2:
	var target := clamp_to_bounds(point, camera_regions[0])
	for i in range(1, camera_regions.size()):
		var candidate := clamp_to_bounds(point, camera_regions[i])
		if candidate.distance_squared_to(point) < target.distance_squared_to(point):
			target = candidate
	return target
