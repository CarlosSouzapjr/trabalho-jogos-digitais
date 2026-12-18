extends Resource
## Os recursos descrevem itens; o estado de carga e recarga pertence ao jogador.

enum Kind { EQUIPPABLE, CONSUMABLE }

@export var id: StringName
@export var title: String
@export_multiline var description: String
@export var kind: Kind = Kind.EQUIPPABLE
@export_enum("spectral", "charged", "shield", "stat_boost", "dash", "heal", "max_health", "damage_upgrade", "fire_rate_upgrade", "range_upgrade") var effect: String = "spectral"
@export var color: Color = Color.WHITE
@export var icon: Texture2D
@export var charge_time: float = 1.0
@export var charged_damage_multiplier: float = 2.5
@export var charged_size_multiplier: float = 2.0
@export var shield_cooldown: float = 5.0
@export var dash_speed: float = 900.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 1.0
@export var dash_damage_multiplier: float = 2.0
## Consumíveis de atributos: duração zero significa efeito permanente nesta partida.
@export var duration: float = 0.0
@export var speed_bonus: float = 0.0
@export var damage_bonus: float = 0.0
@export var health_units: int = 2
@export var attack_speed_bonus: float = 0.2
@export var range_bonus_tiles: float = 0.0
