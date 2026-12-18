extends SceneTree


func _initialize() -> void:
	root.add_child.call_deferred(Suite.new())


class Suite extends Node2D:
	const MINOTAUR_SCENE := preload("res://scenes/enemies/bosses/minotaur.tscn")
	const TEST_ROOM := preload("res://scenes/enemies/bosses/minotaur_test_room.tscn")
	const GENERATOR := preload("res://scripts/floor_generator.gd")

	var death_count := 0


	func _ready() -> void:
		run_tests.call_deferred()


	func run_tests() -> void:
		var checks: Array[Callable] = [
			check_instantiation_damage_and_death, check_cleave_hit_and_dodge,
			check_charge_direction_continuity_and_wall, check_charge_stops_at_obstacle,
			check_enrage_phase, check_test_room_encounter, check_generated_floor_progression,
		]
		for check in checks:
			if not await check.call():
				get_tree().quit(1)
				return
		print("PASS: HP, cleave, investidas, colisões, segunda fase, sala e progressão do Minotauro.")
		get_tree().quit()


	func check_instantiation_damage_and_death() -> bool:
		var boss := MINOTAUR_SCENE.instantiate() as Minotaur
		add_child(boss)
		await get_tree().physics_frame
		assert(boss.current_health == 60.0)
		assert(boss.max_health == 60)
		assert(boss.speed == 110.0 and boss.charge_cooldown == 4.5)
		assert(is_equal_approx(boss.double_dash_chance, 0.8))
		boss.take_damage(5.0)
		assert(boss.current_health == 55.0)
		assert(boss.health_bar.value == 55.0)
		death_count = 0
		boss.died.connect(_on_boss_died)
		boss.take_damage(1000.0)
		assert(boss.current_state == Minotaur.State.DEAD)
		await get_tree().process_frame
		assert(death_count == 1 and not is_instance_valid(boss))
		return true


	func check_cleave_hit_and_dodge() -> bool:
		var arena := _new_test_room()
		var boss := arena.get_node("Minotaur") as Minotaur
		var player := arena.get_node("Player") as CharacterBody2D
		player.global_position = Vector2(1200, 320)
		for _frame in range(5):
			await get_tree().physics_frame
		assert(arena.encounter_started)
		player.set_physics_process(false)
		boss.global_position = Vector2(1400, 320)
		player.global_position = Vector2(1450, 320)
		for _frame in range(40):
			if boss.current_state == Minotaur.State.CLEAVE_WINDUP:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CLEAVE_WINDUP)
		assert(boss.attack_direction.dot(Vector2.RIGHT) > 0.99)
		for _frame in range(45):
			if boss.current_state == Minotaur.State.CLEAVE:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CLEAVE)
		for _frame in range(5):
			await get_tree().physics_frame
		assert(player.current_health == 4, "Cleave deve causar exatamente um coração de dano.")
		for _frame in range(5):
			await get_tree().physics_frame
		assert(player.current_health == 4, "Cleave não deve aplicar dano repetidamente.")
		arena.queue_free()
		await get_tree().process_frame

		arena = _new_test_room()
		boss = arena.get_node("Minotaur") as Minotaur
		player = arena.get_node("Player") as CharacterBody2D
		player.global_position = Vector2(1200, 320)
		for _frame in range(5):
			await get_tree().physics_frame
		assert(arena.encounter_started)
		player.set_physics_process(false)
		boss.global_position = Vector2(1400, 320)
		player.global_position = Vector2(1450, 320)
		for _frame in range(40):
			if boss.current_state == Minotaur.State.CLEAVE_WINDUP:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CLEAVE_WINDUP)
		player.global_position = Vector2(1350, 320)
		for _frame in range(45):
			if boss.current_state == Minotaur.State.CLEAVE:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CLEAVE)
		for _frame in range(12):
			await get_tree().physics_frame
		assert(player.current_health == 6, "O jogador deve poder esquivar do arco do golpe.")
		arena.queue_free()
		await get_tree().process_frame
		return true


	func check_charge_direction_continuity_and_wall() -> bool:
		var arena := _new_test_room()
		var boss := arena.get_node("Minotaur") as Minotaur
		var player := arena.get_node("Player") as CharacterBody2D
		player.global_position = Vector2(1200, 320)
		for _frame in range(5):
			await get_tree().physics_frame
		assert(arena.encounter_started)
		player.set_physics_process(false)
		boss.global_position = Vector2(1300, 320)
		player.global_position = Vector2(1450, 320)
		for _frame in range(40):
			if boss.current_state == Minotaur.State.CHARGE_WINDUP:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHARGE_WINDUP)
		var locked_direction := boss.attack_direction
		player.global_position = Vector2(1450, 420)
		for _frame in range(4):
			await get_tree().physics_frame
		assert(boss.attack_direction.is_equal_approx(locked_direction))
		assert(locked_direction.dot(Vector2.RIGHT) > 0.99)
		for _frame in range(60):
			if boss.current_state == Minotaur.State.CHARGE:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHARGE)
		player.global_position = Vector2(1450, 320)
		var saw_stun := false
		for _frame in range(150):
			await get_tree().physics_frame
			if boss.current_state == Minotaur.State.STUN:
				saw_stun = true
				break
		assert(saw_stun, "A investida deve terminar em atordoamento ao atingir a parede.")
		assert(boss.charge_cooldown_remaining == 0.0)
		assert(boss.global_position.x > player.global_position.x + 50.0,
			"A colisão com o jogador não deve interromper a investida.")
		assert(player.current_health == 4, "A investida deve atingir o jogador uma única vez.")
		for _frame in range(12):
			await get_tree().physics_frame
		assert(player.current_health == 4, "A mesma investida não deve aplicar dano repetido.")
		for _frame in range(150):
			if boss.current_state == Minotaur.State.CHASE:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHASE,
			"O boss deve se recuperar do atordoamento e voltar ao combate.")
		assert(is_equal_approx(boss.charge_cooldown_remaining, boss.charge_cooldown),
			"O cooldown começa após o atordoamento e a recuperação.")
		arena.queue_free()
		await get_tree().process_frame
		return true


	func check_charge_stops_at_obstacle() -> bool:
		var arena := _new_test_room()
		var boss := arena.get_node("Minotaur") as Minotaur
		var player := arena.get_node("Player") as CharacterBody2D
		player.global_position = Vector2(1200, 320)
		for _frame in range(5):
			await get_tree().physics_frame
		assert(arena.encounter_started)
		player.set_physics_process(false)
		boss.global_position = Vector2(1140, 230)
		player.global_position = Vector2(1400, 230)
		for _frame in range(60):
			if boss.current_state == Minotaur.State.CHARGE_WINDUP:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHARGE_WINDUP)
		for _frame in range(80):
			if boss.current_state == Minotaur.State.STUN:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.STUN,
			"A investida deve parar e atordoar ao colidir com o obstáculo.")
		assert(boss.global_position.x < 1194.0, "O boss não deve atravessar o obstáculo sólido.")
		assert(player.current_health == 6, "O obstáculo deve proteger o jogador da investida.")
		var impact_x := boss.global_position.x
		for _frame in range(18):
			await get_tree().physics_frame
		var recoil := impact_x - boss.global_position.x
		assert(absf(recoil - boss.charge_recoil_distance) <= 1.0,
			"Recuo esperado em torno de %.1f px, observado %.3f px." % [boss.charge_recoil_distance, recoil])
		arena.queue_free()
		await get_tree().process_frame
		return true


	func check_enrage_phase() -> bool:
		var arena := _new_test_room()
		var boss := arena.get_node("Minotaur") as Minotaur
		var player := arena.get_node("Player") as CharacterBody2D
		player.set_physics_process(false)
		boss.set_combat_active(false)
		boss.take_damage(30.0)
		assert(boss.current_state == Minotaur.State.ENRAGE)
		assert(boss.enrage_triggered and not boss.enrage_pending)
		assert(boss.health_bar.value == 30.0)
		boss.charge_cooldown_remaining = 2.0
		boss.set_combat_active(true)
		player.global_position = Vector2(1500, 320)
		boss.global_position = Vector2(1200, 320)
		for _frame in range(60):
			if boss.current_state == Minotaur.State.CHASE:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHASE)
		for _frame in range(2):
			await get_tree().physics_frame
		assert(is_equal_approx(boss.velocity.length(), 132.0),
			"A segunda fase deve aumentar a velocidade de perseguição em 20%.")
		boss.take_damage(1.0)
		assert(boss.current_state != Minotaur.State.ENRAGE,
			"A transição de fase só deve ocorrer uma vez.")
		seed(42)
		boss.double_dash_chance = 1.0
		boss.charge_cooldown_remaining = 0.0
		boss.global_position = Vector2(1140, 230)
		player.global_position = Vector2(1400, 230)
		for _frame in range(20):
			if boss.current_state == Minotaur.State.CHARGE_WINDUP:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHARGE_WINDUP)
		for _frame in range(60):
			if boss.current_state == Minotaur.State.CHARGE:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.CHARGE)
		await get_tree().physics_frame
		assert(is_equal_approx(boss.velocity.length(), 562.5),
			"A segunda fase deve aumentar a velocidade da investida em 25%.")
		for _frame in range(30):
			if boss.current_state == Minotaur.State.DOUBLE_DASH_RECOIL:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.DOUBLE_DASH_RECOIL,
			"O primeiro impacto deve recuar sem atordoar.")
		player.global_position = Vector2(boss.global_position.x - boss.charge_recoil_distance, 450)
		for _frame in range(20):
			if boss.current_state == Minotaur.State.DOUBLE_DASH_WINDUP:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.DOUBLE_DASH_WINDUP)
		assert(boss.attack_direction.dot(Vector2.DOWN) > 0.99)
		assert(boss.charge_cooldown_remaining == 0.0)
		for _frame in range(100):
			if boss.current_state == Minotaur.State.STUN:
				break
			await get_tree().physics_frame
		assert(boss.current_state == Minotaur.State.STUN, "O segundo impacto deve atordoar.")
		arena.queue_free()
		await get_tree().process_frame
		return true


	func check_test_room_encounter() -> bool:
		var arena := _new_test_room()
		var boss := arena.get_node("Minotaur") as Minotaur
		var player := arena.get_node("Player") as CharacterBody2D
		var door_shape := arena.get_node("Divider/Door/CollisionShape2D") as CollisionShape2D
		assert(not arena.encounter_started and door_shape.disabled)
		assert(not boss.combat_active and not boss.boss_hud.visible)
		player.global_position = Vector2(1200, 320)
		for _frame in range(5):
			await get_tree().physics_frame
		assert(arena.encounter_started)
		player.set_physics_process(false)
		assert(arena.encounter_started and not door_shape.disabled)
		assert(boss.combat_active and boss.boss_hud.visible)
		boss.take_damage(1000.0)
		await get_tree().physics_frame
		assert(arena.encounter_cleared and door_shape.disabled)
		arena.queue_free()
		await get_tree().process_frame
		return true


	func check_generated_floor_progression() -> bool:
		var stage = load("res://scenes/generated_floor.tscn").instantiate()
		stage.floor_seed = 42
		add_child(stage)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var player := stage.get_node("Player") as CharacterBody2D
		player.set_physics_process(false)
		player.set_health(4)
		player.equipped_item = load("res://assets/items/shield.tres")
		var boss_room: Node2D = stage.room_nodes[stage.layout.boss]
		player.global_position = boss_room.to_global(GENERATOR.UNIT / 2.0)
		for _frame in range(4):
			await get_tree().physics_frame
		assert(stage.floor_number == 1)
		assert(stage.boss_spawned and not stage.boss_defeated)
		assert(stage.active_encounter == stage.layout.boss)
		var bosses := get_tree().get_nodes_in_group("enemies").filter(
			func(enemy: Node) -> bool: return enemy is Minotaur)
		assert(bosses.size() == 1, "A sala do primeiro andar deve conter exatamente um Minotaur.")
		var boss := bosses[0] as Minotaur
		assert(boss.global_position.distance_to(player.global_position) > 100.0,
			"O Minotaur deve nascer afastado da entrada do jogador.")
		for door: StaticBody2D in stage.room_doors[stage.layout.boss]:
			assert(not (door.get_child(0) as CollisionShape2D).disabled)

		player.global_position = boss_room.to_global(GENERATOR.UNIT / 2.0 + Vector2.DOWN * 176.0)
		boss.take_damage(1000.0)
		await get_tree().process_frame
		await get_tree().physics_frame
		assert(stage.boss_defeated and stage.active_boss == null)
		assert(stage.active_encounter == -1 and stage.cleared_rooms.has(stage.layout.boss))
		assert(stage.room_nodes[stage.layout.boss].has_node("FloorExit"))
		for door: StaticBody2D in stage.room_doors[stage.layout.boss]:
			assert((door.get_child(0) as CollisionShape2D).disabled)
		var pickups := get_tree().get_nodes_in_group("item_pickups")
		assert(pickups.filter(func(node: Node) -> bool: return node.item.id != &"heal").size() == 2,
			"A morte real do boss deve liberar a recompensa sem duplicá-la.")
		assert(stage.floor_number == 1, "A saída exige interação mesmo com o jogador sobre ela.")
		assert(not stage.changing_floor, "Matar o boss sobre a escada não deve iniciar a transição.")

		var first_exit: Area2D = stage.floor_exit
		player.global_position = stage.room_nodes[0].global_position + GENERATOR.UNIT / 2.0
		for _frame in range(3):
			await get_tree().physics_frame
		player.global_position = boss_room.to_global(GENERATOR.UNIT / 2.0)
		for _frame in range(3):
			await get_tree().physics_frame
		assert(stage.boss_defeated and stage.active_boss == null)
		assert(get_tree().get_nodes_in_group("enemies").filter(
			func(enemy: Node) -> bool: return enemy is Minotaur).is_empty(),
			"Retornar à sala concluída não deve recriar o boss.")
		assert(stage.floor_exit == first_exit and get_tree().get_nodes_in_group("item_pickups") == pickups,
			"Revisitar não deve duplicar a saída ou a recompensa.")
		assert(stage.boss_scene_for_floor(2) == preload("res://scenes/enemies/bosses/lich.tscn"))
		assert(not stage.try_use_floor_exit(), "Interagir fora da escada não deve avançar o andar.")

		player.global_position = first_exit.global_position
		for _frame in range(4):
			await get_tree().physics_frame
		assert(stage.floor_number == 1 and not stage.changing_floor)
		assert(stage.try_use_floor_exit())
		for _frame in range(20):
			await get_tree().physics_frame
			if stage.floor_number == 2:
				break
		assert(stage.floor_number == 2, "A saída liberada deve avançar ao próximo andar.")
		assert(player.current_health == 4 and player.equipped_item.id == &"shield",
			"Vida e item do jogador devem persistir entre andares.")
		stage.queue_free()
		await get_tree().process_frame
		return true


	func _new_test_room() -> Node2D:
		var arena := TEST_ROOM.instantiate() as Node2D
		add_child(arena)
		return arena


	func _on_boss_died(_boss: Enemy) -> void:
		death_count += 1
