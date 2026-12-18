extends SceneTree

var stage: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	call_deferred("run_tests")

func apply_consumable(id: String) -> Node2D:
	var pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = load("res://assets/items/%s.tres" % id)
	stage.add_child(pickup)
	player.collect_pickup(pickup)
	return pickup

func equip(id: String) -> void:
	var pickup = load("res://scripts/item_pickup.gd").new()
	pickup.item = load("res://assets/items/%s.tres" % id)
	stage.add_child(pickup)
	player.collect_pickup(pickup)

func run_tests() -> void:
	stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	player = stage.get_node("Player")
	player.set_physics_process(false)
	stage.set_physics_process(false)
	stage.get_node("DamageZone").set_physics_process(false)
	await physics_frame
	var hud = stage.get_node("Instructions/Health")
	var count := get_nodes_in_group("item_pickups").size()
	var heal_pickup = stage.get_node("Consumable_heal")
	player.collect_pickup(heal_pickup)
	assert(not heal_pickup.is_queued_for_deletion() and player.current_health == 6)
	assert(get_nodes_in_group("player_effects").is_empty())
	player.take_damage(4)
	player.collect_pickup(heal_pickup)
	assert(heal_pickup.is_queued_for_deletion() and player.current_health == 4)
	var particles := get_nodes_in_group("player_effects")
	assert(particles.size() == 1 and particles[0].animation == &"HealParticles")
	assert(player.equipped_item == null)
	await process_frame
	assert(get_nodes_in_group("item_pickups").size() == count - 1)
	player.collect_pickup(stage.get_node("Consumable_max_health"))
	assert(player.max_health == 8 and player.current_health == 6)
	assert(hud.max_health == 8 and hud.current_health == 6)
	apply_consumable("heal")
	assert(player.current_health == 8)
	apply_consumable("max_health")
	assert(player.max_health == 10 and player.current_health == 10)
	# Dano e cadência da arma base; melhorias permanentes e cumulativas.
	player.collect_pickup(stage.get_node("Consumable_damage_up"))
	assert(player.attack_damage() == 2.0 and player.equipped_item == null)
	assert(player.attack_damage(2.5) == 3.5, "+1 deve somar ao dano final do tiro carregado")
	assert(player.attack_damage(2.0) == 3.0, "+1 deve somar ao dano final do dash")
	player.shot_cooldown = 0.5
	player.collect_pickup(stage.get_node("Consumable_fire_rate_up"))
	assert(is_equal_approx(player.attack_speed(), 1.2))
	assert(is_equal_approx(player.shot_cooldown, 0.5 / 1.2))
	player.update_item_timers(100)
	assert(player.attack_damage() == 2 and is_equal_approx(player.attack_speed(), 1.2))
	# Dano é global e cumulativo; cadência continua vinculada à arma atual.
	equip("spectral")
	assert(player.attack_damage() == 2.0 and player.attack_speed() == 1.0)
	apply_consumable("damage_up")
	apply_consumable("damage_up")
	apply_consumable("fire_rate_up")
	assert(player.attack_damage() == 4 and is_equal_approx(player.attack_speed(), 1.2))
	player.shoot()
	var shots := get_nodes_in_group("projectiles")
	assert(shots[-1].damage == 4 and shots[-1].spectral)
	equip("charged")
	assert(player.attack_damage() == 4 and player.attack_speed() == 1)
	apply_consumable("damage_up")
	player.charge_elapsed = 0.5
	apply_consumable("fire_rate_up")
	assert(is_equal_approx(player.charge_duration(), 1.0 / 1.2))
	assert(is_equal_approx(player.charge_elapsed / player.charge_duration(), 0.5))
	for shot in get_nodes_in_group("projectiles"): shot.queue_free()
	await process_frame
	player.position = Vector2(480,320)
	player.shot_cooldown = 0
	Input.action_press("aim_up")
	for i in range(51): player._physics_process(1.0 / 60.0)
	Input.action_release("aim_up")
	player._physics_process(1.0 / 60.0)
	shots = get_nodes_in_group("projectiles")
	assert(shots.size() == 1 and shots[0].damage == 6.5)
	equip("shield")
	assert(player.attack_damage() == 5)
	player.take_damage(1)
	assert(player.shield_remaining() == 5 and player.current_health == 10)
	apply_consumable("fire_rate_up")
	assert(is_equal_approx(player.shield_remaining(), 5.0 / 1.2))
	player.update_item_timers(10)
	player.take_damage(1)
	assert(is_equal_approx(player.shield_remaining(), 5.0 / 1.2))
	equip("dash")
	apply_consumable("damage_up")
	player.start_dash()
	assert(player.dash_damage == 7 and player.dash_cooldown_remaining() == 1)
	apply_consumable("fire_rate_up")
	assert(is_equal_approx(player.dash_cooldown_remaining(), 1.0 / 1.2))
	for i in range(12): player.advance_dash(1.0 / 60.0)
	equip("spectral")
	assert(player.attack_damage() == 6 and is_equal_approx(player.attack_speed(), 1.2))
	assert(player.max_health == 10)
	print("PASS: cura, vida máxima/HUD, dano global preservado ao trocar armas, acúmulo, tiros, carga, escudo e dash.")
	quit()
