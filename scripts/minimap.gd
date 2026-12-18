extends Control
## Rasteriza os pisos reais na grade da fase; a descoberta pertence à partida.

const CELL_SIZE := 160.0
const MAP_AREA := Rect2(10, 27, 196, 133)

var stage: Node2D
var cells: Dictionary = {}
var discovered: Dictionary = {}
var solids: Array[Rect2] = []
var world_bounds: Rect2
var map_scale: float
var map_origin: Vector2
var revealed_rooms: Dictionary = {}
var expanded: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage = get_parent().get_parent()
	build_map()
	update_discovery()


func polygon_bounds(polygon: Polygon2D) -> Rect2:
	var points := polygon.polygon
	var bounds := Rect2(polygon.to_global(points[0]), Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(polygon.to_global(point))
	return bounds


func build_map() -> void:
	cells.clear()
	solids.clear()
	var first := true
	for room: Node2D in stage.get_node("Rooms").get_children():
		var floor_polygon: Polygon2D = room.get_node("Floor")
		var bounds := polygon_bounds(floor_polygon)
		world_bounds = bounds if first else world_bounds.merge(bounds)
		first = false
		var start := Vector2i((bounds.position / CELL_SIZE).floor())
		var finish := Vector2i((bounds.end / CELL_SIZE).ceil())
		for x in range(start.x, finish.x):
			for y in range(start.y, finish.y):
				var cell := Vector2i(x, y)
				var center := (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE
				if Geometry2D.is_point_in_polygon(floor_polygon.to_local(center), floor_polygon.polygon):
					cells[cell] = room
		for child in room.get_children():
			if child is StaticBody2D and child.has_node("Visual"):
				solids.append(polygon_bounds(child.get_node("Visual")))
	update_map_layout()


func _physics_process(_delta: float) -> void:
	update_discovery()
	queue_redraw()


func update_discovery() -> void:
	if stage.active_room == null or revealed_rooms.has(stage.active_room):
		return
	revealed_rooms[stage.active_room] = true
	for cell: Vector2i in cells:
		if cells[cell] == stage.active_room:
			discovered[cell] = true
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and not get_tree().paused:
		set_expanded(not expanded)
		get_viewport().set_input_as_handled()


func set_expanded(value: bool) -> void:
	expanded = value
	if expanded:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		modulate.a = 0.5
	else:
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		offset_left = -232.0
		offset_top = 16.0
		offset_right = -16.0
		offset_bottom = 186.0
		modulate.a = 1.0
	update_map_layout()
	queue_redraw()


func update_map_layout() -> void:
	var area := Rect2(Vector2(48, 48), size - Vector2(96, 96)) if expanded else MAP_AREA
	map_scale = minf(area.size.x / world_bounds.size.x, area.size.y / world_bounds.size.y)
	map_origin = area.position + (area.size - world_bounds.size * map_scale) / 2.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		update_map_layout()
		queue_redraw()


func map_rect(world_rect: Rect2) -> Rect2:
	return Rect2(map_origin + (world_rect.position - world_bounds.position) * map_scale, world_rect.size * map_scale)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.03, 1.0 if expanded else 0.93))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.49, 0.55), false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(10, 18), "MAPA — use o comando de mapa para fechar" if expanded else "EXPLORAÇÃO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.84, 0.9))
	for cell: Vector2i in discovered:
		var tile := Rect2(Vector2(cell) * CELL_SIZE, Vector2.ONE * CELL_SIZE)
		var color := Color(0.67, 0.72, 0.78) if cells[cell] == stage.active_room else Color(0.32, 0.38, 0.45)
		draw_rect(map_rect(tile).grow(-0.35), color)
		for solid in solids:
			if tile.intersects(solid):
				draw_rect(map_rect(tile.intersection(solid)), Color(0.14, 0.17, 0.22))
	var player_position: Vector2 = stage.get_node("Player").global_position
	var marker := map_origin + (player_position - world_bounds.position) * map_scale
	draw_circle(marker, 5.0 if expanded else 2.8, Color(1.0, 0.83, 0.2))
