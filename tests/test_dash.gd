extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	var target = stage.get_node("TestTarget")
	stage.set_physics_process(false)
	player.set_physics_process(false)
	stage.get_node("DamageZone").set_physics_process(false)
	target.position = Vector2(800,300)
	var second = load("res://scripts/test_target.gd").new()
	second.position = Vector2(800,250)
	second.collision_layer = 2
	var collider := CollisionShape2D.new()
	collider.shape = CircleShape2D.new()
	collider.shape.radius = 20
	second.add_child(collider)
	var caption := Label.new()
	caption.name = "Label"
	second.add_child(caption)
	stage.add_child(second)
	player.collect_pickup(stage.get_node("DashItem"))
	await physics_frame
	assert(player.has_item_effect("dash"))
	player.position = Vector2(800,370)
	Input.action_press("aim_up")
	for i in range(12): player._physics_process(1.0 / 60.0)
	assert(player.position.y < 220, "Deve atravessar os dois alvos")
	assert(is_equal_approx(target.total_damage, 2.0) and is_equal_approx(second.total_damage, 2.0))
	var effects := get_nodes_in_group("player_effects")
	assert(effects.filter(func(effect: AnimatedSprite2D) -> bool: return effect.animation == &"DashDust").size() == 2)
	assert(effects.filter(func(effect: AnimatedSprite2D) -> bool: return effect.animation == &"DashImpact").size() == 2)
	assert(get_nodes_in_group("projectiles").is_empty())
	assert(player.collision_mask == 7 and player.dash_remaining == 0)
	var end: Vector2 = player.position
	for i in range(45): player._physics_process(1.0 / 60.0)
	assert(player.position.is_equal_approx(end), "Não repetir antes de um segundo")
	assert(player.dash_cooldown_remaining() > 0.0)
	for i in range(6): player._physics_process(1.0 / 60.0)
	assert(player.position.y < end.y, "Segurar mira deve repetir após a recarga")
	Input.action_release("aim_up")
	for i in range(15): player._physics_process(1.0 / 60.0)
	assert(player.dash_remaining == 0)
	# Bate no obstáculo interno, sem atravessá-lo ou acertar o alvo atrás dele.
	player.update_item_timers(1.0)
	player.position = Vector2(580,270)
	var damage_before: float = target.total_damage
	Input.action_press("aim_right")
	for i in range(15): player._physics_process(1.0 / 60.0)
	assert(player.position.x < 632)
	assert(target.total_damage == damage_before)
	assert(player.collision_mask == 7)
	Input.action_release("aim_right")
	# Recarga preservada ao trocar e recolher o equipamento na posição padronizada.
	var remaining: float = player.dash_cooldown_remaining()
	var position_of_charged: Vector2 = stage.get_node("ChargedItem").position
	player.collect_pickup(stage.get_node("ChargedItem"))
	await process_frame
	var dropped: Node2D
	for pickup in get_nodes_in_group("item_pickups"):
		if not pickup.is_queued_for_deletion() and pickup.item.id == &"dash": dropped = pickup
	assert(dropped != null and dropped.global_position == position_of_charged)
	player.collect_pickup(dropped)
	assert(is_equal_approx(player.dash_cooldown_remaining(), remaining))
	# Parede externa continua bloqueando o dash.
	player.update_item_timers(1.0)
	player.position = Vector2(480,80)
	Input.action_press("aim_up")
	for i in range(15): player._physics_process(1.0 / 60.0)
	Input.action_release("aim_up")
	assert(player.position.y >= 41 and player.dash_remaining == 0)
	# Pause congela tanto deslocamento quanto a recarga.
	player.update_item_timers(1.0)
	player.position = Vector2(480,320)
	player.facing_direction = Vector2.RIGHT
	player.start_dash()
	player.set_physics_process(true)
	paused = true
	var before: Vector2 = player.position
	remaining = player.dash_cooldown_remaining()
	await physics_frame
	await physics_frame
	assert(player.position == before and player.dash_cooldown_remaining() == remaining)
	paused = false
	print("PASS: dash atravessa alvos, dano 2× uma vez por alvo, substitui tiros, recarga 1 s, colisões, troca e pause.")
	quit()
