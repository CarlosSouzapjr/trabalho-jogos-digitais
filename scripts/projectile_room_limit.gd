extends RefCounted
## Mantém o tiro na sala de origem, independentemente da sala atual do jogador.

var initialized: bool = false
var enforced: bool = false
var leaving_room: bool = false
var regions: Array[Rect2] = []


func bind_projectile(projectile: Node2D) -> void:
	initialized = true
	var stage := projectile.get_parent()
	while stage != null and not stage.has_node("Rooms"):
		stage = stage.get_parent()
	if stage == null:
		return # Cenas isoladas de projétil continuam utilizáveis sem uma fase.
	enforced = true
	for room: Node2D in stage.get_node("Rooms").get_children():
		var bounds := Rect2(room.global_position, room.get_meta("size"))
		if not bounds.has_point(projectile.global_position):
			continue
		var room_regions: Array[Rect2] = []
		var cells: Array = room.get_meta("map_cells", [])
		if cells.is_empty():
			room_regions.append(bounds)
		else:
			var extent := Vector2i.ONE
			for cell: Vector2i in cells:
				extent = extent.max(cell + Vector2i.ONE)
			var unit := bounds.size / Vector2(extent)
			for cell: Vector2i in cells:
				room_regions.append(Rect2(bounds.position + Vector2(cell) * unit, unit))
		for region in room_regions:
			if region.has_point(projectile.global_position):
				regions = room_regions
				return


func contains(point: Vector2) -> bool:
	if not enforced:
		return true
	for region in regions:
		if region.has_point(point):
			return true
	return false


func limit_motion(start: Vector2, motion: Vector2) -> Vector2:
	leaving_room = false
	if not enforced:
		return motion
	if not contains(start):
		leaving_room = true
		return Vector2.ZERO
	# Une os intervalos do segmento que pertencem às células da mesma sala.
	# Isso permite atravessar células internas, mas para na primeira saída real,
	# mesmo se um tiro muito rápido pudesse sair e voltar numa sala em L.
	var intervals: Array[Vector2] = []
	for region in regions:
		var interval := segment_interval(region, start, motion)
		if interval.x <= interval.y:
			intervals.append(interval)
	intervals.sort_custom(func(a: Vector2, b: Vector2): return a.x < b.x)
	var covered := 0.0
	for interval in intervals:
		if interval.x > covered + 0.000001:
			break
		covered = maxf(covered, interval.y)
	leaving_room = covered < 1.0 or not contains(start + motion)
	return motion * covered


func segment_interval(bounds: Rect2, start: Vector2, motion: Vector2) -> Vector2:
	var entry := 0.0
	var exit := 1.0
	for axis in range(2):
		if absf(motion[axis]) < 0.000001:
			if start[axis] < bounds.position[axis] or start[axis] >= bounds.end[axis]:
				return Vector2(1, -1)
			continue
		var first: float = (bounds.position[axis] - start[axis]) / motion[axis]
		var last: float = (bounds.end[axis] - start[axis]) / motion[axis]
		entry = maxf(entry, minf(first, last))
		exit = minf(exit, maxf(first, last))
		if entry > exit:
			return Vector2(1, -1)
	return Vector2(entry, exit)
