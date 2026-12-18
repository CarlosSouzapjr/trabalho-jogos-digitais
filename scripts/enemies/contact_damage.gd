extends Area2D
## Sensor independente da movimentação específica de cada inimigo.

func _physics_process(_delta: float) -> void:
	var enemy := get_parent()
	if not enemy.can_deal_contact_damage():
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("receive_enemy_hit"):
			body.receive_enemy_hit(enemy.contact_damage, true, body.global_position - enemy.global_position)
