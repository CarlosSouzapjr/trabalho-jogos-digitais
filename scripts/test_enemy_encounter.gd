extends Node2D
## Cinco tipos de inimigo na sala grande, ativos somente enquanto ela é visitada.

@export var room_path: NodePath = NodePath("../Rooms/Large")
@export var player_path: NodePath = NodePath("../Player")

@onready var room: Node2D = get_node(room_path)
@onready var player: CharacterBody2D = get_node(player_path)
@onready var enemies: Node2D = $Enemies

var encounter_active: bool = false


func _ready() -> void:
	process_physics_priority = 20
	global_position = room.global_position
	for enemy in enemies.get_children():
		enemy.target = player
		enemy.navigation_region = $Navigation
	update_activation()


func update_activation() -> void:
	var bounds := Rect2(room.global_position, room.get_meta("size"))
	encounter_active = bounds.has_point(player.global_position)
	enemies.process_mode = Node.PROCESS_MODE_INHERIT if encounter_active else Node.PROCESS_MODE_DISABLED


func _physics_process(_delta: float) -> void:
	update_activation()
	var bounds := Rect2(room.global_position, room.get_meta("size")).grow(-48.0)
	for enemy in enemies.get_children():
		if enemy is Enemy:
			# Mantém o encontro dentro da sala, inclusive próximo à passagem de entrada.
			enemy.global_position = enemy.global_position.clamp(bounds.position, bounds.end)
