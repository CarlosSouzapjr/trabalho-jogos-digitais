extends RefCounted

const VfxStrip := preload("res://scripts/vfx_strip.gd")

const CLIPS := {
	&"HealParticles": [
		preload("res://assets/impact-vfx-v2/sheets/heal_sparkle_a.png"),
		[90, 70, 60, 60, 70, 70, 80, 90, 110, 240], 1.85],
	&"DashDust": [
		preload("res://assets/impact-vfx-v2/sheets/dust_puff.png"),
		[100, 80, 50, 50, 60, 70, 80, 100, 240], 1.45],
	&"DashImpact": [
		preload("res://assets/impact-vfx-v2/sheets/hit_spark.png"),
		[100, 80, 50, 50, 60, 70, 80, 100, 240], 1.25],
}

static var animations: Dictionary[StringName, SpriteFrames]


static func spawn(parent: Node, effect: StringName, position: Vector2) -> void:
	var clip: Array = CLIPS[effect]
	if not animations.has(effect):
		var frames := SpriteFrames.new()
		VfxStrip.add_animation(frames, effect, clip[0], clip[1], false)
		animations[effect] = frames
	var sprite := AnimatedSprite2D.new()
	sprite.name = effect
	sprite.add_to_group("player_effects")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = animations[effect]
	sprite.scale = Vector2.ONE * clip[2]
	sprite.position = parent.to_local(position) if parent is Node2D else position
	sprite.animation_finished.connect(sprite.queue_free, CONNECT_ONE_SHOT)
	parent.add_child(sprite)
	sprite.play(effect)
