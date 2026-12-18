extends RefCounted

enum Style { EMBER, ARCANE, NOVA, LEAF, PLAYER_FIRE, PLAYER_SPECTRAL }

const CLIPS := {
	Style.EMBER: [
		preload("res://assets/impact-vfx-v2/sheets/fireball_projectile_a.png"), 40,
		preload("res://assets/impact-vfx-v2/sheets/fireball_impact_a.png"),
		[60, 50, 80, 60, 70, 80, 90, 110, 220], Color.WHITE],
	Style.ARCANE: [
		preload("res://assets/impact-vfx-v2/sheets/magic_orb_projectile_b.png"), 60,
		preload("res://assets/impact-vfx-v2/sheets/magic_orb_impact_b.png"),
		[70, 50, 80, 60, 70, 80, 90, 110, 220], Color.WHITE],
	Style.NOVA: [
		preload("res://assets/impact-vfx-v2/sheets/fireball_projectile_b.png"), 40,
		preload("res://assets/impact-vfx-v2/sheets/fireball_impact_b.png"),
		[60, 50, 80, 60, 70, 80, 90, 110, 220], Color.WHITE],
	Style.LEAF: [
		preload("res://assets/impact-vfx-v2/sheets/magic_orb_projectile_a.png"), 80,
		preload("res://assets/impact-vfx-v2/sheets/magic_orb_impact_a.png"),
		[70, 50, 80, 60, 70, 80, 90, 110, 220], Color(0.72, 2.0, 0.58)],
	Style.PLAYER_FIRE: [
		preload("res://assets/impact-vfx-v2/sheets/fireball_projectile_d.png"), 70,
		preload("res://assets/impact-vfx-v2/sheets/fireball_impact_d.png"),
		[60, 50, 80, 60, 70, 80, 90, 110, 220], Color.WHITE],
	Style.PLAYER_SPECTRAL: [
		preload("res://assets/impact-vfx-v2/sheets/magic_orb_projectile_c.png"), 30,
		preload("res://assets/impact-vfx-v2/sheets/magic_orb_impact_c.png"),
		[70, 50, 80, 60, 70, 80, 90, 110, 220], Color(0.65, 1.45, 1.25, 0.9)],
}
const CELL := 48

static var frames_cache: Dictionary


static func create(style: Style, impact: bool) -> AnimatedSprite2D:
	if not frames_cache.has(style):
		var clip: Array = CLIPS[style]
		var frames := SpriteFrames.new()
		add_strip(frames, &"flight", clip[0], [clip[1]], true)
		add_strip(frames, &"impact", clip[2], clip[3], false)
		frames_cache[style] = frames
	var sprite := AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = frames_cache[style]
	sprite.modulate = CLIPS[style][4]
	sprite.scale = Vector2.ONE * (1.0 if impact else 0.8)
	if impact:
		sprite.animation_finished.connect(sprite.queue_free, CONNECT_ONE_SHOT)
	sprite.play(&"impact" if impact else &"flight")
	return sprite


static func show_impact(projectile: Node2D, style: Style, direction: Vector2, size_multiplier: float = 1.0) -> void:
	var container := projectile.get_parent()
	var effect_parent := container.get_parent()
	if not effect_parent is Node2D:
		effect_parent = container
	var impact := create(style, true)
	impact.add_to_group("projectile_impacts")
	impact.position = effect_parent.to_local(projectile.global_position) if effect_parent is Node2D else projectile.global_position
	impact.rotation = direction.angle()
	impact.scale *= size_multiplier
	effect_parent.add_child(impact)


static func add_strip(frames: SpriteFrames, name: StringName, sheet: Texture2D, durations: Array, loop: bool) -> void:
	frames.add_animation(name)
	frames.set_animation_speed(name, 10.0)
	frames.set_animation_loop(name, loop)
	for i in range(sheet.get_width() / CELL):
		var region := AtlasTexture.new()
		region.atlas = sheet
		region.region = Rect2(i * CELL, 0, CELL, CELL)
		region.filter_clip = true
		frames.add_frame(name, region, durations[i % durations.size()] / 100.0)
