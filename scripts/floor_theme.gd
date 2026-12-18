extends RefCounted

const DUNGEON := {
	"label": "",
	"tiles": preload("res://assets/dungeon/environment/environment.tres"),
	"atlas": preload("res://assets/dungeon/environment/tileset.png"),
	"stairs": Rect2(448, 1248, 32, 32),
	"gate": preload("res://assets/dungeon/props/frames/portcullis/raise_0.png"),
	"gate_region": Rect2(16, 0, 32, 64),
	"prop": preload("res://assets/dungeon/props/frames/crate/still_0.png"),
	"prop_region": Rect2(16, 22, 32, 42),
	"rubble": preload("res://assets/dungeon/props/frames/rubble/still_0.png"),
	"rubble_region": Rect2(18, 42, 28, 22),
	"alternate_tiles": 0,
	"enemy_art": [],
}
const WINTER := {
	"label": "Inverno",
	"tiles": preload("res://assets/winter/environment/environment.tres"),
	"atlas": preload("res://assets/winter/environment/tileset.png"),
	"stairs": Rect2(192, 512, 32, 32),
	"gate": preload("res://assets/winter/props/frames/ruin_door/open_0.png"),
	"gate_region": Rect2(22, 4, 32, 64),
	"prop": preload("res://assets/winter/props/frames/snow_pine_small/still_0.png"),
	"prop_region": Rect2(20, 26, 24, 34),
	"rubble": preload("res://assets/winter/props/frames/cold_rubble/still_0.png"),
	"rubble_region": Rect2(18, 38, 28, 22),
	"alternate_tiles": 2,
	# Ordem correspondente aos arquétipos de FloorEncounters.ENEMIES.
	"enemy_art": [
		preload("res://assets/winter/skins/frozen_skeleton.tres"),
		preload("res://assets/winter/skins/frost_bat.tres"),
		preload("res://assets/winter/skins/blizzard_wraith.tres"),
		preload("res://assets/winter/skins/rime_slime.tres"),
		preload("res://assets/winter/skins/rime_troll.tres"),
	],
}
const FOREST := {
	"label": "Floresta",
	"tiles": preload("res://assets/forest/environment/environment.tres"),
	"atlas": preload("res://assets/forest/environment/tileset.png"),
	"stairs": Rect2(448, 1248, 32, 32),
	"gate": preload("res://assets/forest/props/frames/door_wood/open_0.png"),
	"gate_region": Rect2(22, 4, 32, 64),
	"prop": preload("res://assets/forest/props/frames/woodland_mushroom/still_0.png"),
	"prop_region": Rect2(24, 42, 16, 18),
	"rubble": preload("res://assets/forest/props/frames/rubble/still_0.png"),
	"rubble_region": Rect2(18, 38, 28, 22),
	"alternate_tiles": 6,
	"enemy_art": [
		preload("res://assets/forest/skins/ivy_sentinel.tres"),
		preload("res://assets/forest/skins/orchard_bat.tres"),
		preload("res://assets/forest/skins/grove_watcher.tres"),
		preload("res://assets/forest/skins/moss_slime.tres"),
		preload("res://assets/forest/skins/grove_stag.tres"),
	],
}


static func for_floor(number: int) -> Dictionary:
	match number:
		2: return WINTER
		3: return FOREST
		_: return DUNGEON
