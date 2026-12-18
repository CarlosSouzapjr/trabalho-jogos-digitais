extends StaticBody2D
## Alvo imóvel para conferir o dano, sem adicionar combate ou IA.

var total_damage: float = 0.0
var last_damage: float = 0.0
var flash: float = 0.0
var elapsed: float = 0.0
var dps: float = 0.0
var recent_hits: Array[Dictionary] = []

@onready var caption: Label = $Label

func _ready() -> void:
	update_caption()

func take_damage(amount: float) -> void:
	last_damage = amount
	total_damage += amount
	recent_hits.append({"time": elapsed, "damage": amount})
	update_dps()
	flash = 0.15
	update_caption()
	queue_redraw()

func update_caption() -> void:
	caption.text = "ALVO\nÚltimo: %.1f | DPS: %.1f" % [last_damage, dps]

func update_dps() -> void:
	# Janela móvel de um segundo, medida pelo tempo do jogo (pause congela a medição).
	while not recent_hits.is_empty() and recent_hits[0].time <= elapsed - 1.0:
		recent_hits.pop_front()
	dps = 0.0
	for hit in recent_hits:
		dps += hit.damage

func _process(delta: float) -> void:
	elapsed += delta
	update_dps()
	update_caption()
	if flash > 0:
		flash = maxf(0.0, flash - delta)
		queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 20, Color.WHITE if flash > 0 else Color(0.8, 0.25, 0.25))
	draw_arc(Vector2.ZERO, 12, 0, TAU, 32, Color.WHITE, 3)
	draw_circle(Vector2.ZERO, 4, Color.WHITE)
