extends AnimatedSprite2D

const VfxStrip := preload("res://scripts/vfx_strip.gd")
const START := preload("res://assets/impact-vfx-v2/sheets/shield_bubble_start_a.png")
const LOOP := preload("res://assets/impact-vfx-v2/sheets/shield_bubble_loop_a.png")
const BREAK := preload("res://assets/impact-vfx-v2/sheets/shield_bubble_break_a.png")

@onready var player := get_parent() as CharacterBody2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_frames = SpriteFrames.new()
	VfxStrip.add_animation(sprite_frames, &"start", START, [60, 50, 60, 70, 80, 100], false)
	VfxStrip.add_animation(sprite_frames, &"loop", LOOP, [100], true)
	VfxStrip.add_animation(sprite_frames, &"break", BREAK, [50, 60, 60, 70, 80, 90, 110, 200], false)
	animation_finished.connect(on_animation_finished)
	hide()


func _process(_delta: float) -> void:
	if player.current_health <= 0 or not player.has_item_effect("shield"):
		if visible:
			stop()
			hide()
	elif player.shield_remaining() <= 0.0:
		if not visible or animation == &"break":
			show()
			play(&"start")


func show_break() -> void:
	stop()
	show()
	play(&"break")


func on_animation_finished() -> void:
	if animation == &"start" and player.has_item_effect("shield") and player.shield_remaining() <= 0.0:
		play(&"loop")
	elif animation == &"break":
		hide()
