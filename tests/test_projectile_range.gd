extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func shot_at(position: Vector2, speed: float, distance: float) -> Node2D:
	var shot = load("res://scenes/projectile.tscn").instantiate()
	shot.position = position
	shot.direction = Vector2.RIGHT
	shot.speed = speed
	shot.max_distance = distance
	root.add_child(shot)
	shot.set_physics_process(false)
	return shot

func run_tests() -> void:
	var shot := shot_at(Vector2(1000,1000),480,240)
	shot._physics_process(0.3)
	assert(not shot.is_queued_for_deletion() and is_equal_approx(shot.distance_traveled,144))
	shot._physics_process(0.3)
	assert(shot.is_queued_for_deletion() and is_equal_approx(shot.distance_traveled,240))
	assert(shot.position.is_equal_approx(Vector2(1240,1000)))
	await process_frame
	shot = shot_at(Vector2(1000,1000),2000,240)
	shot._physics_process(1.0)
	assert(shot.is_queued_for_deletion() and is_equal_approx(shot.distance_traveled,240))
	await process_frame
	# Um tiro lento ainda pode percorrer o alcance aumentado, sem expirar em 2 s.
	shot = shot_at(Vector2(1000,1000),100,320)
	for i in range(25): shot._physics_process(0.1)
	assert(not shot.is_queued_for_deletion() and is_equal_approx(shot.distance_traveled,250))
	shot._physics_process(0.7)
	assert(shot.is_queued_for_deletion() and is_equal_approx(shot.distance_traveled,320))
	await process_frame
	var player = load("res://scenes/player.tscn").instantiate()
	player.position = Vector2(100,100)
	root.add_child(player)
	player.set_physics_process(false)
	assert(player.attack_range() == 240)
	var target = load("res://scripts/test_target.gd").new()
	target.position = Vector2(400,100)
	target.collision_layer = 2
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	shape.shape.radius = 20
	target.add_child(shape)
	var label := Label.new()
	label.name = "Label"
	target.add_child(label)
	root.add_child(target)
	await physics_frame
	player.facing_direction = Vector2.RIGHT
	player.shoot()
	var sprite = player.get_node("Sprite2D")
	assert(sprite.active_clip == "side_cast" and not sprite.flip_h)
	sprite._process(player.shot_interval * 0.5)
	assert(sprite.frame_index > 0)
	sprite._process(player.shot_interval)
	sprite._process(0.0)
	assert(sprite.active_clip == "side_idle")
	shot = get_nodes_in_group("projectiles")[0]
	var flight := shot.get_child(1) as AnimatedSprite2D
	assert(flight.animation == &"flight" and flight.sprite_frames.get_frame_count(&"flight") == 4)
	shot.set_physics_process(false)
	await physics_frame
	shot._physics_process(1.0)
	assert(target.total_damage == 0 and shot.is_queued_for_deletion())
	await process_frame
	var pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = load("res://assets/items/range_up.tres")
	root.add_child(pickup)
	player.collect_pickup(pickup)
	assert(pickup.is_queued_for_deletion() and player.attack_range() == 320)
	player.shoot()
	assert(sprite.active_clip == "side_cast" and sprite.frame_index == 0)
	shot = get_nodes_in_group("projectiles")[0]
	shot.set_physics_process(false)
	await physics_frame
	shot._physics_process(1.0)
	assert(target.total_damage == 1 and shot.is_queued_for_deletion())
	assert(not get_nodes_in_group("projectile_impacts").is_empty())
	await process_frame
	# Bônus global, permanente e cumulativo, inclusive para o tiro carregado/espectral.
	for id in ["charged","spectral"]:
		pickup = load("res://scripts/item_pickup.gd").new()
		pickup.item = load("res://assets/items/%s.tres" % id)
		root.add_child(pickup)
		player.collect_pickup(pickup)
		assert(player.attack_range() == 320)
	pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = load("res://assets/items/range_up.tres")
	root.add_child(pickup)
	player.collect_pickup(pickup)
	player.update_item_timers(100)
	assert(player.attack_range() == 400)
	print("PASS: 1,5 tile inicial, expiração exata por distância, velocidade/FPS, tiro lento, coleta, alcance de acerto e bônus global cumulativo.")
	quit()
