extends CharacterBody2D
## Movimentação vista de cima, com resposta imediata e sem gravidade.

signal health_changed(current: int, maximum: int)
signal item_changed(item: Resource)
signal died

@export var move_speed: float = 240.0
@export var shot_interval: float = 0.5
## Vida em meios corações: 6 unidades equivalem a 3 corações completos.
@export_range(1, 40, 1) var max_health: int = 6
@export var base_damage: float = 1.0
@export var enemy_hit_grace_time: float = 0.75
@export var base_range_tiles: float = 1.5
@export var knockback_speed: float = 760.0
@export var knockback_duration: float = 0.18

const TILE_SIZE := 160.0

const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")
const PICKUP_SCRIPT := preload("res://scripts/item_pickup.gd")
const ActorShadow := preload("res://scripts/actor_shadow.gd")
const PlayerEffects := preload("res://scripts/player_effects.gd")

var facing_direction: Vector2 = Vector2.DOWN
var shot_cooldown: float = 0.0
var current_health: int = 6
var equipped_item: Resource
var charge_elapsed: float = 0.0
var was_aiming: bool = false
var shield_cooldowns: Dictionary = {}
var stat_effects: Array[Dictionary] = []
var dash_cooldowns: Dictionary = {}
var dash_remaining: float = 0.0
var dash_direction: Vector2 = Vector2.ZERO
var dash_speed: float = 0.0
var dash_damage: float = 0.0
var dash_hits: Dictionary = {}
var dash_original_mask: int = 7
var global_damage_bonus: float = 0.0
var weapon_speed_bonuses: Dictionary = {}
var enemy_hit_grace_remaining: float = 0.0
var range_bonus_tiles: float = 0.0
var knockback_remaining: float = 0.0
var knockback_direction := Vector2.ZERO
var pickup_prompt: Control
var interact_with_environment: Callable

@onready var aim_indicator: Node2D = $AimIndicator
@onready var shield_visual: AnimatedSprite2D = $ShieldVisual
@onready var player_sprite := $Sprite2D


func _ready() -> void:
	pickup_prompt = preload("res://scripts/input_prompt.gd").new()
	pickup_prompt.name = "PickupPrompt"
	pickup_prompt.action = &"interact"
	pickup_prompt.animated = true
	pickup_prompt.position = Vector2(-28, -74)
	pickup_prompt.size = Vector2(56, 36)
	pickup_prompt.z_index = 10
	pickup_prompt.hide()
	add_child(pickup_prompt)
	ActorShadow.ensure(self, $CollisionShape2D)
	player_sprite.one_shot_finished.connect(on_player_animation_finished)
	current_health = max_health
	aim_indicator.rotation = facing_direction.angle()
	health_changed.emit(current_health, max_health)


func _process(_delta: float) -> void:
	pickup_prompt.visible = current_health > 0 and nearest_pickup() != null


func take_damage(amount: int = 1, hit_direction: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0:
		return
	if current_health <= 0:
		return
	if has_item_effect("shield") and shield_remaining() <= 0.0:
		shield_cooldowns[equipped_item.id] = equipped_item.shield_cooldown / attack_speed()
		shield_visual.show_break()
		queue_redraw()
		return
	start_knockback(hit_direction)
	set_health(current_health - amount)


func start_knockback(hit_direction: Vector2) -> void:
	knockback_direction = hit_direction.normalized() if not hit_direction.is_zero_approx() else -facing_direction
	knockback_remaining = maxf(0.0, knockback_duration)
	# Um hit de projétil pode interromper o dash e deve restaurar as colisões.
	if dash_remaining > 0.0:
		dash_remaining = 0.0
		collision_mask = dash_original_mask


func heal(amount: int = 1) -> void:
	if amount <= 0:
		return
	set_health(current_health + amount)


func receive_enemy_hit(amount: int, contact: bool = false, hit_direction: Vector2 = Vector2.ZERO) -> bool:
	if amount <= 0 or current_health <= 0 or enemy_hit_grace_remaining > 0.0:
		return false
	if contact and dash_remaining > 0.0:
		return false
	# O bloqueio do escudo também conta como um hit, impedindo dano de contato
	# no frame seguinte enquanto o jogador ainda se afasta do inimigo.
	take_damage(amount, hit_direction)
	enemy_hit_grace_remaining = enemy_hit_grace_time
	return true


func set_health(value: int) -> void:
	var new_health := clampi(value, 0, max_health)
	if new_health == current_health:
		return
	var previous := current_health
	current_health = new_health
	health_changed.emit(current_health, max_health)
	if current_health == 0:
		player_sprite.modulate.a = 1.0
		aim_indicator.hide()
		player_sprite.play_once("death", facing_direction, 0.95)
	elif previous == 0:
		player_sprite.clear_one_shot()
		player_sprite.set_process(true)
		aim_indicator.show()
	elif current_health < previous:
		player_sprite.play_once("hurt", facing_direction, 0.28)


func on_player_animation_finished(animation: String) -> void:
	if animation == "death" and current_health == 0:
		player_sprite.set_process(false)
		died.emit()


func _physics_process(delta: float) -> void:
	if current_health <= 0:
		velocity = Vector2.ZERO
		return
	update_item_timers(delta)
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aim_direction := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if not aim_direction.is_zero_approx():
		# Setores de 45 graus dão ao analógico as mesmas oito direções do teclado.
		var aim_angle := snappedf(aim_direction.angle(), PI / 4.0)
		facing_direction = Vector2.from_angle(aim_angle)
		aim_indicator.rotation = facing_direction.angle()
	var aiming := not aim_direction.is_zero_approx()
	if knockback_remaining > 0.0:
		velocity = knockback_direction * knockback_speed * (knockback_remaining / maxf(knockback_duration, 0.001))
		move_and_slide()
		knockback_remaining = maxf(0.0, knockback_remaining - delta)
		return
	if dash_remaining > 0.0:
		advance_dash(delta)
		return
	if has_item_effect("dash") and aiming and dash_cooldown_remaining() <= 0.0:
		start_dash()
		advance_dash(delta)
		return
	velocity = direction * maxf(0.0, move_speed + stat_bonus("speed_bonus"))
	move_and_slide()
	if Input.is_action_just_pressed("interact"):
		var pickup := nearest_pickup()
		var collected := pickup != null and collect_pickup(pickup)
		if not collected and interact_with_environment.is_valid() and interact_with_environment.call():
			return
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	if has_item_effect("dash"):
		pass # A mira ativa o dash; este equipamento substitui os projéteis.
	elif has_item_effect("charged"):
		if aiming:
			charge_elapsed = minf(charge_elapsed + delta, charge_duration())
		elif was_aiming and charge_elapsed > 0.0:
			if shot_cooldown <= 0.0:
				var full_charge: bool = charge_elapsed >= charge_duration()
				shoot(equipped_item.charged_damage_multiplier if full_charge else 1.0,
					equipped_item.charged_size_multiplier if full_charge else 1.0)
				shot_cooldown = shot_interval / attack_speed()
			charge_elapsed = 0.0
	elif aiming and shot_cooldown <= 0.0:
		shoot()
		shot_cooldown = shot_interval / attack_speed()
	was_aiming = aiming
	queue_redraw()


func shoot(damage_multiplier: float = 1.0, size_multiplier: float = 1.0) -> void:
	$Sprite2D.play_once("cast", facing_direction, shot_interval / attack_speed())
	var projectile = PROJECTILE_SCENE.instantiate()
	projectile.direction = facing_direction
	projectile.damage = attack_damage(damage_multiplier)
	projectile.radius = 6.0 * size_multiplier
	projectile.spectral = has_item_effect("spectral")
	projectile.max_distance = attack_range()
	projectile.add_collision_exception_with(self)
	get_parent().add_child(projectile)
	projectile.global_position = global_position


func has_item_effect(effect: String) -> bool:
	return equipped_item != null and equipped_item.effect == effect


func weapon_key() -> StringName:
	return equipped_item.id if equipped_item != null else &"base"


func attack_damage(multiplier: float = 1.0) -> float:
	# O consumível soma dano final: multiplicadores da arma não ampliam esse incremento.
	return maxf(0.0, (base_damage + stat_bonus("damage_bonus")) * multiplier + global_damage_bonus)


func attack_speed() -> float:
	return maxf(0.1, 1.0 + weapon_speed_bonuses.get(weapon_key(), 0.0))


func attack_range() -> float:
	return maxf(0.0, base_range_tiles + range_bonus_tiles) * TILE_SIZE


func charge_duration() -> float:
	return maxf(0.01, equipped_item.charge_time / attack_speed())


func shield_remaining() -> float:
	return shield_cooldowns.get(equipped_item.id, 0.0) if equipped_item != null else 0.0


func dash_cooldown_remaining() -> float:
	return dash_cooldowns.get(equipped_item.id, 0.0) if equipped_item != null else 0.0


func start_dash() -> void:
	dash_direction = facing_direction
	dash_speed = equipped_item.dash_speed
	dash_damage = attack_damage(equipped_item.dash_damage_multiplier)
	dash_remaining = equipped_item.dash_duration
	dash_cooldowns[equipped_item.id] = equipped_item.dash_cooldown / attack_speed()
	dash_hits.clear()
	dash_original_mask = collision_mask
	set_collision_mask_value(2, false)
	PlayerEffects.spawn(get_parent(), &"DashDust", global_position + Vector2.DOWN * 10.0)


func advance_dash(delta: float) -> void:
	var start := global_position
	var step := minf(delta, dash_remaining)
	velocity = dash_direction * dash_speed
	var collision := move_and_collide(velocity * step)
	# Cápsula cobre todo o trajeto real, inclusive entre frames, sem acertar além da parede.
	var displacement := global_position - start
	var sweep := CapsuleShape2D.new()
	sweep.radius = $CollisionShape2D.shape.radius
	sweep.height = displacement.length() + sweep.radius * 2.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = sweep
	query.transform = Transform2D(dash_direction.angle() - PI / 2.0, (start + global_position) / 2.0)
	query.collision_mask = 2
	query.exclude = [get_rid()]
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var target: Object = hit.collider
		var hit_position: Vector2 = hit.collider.global_position
		if target.is_in_group("enemy_projectile_hitboxes"):
			target = target.get_parent()
		var id := target.get_instance_id()
		if not dash_hits.has(id) and target.has_method("take_damage"):
			dash_hits[id] = true
			target.take_damage(dash_damage)
			PlayerEffects.spawn(get_parent(), &"DashImpact", hit_position)
	dash_remaining = maxf(0.0, dash_remaining - step)
	if collision != null or dash_remaining <= 0.0:
		PlayerEffects.spawn(get_parent(), &"DashDust", global_position + Vector2.DOWN * 10.0)
		if collision != null:
			PlayerEffects.spawn(get_parent(), &"DashImpact", collision.get_position())
		dash_remaining = 0.0
		collision_mask = dash_original_mask
		velocity = Vector2.ZERO


func update_item_timers(delta: float) -> void:
	enemy_hit_grace_remaining = maxf(0.0, enemy_hit_grace_remaining - delta)
	var grace_blink := enemy_hit_grace_remaining > 0.0 and fmod(enemy_hit_grace_remaining, 0.15) > 0.075
	var blink: bool = player_sprite.one_shot != "hurt" and grace_blink
	player_sprite.modulate.a = 0.45 if blink else 1.0
	# O tempo continua contando mesmo com o escudo no chão; trocar não restaura a carga.
	for id in shield_cooldowns:
		shield_cooldowns[id] = maxf(0.0, shield_cooldowns[id] - delta)
	for id in dash_cooldowns:
		dash_cooldowns[id] = maxf(0.0, dash_cooldowns[id] - delta)
	for i in range(stat_effects.size() - 1, -1, -1):
		if stat_effects[i].remaining < 0.0:
			continue
		stat_effects[i].remaining -= delta
		if stat_effects[i].remaining <= 0.0:
			stat_effects.remove_at(i)


func stat_bonus(attribute: String) -> float:
	var total := 0.0
	for effect in stat_effects:
		total += float(effect.item.get(attribute))
	return total


func nearest_pickup() -> Node2D:
	var nearest: Node2D
	var distance := 64.0
	for pickup: Node2D in get_tree().get_nodes_in_group("item_pickups"):
		if pickup.is_queued_for_deletion():
			continue
		var candidate_distance := global_position.distance_to(pickup.global_position)
		if candidate_distance > distance:
			continue
		var query := PhysicsRayQueryParameters2D.create(global_position, pickup.global_position, 7, [get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			continue
		nearest = pickup
		distance = candidate_distance
	return nearest


func collect_pickup(pickup: Node2D) -> bool:
	if pickup.is_queued_for_deletion():
		return false
	var item: Resource = pickup.item
	if item.kind == 1:
		if not consume_item(item):
			return false
	else:
		if equipped_item != null:
			var dropped := PICKUP_SCRIPT.new()
			dropped.item = equipped_item
			get_parent().add_child(dropped)
			dropped.global_position = pickup.global_position
		equipped_item = item
		charge_elapsed = 0.0
		was_aiming = false
		item_changed.emit(equipped_item)
	pickup.queue_free()
	queue_redraw()
	return true


func consume_item(item: Resource) -> bool:
	match item.effect:
		"heal":
			if current_health >= max_health:
				return false
			heal(item.health_units)
			PlayerEffects.spawn(get_parent(), &"HealParticles", global_position + Vector2.DOWN * 9.0)
		"max_health":
			max_health += item.health_units
			current_health = mini(current_health + item.health_units, max_health)
			health_changed.emit(current_health, max_health)
		"damage_upgrade":
			global_damage_bonus += item.damage_bonus
		"range_upgrade":
			range_bonus_tiles += item.range_bonus_tiles
		"fire_rate_upgrade":
			var key := weapon_key()
			var old_speed := attack_speed()
			weapon_speed_bonuses[key] = weapon_speed_bonuses.get(key, 0.0) + item.attack_speed_bonus
			var ratio := old_speed / attack_speed()
			# Mantém o progresso atual de carga/recarga ao melhorar a arma.
			shot_cooldown *= ratio
			charge_elapsed *= ratio
			if shield_cooldowns.has(key):
				shield_cooldowns[key] *= ratio
			if dash_cooldowns.has(key):
				dash_cooldowns[key] *= ratio
		_:
			stat_effects.append({"item": item, "remaining": item.duration if item.duration > 0.0 else -1.0})
	return true


func _draw() -> void:
	if has_item_effect("charged") and charge_elapsed > 0.0:
		var fraction := clampf(charge_elapsed / charge_duration(), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 29, -PI / 2.0, -PI / 2.0 + TAU * fraction, 48, Color(1, 0.65, 0.25), 3)
