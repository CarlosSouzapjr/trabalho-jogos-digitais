extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var minotaur: Minotaur = $Minotaur
@onready var camera: Camera2D = $Camera2D
@onready var trigger: Area2D = $BossRoomTrigger
@onready var door: StaticBody2D = $Divider/Door
@onready var door_shape: CollisionShape2D = $Divider/Door/CollisionShape2D
@onready var status_label: Label = $Instructions/Status

var encounter_started: bool = false
var encounter_cleared: bool = false


func _ready() -> void:
	minotaur.target = player
	minotaur.navigation_region = $EnemyNavigationRegion
	minotaur.set_combat_active(false)
	minotaur.died.connect(_on_minotaur_died, CONNECT_ONE_SHOT)
	trigger.body_entered.connect(_on_boss_room_entered)
	_update_camera()


func _process(_delta: float) -> void:
	_update_camera()


func _on_boss_room_entered(body: Node2D) -> void:
	if body != player or encounter_started:
		return

	encounter_started = true
	door.visible = true
	door_shape.set_deferred("disabled", false)
	minotaur.set_combat_active(true)
	minotaur.navigation_map()
	status_label.text = "MINOTAURO — desvie dos ataques e aproveite o atordoamento!"


func _on_minotaur_died(_boss: Enemy) -> void:
	encounter_cleared = true
	door_shape.set_deferred("disabled", true)
	door.visible = false
	status_label.text = "Vitória! A passagem está aberta."


func _update_camera() -> void:
	var target_position := Vector2(clampf(player.global_position.x, 480.0, 1440.0), 320.0)
	camera.global_position = target_position
