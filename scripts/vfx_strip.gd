extends RefCounted

const CELL := 48


static func add_animation(frames: SpriteFrames, name: StringName, sheet: Texture2D, durations: Array, loop: bool) -> void:
	frames.add_animation(name)
	frames.set_animation_speed(name, 10.0)
	frames.set_animation_loop(name, loop)
	for i in range(sheet.get_width() / CELL):
		var region := AtlasTexture.new()
		region.atlas = sheet
		region.region = Rect2(i * CELL, 0, CELL, CELL)
		region.filter_clip = true
		frames.add_frame(name, region, durations[i % durations.size()] / 100.0)
