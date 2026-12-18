extends Node2D

const STONE := preload("res://assets/environment/tileset.png")
const STONE_FACE := Rect2(0, 64, 32, 32)
const SPAN := 48.0

var dimensions: Vector2


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var vertical := dimensions.y > dimensions.x
	var length := dimensions.y if vertical else dimensions.x
	var thickness := dimensions.x if vertical else dimensions.y
	if vertical:
		draw_set_transform(Vector2.ZERO, PI / 2.0)
	for i in range(ceili(length / SPAN)):
		var start := i * SPAN
		var segment := minf(SPAN, length - start)
		var rect := Rect2(start - length / 2.0, -thickness / 2.0, segment, thickness)
		draw_texture_rect_region(STONE, rect, STONE_FACE)
