extends Node2D
## Plays every boss in the pack side by side, standing on its pivot with its shadow.
##
##   Left / Right   previous / next animation        Up / Down   facing (down, side, up)
##   F              flip the side facing (left)      P           phase 1 / phase 2 palette
##   T              play the phase transition        E           show or hide the effects
##   H              mark the hit frames              Space       replay
##
## Each boss folder holds <boss>.tres (a SpriteFrames resource over atlas.png) and atlas.json.
## Animation names are <asset>_<facing>_<animation>, e.g. lich_down_cast or lich_enraged_side_idle.
## atlas.json gives the pivot (the floor point under the body), the shadow size, which animations
## loop and which frames of an attack should deal damage. This script reads all of that from the
## JSON, so it is also a worked example of placing a boss in your own scene.

const FACINGS: Array[String] = ["down", "side", "up"]
const CELL := 144.0
const ZOOM := 3.0
const FLOOR_Y := 430.0
const REPLAY_PAUSE := 0.7
const EFFECT_TIME := 1.6

var bosses: Array[Dictionary] = []
var facing := 0
var anim := 0
var phase := 0
var flip := false
var show_fx := true
var show_hits := false
## set while the phase transition is playing; it replaces the selected animation
var forced := ""
var legend := Label.new()

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color8(34, 32, 52))
	var names: Array[String] = []
	for d in DirAccess.get_directories_at("res://"):
		if ResourceLoader.exists("res://%s/%s.tres" % [d, d]):
			names.append(d)
	names.sort()
	var width := float(ProjectSettings.get_setting("display/window/size/viewport_width"))
	var floor_band := ColorRect.new()
	floor_band.color = Color8(46, 43, 68)
	floor_band.position = Vector2(0, FLOOR_Y - 70)
	floor_band.size = Vector2(width, 150)
	add_child(floor_band)
	for i in names.size():
		var x := width * (i + 0.5) / names.size()
		bosses.append(_add_boss(names[i], Vector2(x, FLOOR_Y)))
	legend.position = Vector2(16, 12)
	add_child(legend)
	_play()

func _add_boss(boss: String, at: Vector2) -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://%s/atlas.json" % boss))
	var pivot := Vector2(data["pivot"][0], data["pivot"][1])
	# assets in file order: the first is the normal palette, the second the phase-2 palette
	var assets: Array[String] = []
	var lists := {}
	for key: String in data["animations"]:
		var a: Dictionary = data["animations"][key]
		var asset: String = a["asset"]
		if not assets.has(asset):
			assets.append(asset)
			lists[asset] = []
		if not lists[asset].has(a["animation"]):
			lists[asset].append(a["animation"])

	var shadow := Sprite2D.new()
	shadow.texture = load("res://%s/%s" % [boss, data["shadow"]["image"]])
	shadow.modulate.a = 0.5
	shadow.scale = Vector2(ZOOM, ZOOM)
	shadow.position = at
	add_child(shadow)

	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://%s/%s.tres" % [boss, boss])
	sprite.scale = Vector2(ZOOM, ZOOM)
	sprite.position = at
	add_child(sprite)

	var hit := ColorRect.new()
	hit.color = Color8(255, 80, 80)
	hit.size = Vector2(120, 8)
	hit.position = at + Vector2(-60, 58)
	hit.visible = false
	add_child(hit)

	var caption := Label.new()
	caption.position = at + Vector2(-180, 74)
	caption.size = Vector2(360, 24)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(caption)

	var entry := {
		"name": boss, "data": data, "pivot": pivot, "assets": assets, "lists": lists,
		"sprite": sprite, "hit": hit, "caption": caption, "fx": {}, "current": "", "wait": 0.0,
	}
	sprite.animation_finished.connect(func() -> void: entry["wait"] = REPLAY_PAUSE)
	_add_effects(entry, at)
	return entry

func _add_effects(entry: Dictionary, at: Vector2) -> void:
	# one effect at a time under each boss, stepping through that boss's effects
	var boss: String = entry["name"]
	var path := "res://%s/fx/%s_fx.tres" % [boss, boss]
	if not ResourceLoader.exists(path):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://%s/fx/atlas.json" % boss))
	var by_phase: Array = [[], []]
	for key: String in data["animations"]:
		var asset: String = data["animations"][key]["asset"]
		var second := asset.contains("enraged") or asset.contains("blighted")
		by_phase[1 if second else 0].append(key)
	if by_phase[1].is_empty():
		by_phase[1] = by_phase[0]
	var s := AnimatedSprite2D.new()
	s.sprite_frames = load(path)
	s.scale = Vector2(2, 2)
	s.position = at + Vector2(0, 210)
	add_child(s)
	var caption := Label.new()
	caption.position = at + Vector2(-180, 266)
	caption.size = Vector2(360, 20)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(caption)
	entry["fx"] = {"sprite": s, "caption": caption, "keys": by_phase, "index": 0, "left": 0.0, "data": data}

func _show_effect(b: Dictionary) -> void:
	if b["fx"].is_empty():
		return
	var f: Dictionary = b["fx"]
	var keys: Array = f["keys"][phase]
	var key: String = keys[f["index"] % keys.size()]
	f["sprite"].visible = show_fx
	f["caption"].visible = show_fx
	# each effect has its own pivot: the floor point it should be placed on
	var info: Dictionary = f["data"]["animations"][key]
	f["sprite"].offset = Vector2(info["w"] / 2.0 - info["pivot"][0], info["h"] / 2.0 - info["pivot"][1])
	f["sprite"].play(key)
	f["caption"].text = key.replace("_", " ")
	f["left"] = EFFECT_TIME

func _play() -> void:
	for b in bosses:
		var assets: Array = b["assets"]
		var asset: String = assets[min(phase, assets.size() - 1)]
		var list: Array = b["lists"][asset]
		var which: String = forced if list.has(forced) else list[posmod(anim, list.size())]
		var key := "%s_%s_%s" % [asset, FACINGS[facing], which]
		var sprite: AnimatedSprite2D = b["sprite"]
		var flipped := flip and FACINGS[facing] == "side"
		var pivot: Vector2 = b["pivot"]
		# put the pivot pixel on the node's origin; a flipped sprite mirrors the pivot inside the cell
		sprite.flip_h = flipped
		sprite.offset = Vector2((pivot.x - CELL / 2) if flipped else (CELL / 2 - pivot.x), CELL / 2 - pivot.y)
		sprite.play(key)
		b["current"] = key
		b["wait"] = 0.0
		b["caption"].text = "%s   %s" % [b["name"], which.replace("_", " ")]
		_show_effect(b)
	legend.text = ("Left/Right animation    Up/Down facing: %s%s    P phase: %d    T transition    E effects    H hit frames: %s    Space replay"
		% [FACINGS[facing], " (flipped)" if flip and FACINGS[facing] == "side" else "    F flip", phase + 1, "on" if show_hits else "off"])

func _process(delta: float) -> void:
	for b in bosses:
		var sprite: AnimatedSprite2D = b["sprite"]
		var info: Dictionary = b["data"]["animations"].get(b["current"], {})
		var hits: Array = info.get("hitFrames", [])
		b["hit"].visible = show_hits and sprite.is_playing() and hits.has(float(sprite.frame))
		if not b["fx"].is_empty() and show_fx:
			b["fx"]["left"] -= delta
			if b["fx"]["left"] <= 0.0:
				b["fx"]["index"] += 1
				_show_effect(b)
		if b["wait"] > 0.0:
			b["wait"] -= delta
			if b["wait"] <= 0.0 and forced == "":
				sprite.play(b["current"])
	# after the transition has finished on every boss, carry on in phase 2
	if forced != "" and bosses.all(func(b: Dictionary) -> bool: return not b["sprite"].is_playing() and b["wait"] <= 0.0):
		forced = ""
		phase = 1
		anim = 0
		_play()

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match (e as InputEventKey).keycode:
		KEY_RIGHT:
			anim += 1
			forced = ""
		KEY_LEFT:
			anim -= 1
			forced = ""
		KEY_UP: facing = posmod(facing - 1, FACINGS.size())
		KEY_DOWN: facing = posmod(facing + 1, FACINGS.size())
		KEY_F: flip = not flip
		KEY_P:
			phase = 1 - phase
			forced = ""
		KEY_E: show_fx = not show_fx
		KEY_H: show_hits = not show_hits
		KEY_SPACE: pass
		KEY_T:
			if not bosses.any(func(b: Dictionary) -> bool: return b["lists"][b["assets"][0]].has("enrage")):
				return
			phase = 0
			forced = "enrage"
		_: return
	_play()
