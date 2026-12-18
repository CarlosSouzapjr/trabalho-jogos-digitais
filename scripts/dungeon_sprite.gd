extends Sprite2D

signal one_shot_finished(animation: String)

@export var art: Resource
@export var actor_path := NodePath("..")
@export var idle_clip := "idle"
@export var move_clip := "walk"
@export var state_property: StringName
@export var state_clips: Dictionary
@export var state_colors: Dictionary
@export var phase_property: StringName
@export var face_player_when_idle := false

@onready var actor := get_node(actor_path) as CharacterBody2D
var facing := Vector2.DOWN
var active_clip := ""
var frame_index := 0
var elapsed := 0.0
var one_shot := ""
var playback_speed := 1.0


func _ready() -> void:
	texture = art.atlas
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	_process(0.0)


func _process(delta: float) -> void:
	var direction := actor.velocity
	if actor.is_in_group("player"):
		var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if not aim.is_zero_approx():
			direction = aim
	elif face_player_when_idle and direction.length_squared() < 4.0:
		var target := actor.get("target") as Node2D
		if is_instance_valid(target):
			direction = actor.global_position.direction_to(target.global_position)
	if one_shot.is_empty() and direction.length_squared() > 0.01:
		facing = direction

	var side := facing_suffix()
	var motion := move_clip if actor.velocity.length_squared() > 4.0 else idle_clip
	var state = actor.get(state_property) if not state_property.is_empty() else null
	motion = state_clips.get(state, motion)
	if not one_shot.is_empty():
		motion = one_shot
	self_modulate = state_colors.get(state, Color.WHITE)
	var key := clip_key(motion)
	var clip: Dictionary = art.clips[key]
	if key != active_clip:
		active_clip = key
		frame_index = 0
		elapsed = 0.0
	elapsed += delta * playback_speed
	var durations: Array = clip.durations
	var finished := ""
	while elapsed >= durations[frame_index]:
		elapsed -= durations[frame_index]
		if frame_index + 1 < durations.size():
			frame_index += 1
		elif clip.loop:
			frame_index = 0
		else:
			finished = one_shot
			clear_one_shot()
			break
	region_rect = clip.rects[frame_index]
	var pivot: Vector2 = clip.anchors[frame_index]
	flip_h = side == "side" and facing.x < 0.0
	if flip_h:
		pivot.x = region_rect.size.x - pivot.x
	offset = -pivot
	if not finished.is_empty():
		one_shot_finished.emit(finished)


func play_once(animation: String, direction: Vector2, max_duration: float) -> void:
	if one_shot == "death" or (one_shot == "hurt" and animation not in ["hurt", "death"]):
		return
	if not direction.is_zero_approx():
		facing = direction
	one_shot = animation
	active_clip = ""
	var clip: Dictionary = art.clips[clip_key(animation)]
	var duration := 0.0
	for frame_duration: float in clip.durations:
		duration += frame_duration
	playback_speed = maxf(1.0, duration / maxf(max_duration, 0.001))
	_process(0.0)


func clear_one_shot() -> void:
	one_shot = ""
	playback_speed = 1.0


func clip_key(animation: String) -> String:
	var key := facing_suffix() + "_" + animation
	if not phase_property.is_empty() and actor.get(phase_property) and art.clips.has("phase_" + key):
		return "phase_" + key
	return key


func spawn_death_visual(parent: Node2D) -> void:
	var clip: Dictionary = art.clips[clip_key("death")]
	var sprite := AnimatedSprite2D.new()
	sprite.name = "DeathAnimation"
	sprite.add_to_group("death_animations")
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.flip_h = facing_suffix() == "side" and facing.x < 0.0
	var frames := SpriteFrames.new()
	frames.add_animation(&"death")
	frames.set_animation_loop(&"death", false)
	frames.set_animation_speed(&"death", 10.0)
	for i in range(clip.rects.size()):
		var frame := AtlasTexture.new()
		frame.atlas = art.atlas
		frame.region = clip.rects[i]
		frame.filter_clip = true
		frames.add_frame(&"death", frame, clip.durations[i] * 10.0)
	sprite.sprite_frames = frames
	var align_frame := func() -> void:
		var pivot: Vector2 = clip.anchors[sprite.frame]
		if sprite.flip_h:
			pivot.x = clip.rects[sprite.frame].size.x - pivot.x
		sprite.offset = -pivot
	sprite.frame_changed.connect(align_frame)
	sprite.animation_finished.connect(sprite.queue_free, CONNECT_ONE_SHOT)
	parent.add_child(sprite)
	sprite.global_transform = global_transform
	sprite.global_position = actor.to_global(position)
	sprite.play(&"death")
	align_frame.call()


func facing_suffix() -> String:
	if absf(facing.x) > absf(facing.y) + 0.001:
		return "side"
	return "up" if facing.y < 0.0 else "down"
