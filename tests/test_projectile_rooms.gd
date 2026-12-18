extends SceneTree

func _initialize() -> void:
	call_deferred("run_tests")

func make_shot(stage: Node2D, position: Vector2, direction: Vector2, spectral: bool = false, enemy: bool = false) -> Node2D:
	var scene := "res://scenes/enemies/enemy_projectile.tscn" if enemy else "res://scenes/projectile.tscn"
	var shot = load(scene).instantiate()
	shot.position = position
	shot.direction = direction
	shot.speed = 2000.0
	if not enemy: shot.spectral = spectral
	stage.add_child(shot)
	shot.set_physics_process(false)
	return shot

func run_tests() -> void:
	var stage = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(stage)
	stage.get_node("Player").set_physics_process(false)
	await physics_frame
	for spectral in [false,true]:
		for data in [[Vector2(920,320),Vector2.RIGHT],[Vector2(40,320),Vector2.LEFT],[Vector2(480,600),Vector2.DOWN]]:
			var shot := make_shot(stage,data[0],data[1],spectral)
			await physics_frame
			shot._physics_process(0.1)
			assert(shot.is_queued_for_deletion(), "Tiro não pode atravessar portas")
			assert(shot.global_position.distance_to(data[0]) <= 40.1)
			await process_frame
	# O tiro não é removido por atravessar a área equivalente a uma tela dentro da mesma sala.
	var shot := make_shot(stage,Vector2(900,1000),Vector2.RIGHT)
	await physics_frame
	shot._physics_process(0.1)
	assert(not shot.is_queued_for_deletion() and shot.global_position.x > 960)
	shot.queue_free()
	await process_frame
	# Uma hitbox vizinha não recebe dano só por se estender através da porta.
	var target = stage.get_node("TestTarget")
	target.position = Vector2(965,320)
	await physics_frame
	await physics_frame
	shot = make_shot(stage,Vector2(920,320),Vector2.RIGHT,true)
	await physics_frame
	shot._physics_process(0.1)
	assert(shot.is_queued_for_deletion() and target.total_damage == 0)
	await process_frame
	# Projétil inimigo também não atinge o jogador do outro lado da porta.
	target.position = Vector2(800,270)
	var player = stage.get_node("Player")
	player.position = Vector2(950,320)
	await physics_frame
	await physics_frame
	shot = make_shot(stage,Vector2(1000,320),Vector2.LEFT,false,true)
	await physics_frame
	shot._physics_process(0.1)
	assert(shot.is_queued_for_deletion() and player.current_health == 6)
	await process_frame
	stage.queue_free()
	await process_frame
	# Porta real do mapa procedural: a limitação acompanha a geometria gerada.
	var floor = load("res://scenes/generated_floor.tscn").instantiate()
	floor.floor_seed = 42
	root.add_child(floor)
	floor.get_node("Player").set_physics_process(false)
	await physics_frame
	for passage in floor.layout.passages:
		if passage.a != 0 and passage.b != 0: continue
		var outward := Vector2(passage.direction) * (1.0 if passage.a == 0 else -1.0)
		var edge := (Vector2(passage.cell) + (Vector2.ONE + Vector2(passage.direction)) / 2.0) * Vector2(960,640)
		shot = make_shot(floor,edge - outward * 40.0,outward)
		await physics_frame
		shot._physics_process(0.1)
		assert(shot.is_queued_for_deletion())
		break
	# Sala em L: pode cruzar células da mesma sala, mas não sair e voltar num único frame.
	var limit = load("res://scripts/projectile_room_limit.gd").new()
	limit.enforced = true
	limit.regions.assign([Rect2(0,0,10,10),Rect2(10,0,10,10),Rect2(0,10,10,10)])
	assert(limit.limit_motion(Vector2(2,5),Vector2(15,0)) == Vector2(15,0))
	assert(not limit.leaving_room)
	var clipped: Vector2 = limit.limit_motion(Vector2(8,15),Vector2(7,-7))
	assert(limit.leaving_room and clipped.length() < Vector2(7,-7).length())
	assert(clipped.is_equal_approx(Vector2(2,-2)))
	print("PASS: portas, tiros normais/espectrais/inimigos, alvos na outra sala, sala grande, mapa procedural e limite de sala em L.")
	quit()
