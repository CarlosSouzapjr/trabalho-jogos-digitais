extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20, 300)
	shape.shape = rectangle
	wall.add_child(shape)
	wall.position = Vector2(55, 0)
	root.add_child(wall)
	await physics_frame
	assert(player.receive_enemy_hit(1, true, Vector2.RIGHT))
	assert(player.current_health == 5)
	assert(not player.receive_enemy_hit(1, true, Vector2.LEFT))
	assert(player.knockback_direction == Vector2.RIGHT, "Hit ignorado não muda o recuo")
	for i in range(20): player._physics_process(1.0 / 60.0)
	assert(player.position.x > 0 and player.position.x < 45, "Recuo deve parar na parede")
	assert(player.knockback_remaining == 0)
	player.equipped_item = load("res://assets/items/shield.tres")
	player.enemy_hit_grace_remaining = 0
	player.receive_enemy_hit(1, false, Vector2.LEFT)
	assert(player.current_health == 5 and player.knockback_remaining == 0, "Escudo impede dano e recuo")
	player.equipped_item = load("res://assets/items/dash.tres")
	player.enemy_hit_grace_remaining = 0
	var mask: int = player.collision_mask
	player.start_dash()
	assert(not player.receive_enemy_hit(1, true, Vector2.LEFT), "Dash protege do contato")
	assert(player.receive_enemy_hit(1, false, Vector2.LEFT))
	assert(player.dash_remaining == 0 and player.collision_mask == mask)
	assert(player.knockback_direction == Vector2.LEFT)
	print("PASS: recuo direcional, desaceleração, parede, invulnerabilidade, escudo e interrupção do dash.")
	quit()
