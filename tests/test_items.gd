extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func clear_shots() -> void:
	for shot in get_nodes_in_group("projectiles"):
		shot.queue_free()
	await process_frame

func dropped_item(id: StringName) -> Node2D:
	for pickup in get_nodes_in_group("item_pickups"):
		if not pickup.is_queued_for_deletion() and pickup.item.id == id:
			return pickup
	return null

func advance_shot(shot: Node2D) -> void:
	for i in range(80):
		if shot.is_queued_for_deletion(): break
		shot._physics_process(1.0 / 60.0)
	await process_frame

func run_tests() -> void:
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	var player = stage.get_node("Player")
	var target = stage.get_node("TestTarget")
	stage.set_physics_process(false)
	player.set_physics_process(false)
	stage.get_node("DamageZone").set_physics_process(false)
	await physics_frame
	assert(player.equipped_item == null)
	assert(get_nodes_in_group("item_pickups").size() == 9)
	player.global_position = stage.get_node("SpectralItem").global_position + Vector2(0, -40)
	assert(player.nearest_pickup() == stage.get_node("SpectralItem"))
	Input.action_press("interact")
	player.set_physics_process(true)
	await physics_frame
	await physics_frame
	player.set_physics_process(false)
	Input.action_release("interact")
	await process_frame
	assert(player.has_item_effect("spectral"))
	assert(get_nodes_in_group("item_pickups").size() == 8)
	var pickup_position: Vector2 = stage.get_node("ChargedItem").global_position
	player.collect_pickup(stage.get_node("ChargedItem"))
	await process_frame
	assert(player.has_item_effect("charged"))
	assert(dropped_item(&"spectral") != null)
	assert(dropped_item(&"spectral").global_position == pickup_position)
	assert(get_nodes_in_group("item_pickups").size() == 8)
	# Segurar carrega, soltar dispara na última direção; carga completa multiplica dano e forma.
	player.position = Vector2(800,360)
	Input.action_press("aim_up")
	for i in range(61): player._physics_process(1.0 / 60.0)
	assert(get_nodes_in_group("projectiles").is_empty())
	assert(is_equal_approx(player.charge_elapsed, 1.0))
	Input.action_release("aim_up")
	player._physics_process(1.0 / 60.0)
	var shot = get_nodes_in_group("projectiles")[0]
	shot.set_physics_process(false)
	assert(is_equal_approx(shot.damage, player.base_damage * 2.5))
	assert(shot.radius == 12 and shot.get_node("CollisionShape2D").shape.radius == 12)
	assert(shot.direction.is_equal_approx(Vector2.UP))
	await physics_frame
	await advance_shot(shot)
	assert(is_equal_approx(target.last_damage, 2.5))
	# Soltar cedo produz um tiro normal.
	player.shot_cooldown = 0
	Input.action_press("aim_up")
	player._physics_process(0.1)
	Input.action_release("aim_up")
	player._physics_process(0.01)
	shot = get_nodes_in_group("projectiles")[0]
	assert(shot.damage == 1.0 and shot.radius == 6.0)
	await clear_shots()
	# Escudo bloqueia um hit completo, recebe dano durante recarga e volta a bloquear.
	player.collect_pickup(stage.get_node("ShieldItem"))
	await process_frame
	var shield_visual = player.get_node("ShieldVisual")
	shield_visual._process(0.0)
	assert(shield_visual.visible and shield_visual.animation == &"start")
	shield_visual.on_animation_finished()
	assert(shield_visual.animation == &"loop")
	player.take_damage(2)
	assert(player.current_health == 6 and player.shield_remaining() == 5)
	assert(shield_visual.visible and shield_visual.animation == &"break")
	shield_visual.on_animation_finished()
	assert(not shield_visual.visible)
	player.take_damage(1)
	assert(player.current_health == 5)
	player.collect_pickup(dropped_item(&"charged"))
	await process_frame
	assert(not player.has_item_effect("shield"))
	player.collect_pickup(dropped_item(&"shield"))
	await process_frame
	assert(player.shield_remaining() == 5, "Troca não deve restaurar o escudo")
	player.update_item_timers(5)
	shield_visual._process(0.0)
	assert(shield_visual.visible and shield_visual.animation == &"start")
	player.take_damage(1)
	assert(player.current_health == 5 and player.shield_remaining() == 5)
	# Projétil normal para no obstáculo; espectral atinge o alvo atrás dele.
	player.position = Vector2(580,270)
	player.facing_direction = Vector2.RIGHT
	var previous_damage: float = target.total_damage
	player.shoot()
	shot = get_nodes_in_group("projectiles")[0]
	shot.set_physics_process(false)
	await physics_frame
	await advance_shot(shot)
	assert(target.total_damage == previous_damage)
	player.collect_pickup(dropped_item(&"spectral"))
	await process_frame
	player.shoot()
	shot = get_nodes_in_group("projectiles")[0]
	shot.set_physics_process(false)
	await physics_frame
	await advance_shot(shot)
	assert(target.total_damage == previous_damage + 1)
	# Paredes externas continuam sólidas, mesmo para tiros espectrais.
	player.position = Vector2(480,50)
	player.facing_direction = Vector2.UP
	player.shoot()
	shot = get_nodes_in_group("projectiles")[0]
	shot.set_physics_process(false)
	await physics_frame
	await advance_shot(shot)
	assert(get_nodes_in_group("projectiles").is_empty())
	# Infraestrutura de consumíveis: efeito temporário expira sem trocar equipamento.
	var definition = load("res://scripts/item_definition.gd").new()
	definition.kind = 1
	definition.effect = "stat_boost"
	definition.title = "Consumível de teste"
	definition.speed_bonus = 10
	definition.damage_bonus = 2
	definition.duration = 0.1
	var pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = definition
	stage.add_child(pickup)
	player.collect_pickup(pickup)
	assert(player.has_item_effect("spectral") and player.stat_bonus("speed_bonus") == 10)
	player.update_item_timers(0.2)
	assert(player.stat_bonus("speed_bonus") == 0)
	definition = definition.duplicate()
	definition.duration = 0
	pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = definition
	stage.add_child(pickup)
	player.collect_pickup(pickup)
	player.update_item_timers(100)
	assert(player.stat_bonus("damage_bonus") == 2)
	target.set_process(false)
	target._process(1.1)
	assert(target.dps == 0.0)
	target.take_damage(1.0)
	target._process(0.5)
	target.take_damage(2.5)
	assert(target.dps == 3.5)
	target._process(0.51)
	assert(target.dps == 2.5)
	target._process(0.5)
	assert(target.dps == 0.0)
	assert("DPS:" in target.caption.text and "Total:" not in target.caption.text)
	print("PASS: coleta, troca na posição do item, carga/dano/tamanho, DPS, obstáculos/paredes, escudo/recarga e consumíveis.")
	quit()
