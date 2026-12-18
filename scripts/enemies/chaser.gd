extends Enemy
class_name Chaser

@export var target: Node2D
@export var pathfinding_enabled: bool = true
@export_range(0.01, 2.0, 0.01) var path_update_interval: float = 0.2
@export_range(1.0, 64.0, 1.0) var stopping_distance: float = 20.0
@export var debug_draw_path: bool = false

@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D

var _path_update_timer: float = 0.0
var _navigation_map_synced: bool = false


func _ready() -> void:
	super._ready()
	navigation_agent.target_desired_distance = stopping_distance
	navigation_agent.path_desired_distance = 8.0
	navigation_agent.debug_enabled = debug_draw_path
	_wait_for_navigation_map_sync()


func _physics_process(delta: float) -> void:
	navigation_agent.debug_enabled = debug_draw_path

	if not is_instance_valid(target):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			target = player

	if not is_instance_valid(target):
		move_with_knockback(Vector2.ZERO, delta)
		return

	if global_position.distance_to(target.global_position) <= stopping_distance:
		move_with_knockback(Vector2.ZERO, delta)
		return

	if not pathfinding_enabled:
		var direct_direction := global_position.direction_to(target.global_position)
		move_with_knockback(direct_direction * speed, delta)
		return

	var movement_velocity := Vector2.ZERO
	if is_instance_valid(navigation_region):
		var room_map := navigation_map()
		if not room_map.is_valid() or NavigationServer2D.map_get_iteration_id(room_map) == 0:
			move_with_knockback(Vector2.ZERO, delta)
			return
		if navigation_agent.get_navigation_map() != room_map:
			navigation_agent.set_navigation_map(room_map)
			_navigation_map_synced = true
			_path_update_timer = 0.0
	if _navigation_map_synced:
		_path_update_timer -= delta
		if _path_update_timer <= 0.0:
			navigation_agent.target_position = target.global_position
			_path_update_timer = path_update_interval

		if not navigation_agent.is_navigation_finished():
			var next_path_position := navigation_agent.get_next_path_position()
			if not navigation_agent.get_current_navigation_path().is_empty() and navigation_agent.is_target_reachable():
				var direction := global_position.direction_to(next_path_position)
				if not direction.is_zero_approx():
					movement_velocity = navigation.steer(self, direction, speed)

	move_with_knockback(movement_velocity, delta)


func _wait_for_navigation_map_sync() -> void:
	while is_inside_tree():
		var navigation_map := navigation_agent.get_navigation_map()
		if navigation_map.is_valid() and NavigationServer2D.map_get_iteration_id(navigation_map) > 0:
			_navigation_map_synced = true
			return
		await get_tree().physics_frame
