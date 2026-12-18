extends Sprite2D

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
	var key := side + "_" + motion
	if not phase_property.is_empty() and actor.get(phase_property) and art.clips.has("phase_" + key):
		key = "phase_" + key

	var clip: Dictionary = art.clips[key]
	if key != active_clip:
		active_clip = key
		frame_index = 0
		elapsed = 0.0
	elapsed += delta * playback_speed
	var durations: Array = clip.durations
	while elapsed >= durations[frame_index]:
		elapsed -= durations[frame_index]
		if frame_index + 1 < durations.size():
			frame_index += 1
		elif clip.loop:
			frame_index = 0
		else:
			one_shot = ""
			playback_speed = 1.0
			break
	region_rect = clip.rects[frame_index]
	var pivot: Vector2 = clip.anchors[frame_index]
	flip_h = side == "side" and facing.x < 0.0
	if flip_h:
		pivot.x = region_rect.size.x - pivot.x
	offset = -pivot


func play_once(animation: String, direction: Vector2, max_duration: float) -> void:
	facing = direction
	one_shot = animation
	active_clip = ""
	var clip: Dictionary = art.clips[facing_suffix() + "_" + animation]
	var duration := 0.0
	for frame_duration: float in clip.durations:
		duration += frame_duration
	playback_speed = maxf(1.0, duration / maxf(max_duration, 0.001))
	_process(0.0)


func facing_suffix() -> String:
	if absf(facing.x) > absf(facing.y) + 0.001:
		return "side"
	return "up" if facing.y < 0.0 else "down"
