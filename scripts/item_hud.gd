extends Label

@onready var player: CharacterBody2D = get_node("../../Player")

func _process(_delta: float) -> void:
	var lines: Array[String] = []
	if player.equipped_item == null:
		lines.append("Equipado: nenhum")
	else:
		lines.append("Equipado: " + player.equipped_item.title)
		if player.has_item_effect("charged"):
			lines.append("Carga: %d%% — segure a mira e solte para disparar" % (100.0 * player.charge_elapsed / player.charge_duration()))
		elif player.has_item_effect("shield"):
			var remaining: float = player.shield_remaining()
			lines.append("Escudo pronto" if remaining <= 0 else "Escudo: recarregando %.1f s" % remaining)
		elif player.has_item_effect("dash"):
			var remaining: float = player.dash_cooldown_remaining()
			lines.append("Dash pronto — mire para avançar" if remaining <= 0 else "Dash: recarregando %.1f s" % remaining)
		else:
			lines.append(player.equipped_item.description)
	lines.append("Dano: %.1f | Ataque: %.0f%% | Alcance: %.1f tiles" % [player.attack_damage(), player.attack_speed() * 100.0, player.attack_range() / player.TILE_SIZE])
	var pickup: Node2D = player.nearest_pickup()
	if pickup != null:
		var menu := get_node("../../PauseMenu")
		var keys: String = menu.binding_text(GameSettings.bindings[&"interact"]["keyboard"][0])
		var pad: String = menu.binding_text(GameSettings.bindings[&"interact"]["controller"][0])
		var action := "Consumir" if pickup.item.kind == 1 else ("Trocar por" if player.equipped_item != null else "Coletar")
		lines.append("[%s / %s] %s: %s" % [keys, pad, action, pickup.item.title])
		if pickup.item.effect == "heal" and player.current_health >= player.max_health:
			lines.append("Vida cheia — a cura permanece no chão")
	text = "\n".join(lines)
