extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var treant: ElderTreant = $ElderTreant
@onready var camera: Camera2D = $Camera2D
@onready var trigger: Area2D = $BossRoomTrigger
@onready var door: StaticBody2D = $Divider/Door
@onready var door_shape: CollisionShape2D = $Divider/Door/CollisionShape2D
@onready var status_label: Label = $Instructions/Status


func _ready() -> void:
	treant.target = player
	treant.navigation_region = $EnemyNavigationRegion
	treant.arena_bounds = Rect2(to_global(Vector2(972, 24)), Vector2(924, 592))
	treant.set_combat_active(false)
	treant.died.connect(_on_treant_died, CONNECT_ONE_SHOT)
	trigger.body_entered.connect(_on_arena_entered)
	_update_camera()


func _process(_delta: float) -> void:
	_update_camera()


func _on_arena_entered(body: Node2D) -> void:
	if body != player:
		return
	trigger.body_entered.disconnect(_on_arena_entered)
	door.show()
	door_shape.set_deferred("disabled", false)
	treant.set_combat_active(true)
	status_label.text = "ELDER TREANT"


func _on_treant_died(_boss: Enemy) -> void:
	door_shape.set_deferred("disabled", true)
	door.hide()
	status_label.text = "Vitória! A passagem está aberta."


func _update_camera() -> void:
	camera.position = Vector2(clampf(player.position.x, 480.0, 1440.0), 320.0)
