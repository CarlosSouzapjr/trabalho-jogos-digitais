extends Node2D
## A fase escolhe a sala ativa e posiciona a câmera sem alterar o jogador.

@export var transition_speed: float = 1800.0
@export var follow_speed: float = 4.0
@export var aim_lookahead: float = 50.0

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera2D
@onready var rooms: Node2D = $Rooms
@onready var room_label: Label = $Instructions/Title

var active_room: Node2D
var transitioning: bool = false


func _ready() -> void:
	if not player.died.is_connected(on_player_died):
		player.died.connect(on_player_died)
	if get_tree().current_scene == self:
		GameFlow.state = GameFlow.State.PLAYING
	room_label.hide()
	if has_node("Instructions/Controls"):
		$Instructions/Controls.hide()
	add_start_tutorial()
	update_active_room()
	camera.global_position = camera_target()
	transitioning = false
	camera.reset_smoothing()


func add_start_tutorial() -> void:
	var start: Node2D = rooms.get_child(0)
	if start.has_node("FloorTutorial"):
		return
	var tutorial := preload("res://scripts/floor_tutorial.gd").new()
	tutorial.name = "FloorTutorial"
	tutorial.position = start.get_meta("size") * Vector2(0.5, 0.20)
	start.add_child(tutorial)


func on_player_died() -> void:
	if get_tree().current_scene != self:
		return
	var number: int = get("floor_number") if "floor_number" in self else 1
	GameFlow.game_over(number)


func _physics_process(delta: float) -> void:
	update_active_room()
	var target := camera_target()
	if transitioning:
		camera.global_position = camera.global_position.move_toward(target, transition_speed * delta)
		if camera.global_position.is_equal_approx(target):
			transitioning = false
	else:
		camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-follow_speed * delta))
		# Impede que o acompanhamento mostre o exterior da sala.
		camera.global_position = clamp_camera(camera.global_position)


func update_active_room() -> void:
	for room: Node2D in rooms.get_children():
		var bounds := Rect2(room.global_position, room.get_meta("size"))
		if bounds.has_point(player.global_position):
			if active_room != room:
				active_room = room
				transitioning = true
				room_label.text = room.get_meta("title")
			return


func camera_target() -> Vector2:
	var target := player.global_position
	if GameSettings.active_cam:
		var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if not aim.is_zero_approx():
			target += player.facing_direction * aim_lookahead
	return clamp_camera(target)


func clamp_camera(point: Vector2) -> Vector2:
	var bounds := Rect2(active_room.global_position, active_room.get_meta("size"))
	return clamp_to_bounds(point, bounds)


func clamp_to_bounds(point: Vector2, bounds: Rect2) -> Vector2:
	var half_view := get_viewport_rect().size / camera.zoom / 2.0
	var center := bounds.get_center()
	var result := center
	if bounds.size.x > half_view.x * 2.0:
		result.x = clampf(point.x, bounds.position.x + half_view.x, bounds.end.x - half_view.x)
	if bounds.size.y > half_view.y * 2.0:
		result.y = clampf(point.y, bounds.position.y + half_view.y, bounds.end.y - half_view.y)
	return result
