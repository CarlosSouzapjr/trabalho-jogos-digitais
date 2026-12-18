extends RefCounted

const ATLAS := preload("res://assets/attack-warnings/atlas/mono_stripe.png")
const CELL := 64
const DISK := 0
const RING := 1
const WIDE_CONE_E := 10
const LINE_E := 18
const ARROW_SIZE := Vector2(57, 14)
const RECTANGLE_E := 26
const TARGET := 41


static func progress(elapsed: float, duration: float) -> float:
	return clampf(elapsed / maxf(duration, 0.001), 0.0, 1.0)


static func source(row: int, fill: float) -> Vector2:
	return Vector2(clampi(int(fill * 8.0), 0, 8) * CELL, row * CELL)


static func marker(canvas: CanvasItem, center: Vector2, radius: float, fill: float,
		color: Color, row: int = DISK) -> void:
	var size := Vector2.ONE * radius * 2.0
	var origin := source(row, fill)
	var crop := 4.0 if row != TARGET else 5.0
	var region := Rect2(origin + Vector2.ONE * crop, Vector2.ONE * (CELL - 2.0 * crop))
	canvas.draw_texture_rect_region(ATLAS, Rect2(center - size / 2.0, size), region, color)


static func lane(canvas: CanvasItem, start: Vector2, angle: float, length: float,
		width: float, fill: float, color: Color) -> void:
	var region := Rect2(source(LINE_E, fill) + Vector2(4, 25), ARROW_SIZE)
	canvas.draw_set_transform(start, angle)
	canvas.draw_texture_rect_region(ATLAS, Rect2(0, -width / 2.0, length, width), region, color)
	canvas.draw_set_transform(Vector2.ZERO)


static func tile(canvas: CanvasItem, rect: Rect2, fill: float, color: Color) -> void:
	var region := Rect2(source(RECTANGLE_E, fill) + Vector2(8, 16), Vector2(50, 34))
	canvas.draw_texture_rect_region(ATLAS, rect, region, color)


static func cone(canvas: CanvasItem, angle: float, half_arc: float, radius: float,
		fill: float, color: Color) -> void:
	# A malha usa o ângulo real do golpe e mapeia os pixels do cone do atlas.
	var pivot := source(WIDE_CONE_E, fill) + Vector2(12, 32)
	var points := PackedVector2Array([Vector2.ZERO])
	var uv := PackedVector2Array([pivot / ATLAS.get_size()])
	for i in range(13):
		var fraction := i / 12.0
		points.append(Vector2.from_angle(angle + lerpf(-half_arc, half_arc, fraction)) * radius)
		var atlas_angle := lerpf(-PI / 4.0, PI / 4.0, fraction)
		uv.append((pivot + Vector2.from_angle(atlas_angle) * 40.0) / ATLAS.get_size())
	canvas.draw_colored_polygon(points, color, uv, ATLAS)
