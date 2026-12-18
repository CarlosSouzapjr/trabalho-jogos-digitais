extends Node2D
## Coleta explícita evita recolher imediatamente o item largado durante uma troca.

@export var item: Resource

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("item_pickups")
	var caption := Label.new()
	caption.text = item.title
	caption.position = Vector2(-90, 27)
	caption.size.x = 180
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 13)
	add_child(caption)

func _draw() -> void:
	if item == null:
		return
	draw_circle(Vector2.ZERO, 22, Color(0.04, 0.05, 0.07, 0.9))
	draw_arc(Vector2.ZERO, 22, 0, TAU, 32, item.color, 2)
	if item.icon != null:
		draw_texture_rect(item.icon, Rect2(-21, -21, 42, 42), false)
		return
	match item.effect:
		"range_upgrade":
			draw_line(Vector2(-15,0),Vector2(15,0),item.color,3)
			for side in [-1,1]:
				draw_line(Vector2(side*15,0),Vector2(side*7,-8),item.color,3)
				draw_line(Vector2(side*15,0),Vector2(side*7,8),item.color,3)
		"heal":
			draw_rect(Rect2(-4,-13,8,26), item.color)
			draw_rect(Rect2(-13,-4,26,8), item.color)
		"max_health":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-6),Vector2(-7,-12),Vector2(-14,-6),Vector2(-14,1),Vector2(0,15),Vector2(14,1),Vector2(14,-6),Vector2(7,-12)]), item.color)
			draw_line(Vector2(-5,0),Vector2(5,0),Color.WHITE,3)
			draw_line(Vector2(0,-5),Vector2(0,5),Color.WHITE,3)
		"damage_upgrade":
			draw_circle(Vector2(-7,5),6,item.color)
			draw_line(Vector2(7,12),Vector2(7,-10),item.color,4)
			draw_line(Vector2(0,-3),Vector2(7,-10),item.color,3)
			draw_line(Vector2(14,-3),Vector2(7,-10),item.color,3)
		"fire_rate_upgrade":
			draw_arc(Vector2.ZERO,13,0,TAU,32,item.color,3)
			draw_line(Vector2.ZERO,Vector2(0,-9),item.color,3)
			draw_line(Vector2.ZERO,Vector2(8,3),item.color,3)
		"dash":
			draw_colored_polygon(PackedVector2Array([Vector2(-12,-12), Vector2(2,0), Vector2(-12,12), Vector2(-3,12), Vector2(12,0), Vector2(-3,-12)]), item.color)
		"spectral":
			for x in [-9, 0, 9]:
				draw_line(Vector2(x - 4, 9), Vector2(x + 4, -9), item.color, 3)
		"charged":
			draw_circle(Vector2.ZERO, 11, item.color)
			draw_arc(Vector2.ZERO, 16, -PI / 2, PI, 20, Color.WHITE, 2)
		"shield":
			draw_colored_polygon(PackedVector2Array([Vector2(-13,-12), Vector2(13,-12), Vector2(10,7), Vector2(0,16), Vector2(-10,7)]), item.color)
