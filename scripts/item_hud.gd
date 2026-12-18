extends Label

@onready var player: CharacterBody2D = get_node("../../Player")

func _ready() -> void:
	resized.connect(place_at_bottom)
	get_viewport().size_changed.connect(place_at_bottom)
	place_at_bottom()

func place_at_bottom() -> void:
	position = Vector2(24, get_viewport_rect().size.y - size.y - 20)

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
	text = "\n".join(lines)
