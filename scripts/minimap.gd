extends Control
## Cada bloco da grade representa uma sala de tamanho padrão.

const ROOM_UNIT := Vector2(960, 640)
const MAP_AREA := Rect2(16, 16, 184, 138)
const UI_STYLE = preload("res://scripts/menu_theme.gd")

var frame_style := UI_STYLE.panel(UI_STYLE.MAP_FRAME)
var map_content: CanvasGroup
var map_drawing: Node2D
const ROOM_OUTLINE := Color(0.07, 0.08, 0.10, 0.95)
const VISITED_ROOM := Color(0.42, 0.45, 0.49)
const ADJACENT_ROOM := Color(0.24, 0.27, 0.32)
const ROOM_ICONS := {
	"reward": preload("res://assets/ui/elements/icon_star.png"),
	"boss": preload("res://assets/ui/elements/icon_skull.png"),
}

var stage: Node2D
var room_tiles: Dictionary = {}
var neighbors: Dictionary = {}
var discovered: Dictionary = {}
var visited: Dictionary = {}
var grid_bounds: Rect2
var tile_size: float
var map_origin: Vector2
var current_room: Node2D
var expanded: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_style.draw_center = false
	map_content = CanvasGroup.new()
	add_child(map_content)
	map_drawing = Node2D.new()
	map_content.add_child(map_drawing)
	map_drawing.draw.connect(draw_map_content)
	stage = get_parent().get_parent()
	build_map()
	update_discovery()


func build_map() -> void:
	room_tiles.clear()
	neighbors.clear()
	discovered.clear()
	visited.clear()
	current_room = null
	grid_bounds = Rect2()
	var rooms := stage.get_node("Rooms")
	for room: Node2D in rooms.get_children():
		var room_size: Vector2 = room.get_meta("size")
		var tile := Rect2(room.position / ROOM_UNIT, room_size / ROOM_UNIT)
		grid_bounds = tile if room_tiles.is_empty() else grid_bounds.merge(tile)
		room_tiles[room] = tile
		neighbors[room] = []
	for room: Node2D in room_tiles:
		var passages: Dictionary = room.get_meta("map_passages", {})
		for neighbor_name: String in passages:
			var neighbor := rooms.get_node_or_null(NodePath(neighbor_name))
			if room_tiles.has(neighbor):
				neighbors[room].append(neighbor)
				neighbors[neighbor].append(room)
	update_map_layout()
	queue_redraw()


func _physics_process(_delta: float) -> void:
	update_discovery()


func update_discovery() -> void:
	if current_room == stage.active_room:
		return
	current_room = stage.active_room
	if room_tiles.has(current_room):
		visited[current_room] = true
		discovered[current_room] = true
		for neighbor: Node2D in neighbors[current_room]:
			discovered[neighbor] = true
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
	if grid_bounds.has_area():
		var area := Rect2(Vector2(48, 48), size - Vector2(96, 96)) if expanded else MAP_AREA
		tile_size = maxf(0.0, minf(area.size.x / grid_bounds.size.x, area.size.y / grid_bounds.size.y))
		map_origin = area.get_center() - grid_bounds.size * tile_size / 2.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		update_map_layout()
		queue_redraw()


func _draw() -> void:
	if expanded:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.07))
		draw_string(UI_STYLE.FONT, Vector2(16, 28), "Use o comando de mapa para fechar",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	else:
		var panel := Rect2(Vector2.ZERO, size)
		draw_style_box(frame_style, panel)
	map_content.modulate.a = 1.0 if expanded else 0.7
	map_drawing.queue_redraw()


func draw_map_content() -> void:
	if not expanded:
		map_drawing.draw_rect(Rect2(Vector2(8, 8), size - Vector2(16, 16)), Color(0.04, 0.05, 0.07))
	if tile_size <= 0.0:
		return
	var inset := minf(tile_size * 0.045, 4.0)
	for room: Node2D in discovered:
		var tile: Rect2 = room_tiles[room]
		var position_on_map := map_origin + (tile.position - grid_bounds.position) * tile_size
		var rect := Rect2(position_on_map, tile.size * tile_size)
		var color := VISITED_ROOM if visited.has(room) else ADJACENT_ROOM
		if room == current_room:
			color = Color(0.91, 0.92, 0.93)
		var cells: Array = room.get_meta("map_cells", [])
		if cells.is_empty() or cells.size() == int(tile.get_area()):
			map_drawing.draw_rect(rect, ROOM_OUTLINE)
			map_drawing.draw_rect(rect.grow(-inset), color)
			var icon: Texture2D = ROOM_ICONS.get(room.get_meta("kind", ""))
			if icon != null:
				var icon_size := Vector2.ONE * tile_size * 0.6
				map_drawing.draw_texture_rect(icon, Rect2(rect.get_center() - icon_size / 2.0, icon_size), false)
			continue
		for cell: Vector2i in cells:
			map_drawing.draw_rect(Rect2(position_on_map + Vector2(cell) * tile_size, Vector2.ONE * tile_size), ROOM_OUTLINE)
		for cell: Vector2i in cells:
			var cell_rect := Rect2(position_on_map + Vector2(cell) * tile_size, Vector2.ONE * tile_size)
			var fill := cell_rect.grow(-inset)
			for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if cells.has(cell + direction):
					fill = fill.expand(cell_rect.get_center() + Vector2(direction) * tile_size / 2.0)
			map_drawing.draw_rect(fill, color)
	for room: Node2D in discovered:
		draw_passages(room, inset)


func draw_passages(room: Node2D, inset: float) -> void:
	var passages: Dictionary = room.get_meta("map_passages", {})
	var tile: Rect2 = room_tiles[room]
	for neighbor_name: String in passages:
		var neighbor := room.get_parent().get_node_or_null(NodePath(neighbor_name))
		if not discovered.has(neighbor):
			continue
		if not visited.has(room) and not visited.has(neighbor):
			continue
		# A posição da passagem usa as células da grade a partir do canto da sala.
		var offsets = passages[neighbor_name]
		if offsets is Vector2:
			offsets = [offsets]
		for offset: Vector2 in offsets:
			var center := map_origin + (tile.position + offset - grid_bounds.position) * tile_size
			var horizontal := is_equal_approx(offset.x, roundf(offset.x))
			var span := inset * 3.0
			var width := minf(tile_size * 0.22, 20.0)
			var dimensions := Vector2(span, width) if horizontal else Vector2(width, span)
			map_drawing.draw_rect(Rect2(center - dimensions / 2.0, dimensions), VISITED_ROOM)
