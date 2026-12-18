extends "res://scripts/test_room.gd"

const Generator := preload("res://scripts/floor_generator.gd")
const Encounters := preload("res://scripts/floor_encounters.gd")
const NavigationRegion := preload("res://scripts/enemies/enemy_navigation_region.gd")
const ItemPickup := preload("res://scripts/item_pickup.gd")
const FloorTheme := preload("res://scripts/floor_theme.gd")
const StoneWall := preload("res://scripts/dungeon_wall.gd")
const FLOOR_TILE := 64
const MINOTAUR_SCENE := preload("res://scenes/enemies/bosses/minotaur.tscn")
const LICH_SCENE := preload("res://scenes/enemies/bosses/lich.tscn")
const ELDER_TREANT_SCENE := preload("res://scenes/enemies/bosses/elder_treant.tscn")
const FINAL_FLOOR := 3
const HEAL_ITEM := preload("res://assets/items/heal.tres")
const HEAL_DROP_CHANCE := 0.03
const BOSS_HEAL_DROP_CHANCE := 0.15
const BOSS_SCENES: Dictionary = {
	1: MINOTAUR_SCENE,
	2: LICH_SCENE,
	3: ELDER_TREANT_SCENE,
}
const REWARD_ITEMS: Array[Resource] = [
	preload("res://assets/items/spectral.tres"),
	preload("res://assets/items/charged.tres"),
	preload("res://assets/items/shield.tres"),
	preload("res://assets/items/dash.tres"),
	preload("res://assets/items/max_health.tres"),
	preload("res://assets/items/damage_up.tres"),
	preload("res://assets/items/fire_rate_up.tres"),
	preload("res://assets/items/range_up.tres"),
]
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
	"reward": "SALA DE RECOMPENSA",
}

@export var floor_seed: int = 0
var floor_number := 1
var floor_theme: Dictionary

var layout: Dictionary
var room_nodes: Array[Node2D] = []
var camera_regions: Array[Rect2] = []
var encounter_spawns: Dictionary
var room_doors: Array[Array] = []
var pending_navigation: Dictionary = {}
var room_navigation: Dictionary[int, EnemyNavigationRegion] = {}
var active_encounter := -1
var enemies_remaining := 0
var encounter_contents: Node2D
var cleared_rooms: Dictionary = {}
var door_container: Node2D
var floor_exit: Area2D
var boss_defeated := false
var boss_spawned := false
var active_boss: Enemy
var changing_floor := false
var floor_rng := RandomNumberGenerator.new()
var floor_music_position := 0.0
var heal_drop_rng := RandomNumberGenerator.new()


func _ready() -> void:
	player.interact_with_environment = try_use_floor_exit
	if floor_seed == 0:
		floor_seed = randi()
	floor_rng.seed = floor_seed ^ 0x4D9217
	load_floor()


func load_floor() -> void:
	floor_theme = FloorTheme.for_floor(floor_number)
	floor_music_position = 0.0
	if get_tree().current_scene == self:
		MusicDirector.play_floor(floor_number)
	layout = Generator.generate(floor_seed, 32, floor_number)
	heal_drop_rng.seed = floor_seed ^ 0x5EA1D09
	boss_defeated = false
	boss_spawned = false
	active_boss = null
	build_floor()
	add_reward()
	player.position = UNIT / 2.0
	super._ready()
	$Instructions/Minimap.build_map()
	$Instructions/Minimap.update_discovery()


func grant_boss_reward() -> void:
	var reward := ItemPickup.new()
	reward.item = reward_for_seed(floor_seed ^ 0xB05517)
	reward.position = UNIT / 2.0 + Vector2.UP * 128.0
	room_nodes[layout.boss].add_child(reward)
	unlock_floor_exit()


func unlock_floor_exit() -> void:
	if is_instance_valid(floor_exit):
		return
	var exit := Area2D.new()
	exit.name = "FloorExit"
	exit.position = UNIT / 2.0 + Vector2.DOWN * 176.0
	exit.collision_layer = 0
	exit.collision_mask = 1
	var trigger := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	trigger.shape = circle
	exit.add_child(trigger)
	var stairs := art_region(floor_theme.atlas, floor_theme.stairs)
	add_prop(exit, stairs, Vector2(72, 72))
	var caption := Label.new()
	caption.name = "Caption"
	caption.position = Vector2(-180, 38)
	caption.size.x = 360
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_shadow_color", Color.BLACK)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	exit.add_child(caption)
	floor_exit = exit
	update_exit_prompt(false)
	exit.body_entered.connect(func(body: Node2D) -> void:
		if body == player:
			update_exit_prompt(true))
	exit.body_exited.connect(func(body: Node2D) -> void:
		if body == player:
			update_exit_prompt(false))
	room_nodes[layout.boss].add_child(exit)


func update_exit_prompt(nearby: bool) -> void:
	if not is_instance_valid(floor_exit):
		return
	var caption: Label = floor_exit.get_node("Caption")
	var destination := "Concluir partida" if floor_number == FINAL_FLOOR else "Próximo andar"
	if not nearby:
		caption.text = destination
		return
	var controls := PackedStringArray()
	var menu := $PauseMenu
	for device in ["keyboard", "controller"]:
		for binding: InputEvent in GameSettings.bindings[&"interact"][device]:
			if binding != null:
				controls.append(menu.binding_text(binding))
				break
	caption.text = "[%s] %s" % [" · ".join(controls), destination]


func try_use_floor_exit() -> bool:
	if not is_instance_valid(floor_exit) or changing_floor or active_encounter != -1:
		return false
	if not boss_defeated or player.current_health <= 0 or not floor_exit.overlaps_body(player):
		return false
	changing_floor = true
	if floor_number == FINAL_FLOOR:
		var victory_title := "VITÓRIA · TERCEIRO ANDAR CONCLUÍDO"
		room_nodes[layout.boss].set_meta("title", victory_title)
		room_label.text = victory_title
		floor_exit.queue_free()
		if get_tree().current_scene == self:
			GameFlow.victory(floor_number)
	else:
		advance_floor.call_deferred()
	return true


func advance_floor() -> void:
	active_room = null
	floor_exit = null
	for group: StringName in [&"projectiles", &"item_pickups", &"projectile_impacts", &"player_effects"]:
		for node in get_tree().get_nodes_in_group(group):
			if node.get_parent() == self:
				remove_child(node)
				node.queue_free()
	for room in room_nodes:
		rooms.remove_child(room)
		room.queue_free()
	remove_child(door_container)
	door_container.queue_free()
	room_nodes.clear()
	room_doors.clear()
	cleared_rooms.clear()
	pending_navigation.clear()
	room_navigation.clear()
	floor_number += 1
	floor_seed = floor_rng.randi()
	load_floor()
	changing_floor = false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if active_encounter == -1:
		try_start_encounter()


func build_floor() -> void:
	door_container = Node2D.new()
	add_child(door_container)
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
		var floor_tiles := TileMapLayer.new()
		floor_tiles.name = "FloorTiles"
		floor_tiles.tile_set = floor_theme.tiles
		floor_tiles.scale = Vector2.ONE * 2.0
		floor_tiles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		floor_tiles.collision_enabled = false
		floor_tiles.navigation_enabled = false
		floor_tiles.modulate = floor_tint(data.kind)
		room.add_child(floor_tiles)
		var local_cells: Array[Vector2i] = []
		for cell: Vector2i in data.cells:
			local_cells.append(cell - bounds.position)
			build_cell(room, floor_tiles, cell, bounds.position, data.kind, open_edges)
		room.set_meta("map_cells", local_cells)
		rooms.add_child(room)
		room_nodes.append(room)
		room_doors.append([])

	for passage: Dictionary in layout.passages:
		var source := room_nodes[passage.a]
		var target := room_nodes[passage.b]
		var edge := Vector2(passage.cell) + (Vector2.ONE + Vector2(passage.direction)) / 2.0
		var passages: Dictionary = source.get_meta("map_passages", {})
		var offsets: Array = passages.get(String(target.name), [])
		offsets.append(edge - source.position / UNIT)
		passages[String(target.name)] = offsets
		source.set_meta("map_passages", passages)
		var normal := Vector2(passage.direction)
		var size := normal.abs() * (WALL * 2.0) + normal.orthogonal().abs() * OPENING
		var center := rooms.to_global(edge * UNIT)
		var door := add_solid(door_container, Rect2(to_local(center) - size / 2.0, size))
		var panel_art := art_region(floor_theme.gate, floor_theme.gate_region)
		for side in [-1, 1]:
			var skin := add_prop(door, panel_art, Vector2(OPENING / 2.0, 48.0))
			skin.position = normal.orthogonal() * side * OPENING / 4.0
			if normal.x != 0.0:
				skin.rotation = PI / 2.0
		door.set_meta("size", size)
		set_door_closed(door, passage.b == layout.reward)
		room_doors[passage.a].append(door)
		room_doors[passage.b].append(door)

	encounter_spawns = Encounters.generate(layout, floor_seed, open_edges)
	for id: int in encounter_spawns:
		if not encounter_spawns[id].is_empty():
			prepare_navigation(id)
	if boss_scene_for_floor(floor_number) != null:
		prepare_navigation(layout.boss)


func add_reward() -> void:
	var reward := ItemPickup.new()
	reward.item = reward_for_seed(floor_seed)
	reward.position = UNIT / 2.0
	room_nodes[layout.reward].add_child(reward)


static func reward_for_seed(seed_value: int) -> Resource:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x17E6A2D
	return REWARD_ITEMS[rng.randi_range(0, REWARD_ITEMS.size() - 1)]


func prepare_navigation(id: int) -> void:
	var room := room_nodes[id]
	var cells: Array = room.get_meta("map_cells")
	var perimeter := {}
	# Arestas no sentido horário, descartando as junções internas.
	for cell: Vector2i in cells:
		if not cells.has(cell + Vector2i.UP):
			perimeter[cell] = cell + Vector2i.RIGHT
		if not cells.has(cell + Vector2i.RIGHT):
			perimeter[cell + Vector2i.RIGHT] = cell + Vector2i.ONE
		if not cells.has(cell + Vector2i.DOWN):
			perimeter[cell + Vector2i.ONE] = cell + Vector2i.DOWN
		if not cells.has(cell + Vector2i.LEFT):
			perimeter[cell + Vector2i.DOWN] = cell
	var bounds := Polygon2D.new()
	bounds.name = "NavigationBounds"
	var outline := PackedVector2Array()
	var vertex: Vector2i = perimeter.keys()[0]
	for i in range(perimeter.size()):
		outline.append(Vector2(vertex) * UNIT)
		vertex = perimeter[vertex]
	bounds.polygon = outline
	bounds.hide()
	room.add_child(bounds)
	var region := NavigationRegion.new()
	region.navigation_bounds_path = NodePath("../NavigationBounds")
	room_navigation[id] = region
	pending_navigation[id] = true
	region.navigation_baked.connect(func() -> void: pending_navigation.erase(id), CONNECT_ONE_SHOT)
	room.add_child(region)


func try_start_encounter() -> void:
	var position_in_floor := rooms.to_local(player.global_position)
	var cell := Vector2i((position_in_floor / UNIT).floor())
	var id: int = layout.occupied.get(cell, -1)
	if id == layout.boss:
		try_start_boss_encounter(id)
		return
	if not encounter_spawns.has(id) or cleared_rooms.has(id) or pending_navigation.has(id):
		return
	var player_shape: CircleShape2D = player.get_node("CollisionShape2D").shape
	for door: StaticBody2D in room_doors[id]:
		var size: Vector2 = door.get_meta("size")
		var clearance := Rect2(door.global_position - size / 2.0, size).grow(player_shape.radius + 2.0)
		if clearance.has_point(player.global_position):
			return
	var spawns: Array = encounter_spawns[id]
	if spawns.is_empty():
		clear_room(id)
		return
	begin_encounter(id)
	var room := room_nodes[id]
	for spawn: Dictionary in spawns:
		var enemy := Encounters.ENEMIES[spawn.kind].instantiate() as Enemy
		if not floor_theme.enemy_art.is_empty():
			enemy.find_child("DungeonSprite", true, false).set("art", floor_theme.enemy_art[spawn.kind])
		enemy.position = spawn.position - room.position
		enemy.set("target", player)
		enemy.navigation_region = room_navigation.get(id)
		encounter_contents.add_child(enemy)


func try_start_boss_encounter(id: int) -> void:
	if boss_spawned or boss_defeated or cleared_rooms.has(id) or pending_navigation.has(id):
		return

	var boss_scene := boss_scene_for_floor(floor_number)
	if boss_scene == null:
		return

	var player_shape: CircleShape2D = player.get_node("CollisionShape2D").shape
	for door: StaticBody2D in room_doors[id]:
		var size: Vector2 = door.get_meta("size")
		var clearance := Rect2(door.global_position - size / 2.0, size).grow(player_shape.radius + 2.0)
		if clearance.has_point(player.global_position):
			return

	boss_spawned = true
	begin_encounter(id)
	if get_tree().current_scene == self:
		floor_music_position = MusicDirector.floor_position(floor_number)
		MusicDirector.play_boss(floor_number)
	var boss := boss_scene.instantiate() as Enemy
	boss.position = boss_spawn_position(id)
	boss.set("target", player)
	boss.navigation_region = room_navigation.get(id)
	if boss is Lich or boss is ElderTreant:
		var room := room_nodes[id]
		boss.arena_bounds = Rect2(room.global_position, room.get_meta("size"))
	if boss is Lich and not floor_theme.enemy_art.is_empty():
		boss.summon_chaser_art = floor_theme.enemy_art[Encounters.CHASER]
		boss.summon_shooter_art = floor_theme.enemy_art[Encounters.SHOOTER]
	active_boss = boss
	encounter_contents.add_child(boss)


func boss_spawn_position(id: int) -> Vector2:
	var inward_direction := Vector2.ZERO
	for passage: Dictionary in layout.passages:
		if passage.b == id:
			inward_direction = Vector2(passage.direction)
			break
		if passage.a == id:
			inward_direction = -Vector2(passage.direction)
			break
	if inward_direction.is_zero_approx():
		return UNIT / 2.0
	return UNIT / 2.0 + inward_direction * 160.0


func boss_scene_for_floor(number: int) -> PackedScene:
	return BOSS_SCENES.get(number) as PackedScene


func begin_encounter(id: int) -> void:
	active_encounter = id
	enemies_remaining = 0
	for door: StaticBody2D in room_doors[id]:
		set_door_closed(door, true)
	encounter_contents = Node2D.new()
	encounter_contents.add_to_group("encounter_contents")
	encounter_contents.child_entered_tree.connect(register_encounter_enemy)
	room_nodes[id].add_child(encounter_contents)


func register_encounter_enemy(node: Node) -> void:
	if node is Enemy and not node.died.is_connected(on_encounter_enemy_died):
		enemies_remaining += 1
		node.died.connect(on_encounter_enemy_died, CONNECT_ONE_SHOT)


func on_encounter_enemy_died(enemy: Enemy) -> void:
	var was_boss := enemy == active_boss
	var chance := BOSS_HEAL_DROP_CHANCE if was_boss else HEAL_DROP_CHANCE
	if heal_drop_rng.randf() < chance:
		drop_heal(enemy.global_position)
	if was_boss:
		boss_defeated = true
		active_boss = null
	enemies_remaining -= 1
	if enemies_remaining == 0:
		finish_encounter.call_deferred()


func drop_heal(death_position: Vector2) -> void:
	var room := room_nodes[active_encounter]
	var floor_position := rooms.to_local(death_position)
	var cell := Vector2i((floor_position / UNIT).floor())
	if layout.occupied.get(cell, -1) != active_encounter:
		cell = layout.rooms[active_encounter].cells[0]
	var corner := Vector2(cell) * UNIT
	var cell_position := floor_position - corner
	var safe := Rect2(Vector2.ZERO, UNIT).grow(-48.0).has_point(cell_position)
	for obstacle: Rect2 in layout.obstacles[cell]:
		if obstacle.grow(24.0).has_point(cell_position):
			safe = false
			break
	if not safe:
		cell_position = UNIT / 2.0
	var heal := ItemPickup.new()
	heal.item = HEAL_ITEM
	heal.position = corner + cell_position - room.position
	room.add_child(heal)


func finish_encounter() -> void:
	if active_encounter == -1 or enemies_remaining != 0:
		return
	var id := active_encounter
	var boss_room: bool = id == layout.boss
	if boss_room and not boss_defeated:
		return
	clear_room(id)
	encounter_contents.queue_free()
	encounter_contents = null
	active_encounter = -1
	if boss_room:
		if get_tree().current_scene == self:
			MusicDirector.play_floor(floor_number, floor_music_position)
		grant_boss_reward()


func clear_room(id: int) -> void:
	for door: StaticBody2D in room_doors[id]:
		set_door_closed(door, false)
	cleared_rooms[id] = true


func set_door_closed(door: StaticBody2D, closed: bool) -> void:
	door.visible = closed
	var shape: CollisionShape2D = door.get_child(0)
	shape.disabled = not closed


func floor_tint(kind: String) -> Color:
	match kind:
		"start": return Color(0.92, 1.0, 0.93)
		"boss": return Color(1.0, 0.78, 0.76)
		"reward": return Color(1.0, 0.93, 0.72)
	return Color(0.91, 0.92, 1.0)


func build_cell(room: Node2D, floor_tiles: TileMapLayer, cell: Vector2i, origin: Vector2i, kind: String,
		open_edges: Dictionary) -> void:
	var corner := Vector2(cell - origin) * UNIT
	var first_tile := Vector2i(corner / FLOOR_TILE)
	var world_tile := cell * Vector2i(UNIT / FLOOR_TILE)
	var alternate: int = floor_theme.alternate_tiles
	if floor_number == 1 and kind == "start":
		alternate = 1
	for x in range(int(UNIT.x) / FLOOR_TILE):
		for y in range(int(UNIT.y) / FLOOR_TILE):
			var offset := Vector2i(x, y)
			var coords := world_tile + offset
			var variant := posmod(coords.x, 4) + 4 * posmod(coords.y, 4)
			var block := Vector2i((Vector2(coords) / 4.0).floor())
			var row := int(posmod(hash(block) ^ floor_seed, 7) < alternate)
			floor_tiles.set_cell(first_tile + offset, 0, Vector2i(variant, row))

	for direction: Vector2i in Generator.DIRECTIONS:
		if layout.occupied.get(cell + direction, -1) == layout.occupied[cell]:
			continue
		var opening := open_edges.has(Generator.edge_key(cell, direction))
		build_wall(room, corner, direction, opening)

	for obstacle: Rect2 in layout.obstacles[cell]:
		var body := add_solid(room, Rect2(corner + obstacle.position, obstacle.size), 4)
		if obstacle.size == Vector2(120, 80):
			var crate_art := art_region(floor_theme.prop, floor_theme.prop_region)
			for side in [-1, 1]:
				var crate := add_prop(body, crate_art, Vector2(60, 80))
				crate.position.x = side * 30.0
		else:
			var rubble_art := art_region(floor_theme.rubble, floor_theme.rubble_region)
			add_prop(body, rubble_art, obstacle.size)
		body.add_to_group("overflyable_obstacles")


func build_wall(room: Node2D, corner: Vector2, direction: Vector2i, opening: bool) -> void:
	var across := Vector2.DOWN if direction.x != 0 else Vector2.RIGHT
	var inward := Vector2(abs(direction.x), abs(direction.y))
	var length := across.dot(UNIT)
	var edge := corner
	if direction.x > 0 or direction.y > 0:
		edge += inward * (UNIT - Vector2.ONE * WALL)
	var segment := (length - OPENING) / 2.0 if opening else length
	var dimensions := across * segment + inward * WALL
	add_stone_wall(room, Rect2(edge, dimensions))
	if opening:
		add_stone_wall(room, Rect2(edge + across * (segment + OPENING), dimensions))


func add_stone_wall(parent: Node2D, rect: Rect2) -> void:
	var body := add_solid(parent, rect)
	var skin := StoneWall.new()
	skin.dimensions = rect.size
	skin.atlas = floor_theme.atlas
	body.add_child(skin)


func add_prop(parent: Node2D, texture: Texture2D, dimensions: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = dimensions / texture.get_size()
	parent.add_child(sprite)
	return sprite


func art_region(texture: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = region
	atlas.filter_clip = true
	return atlas


func add_solid(parent: Node2D, rect: Rect2, layer: int = 1) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body


func update_active_room() -> void:
	var local_player := rooms.to_local(player.global_position)
	var cell := Vector2i((local_player / UNIT).floor())
	var id: int = layout.occupied.get(cell, -1)
	if id < 0:
		return
	if active_room != room_nodes[id]:
		active_room = room_nodes[id]
		transitioning = true
		var floor_label := "Andar %d" % floor_number
		if not floor_theme.label.is_empty():
			floor_label += " · " + floor_theme.label
		room_label.text = "%s · %s" % [floor_label, active_room.get_meta("title")]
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
