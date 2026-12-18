extends Node2D

@onready var player: CharacterBody2D = $Player
@onready var lich: Lich = $Lich
@onready var camera: Camera2D = $Camera2D
@onready var trigger: Area2D = $BossRoomTrigger
@onready var door: StaticBody2D = $Divider/Door
@onready var door_shape: CollisionShape2D = $Divider/Door/CollisionShape2D
@onready var status_label: Label = $Instructions/Status

var enemies_remaining := 1


func _ready() -> void:
	lich.target = player
	lich.navigation_region = $EnemyNavigationRegion
	lich.arena_bounds = Rect2(to_global(Vector2(972, 24)), Vector2(924, 592))
	lich.set_combat_active(false)
	lich.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	child_entered_tree.connect(_on_arena_child_entered)
	trigger.body_entered.connect(_on_arena_entered)
	_update_camera()


func _process(_delta: float) -> void:
	_update_camera()


func _on_arena_entered(body: Node2D) -> void:
	if body != player:
		return
	trigger.body_entered.disconnect(_on_arena_entered)
	door.visible = true
	door_shape.set_deferred("disabled", false)
	lich.set_combat_active(true)
	status_label.text = "LICH"


func _on_arena_child_entered(node: Node) -> void:
	if node is Enemy:
		enemies_remaining += 1
		node.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)


func _on_enemy_died(enemy: Enemy) -> void:
	enemies_remaining -= 1
	if enemies_remaining > 0:
		if is_instance_valid(lich) and enemy == lich:
			status_label.text = "Derrote os inimigos restantes."
		return
	door_shape.set_deferred("disabled", true)
	door.hide()
	status_label.text = "Vitória! A passagem está aberta."


func _update_camera() -> void:
	camera.position = Vector2(clampf(player.position.x, 480.0, 1440.0), 320.0)
