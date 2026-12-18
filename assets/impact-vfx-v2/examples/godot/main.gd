extends Node2D
## Builds one SpriteFrames per effect sheet from the pack's atlas.json: an
## AtlasTexture per rect, per-frame durations (animation speed 1000 fps, frame
## duration = ms), loop flags, and the effect origin as the AnimatedSprite2D
## offset, so a node's position is the effect's centre (24, 24 in the cell).
##
##   (default)  render: every frame of every animation into one viewport, saved
##              as render-1x.png for compare.py to check against the frame PNGs.
##   --timing   play every animation (run with --fixed-fps 1000, 1 tick = 1 ms)
##              and record when each frame starts and ends; timing.json.
##   --perturb  negative control: fire_loop_b's origin is off by 1 px and frame 1
##              of lightning_strike_a is 10 ms longer.

const PACK := "res://pack/"
const BG := Color8(34, 32, 52)
var args := OS.get_cmdline_user_args()
var perturb := "--perturb" in args
var atlas: Dictionary
var library := {}     # effect name -> SpriteFrames (animation "play")
var origin := Vector2.ZERO

func build_library() -> void:
	var o: Array = atlas["origin"]
	origin = Vector2(o[0], o[1])
	for name in atlas["effects"]:
		var e: Dictionary = atlas["effects"][name]
		var sf := SpriteFrames.new()
		sf.remove_animation("default")
		sf.add_animation("play")
		sf.set_animation_speed("play", 1000.0)
		sf.set_animation_loop("play", e["loop"])
		var tex: Texture2D = load(PACK + e["sheet"])
		var rects: Array = e["frames"]
		for i in rects.size():
			var r: Dictionary = rects[i]
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(r["x"], r["y"], r["w"], r["h"])
			var ms: float = e["frameDurationsMs"][i]
			if perturb and name == "lightning_strike_a" and i == 1:
				ms += 10.0
			sf.add_frame("play", at, ms)
		library[name] = sf

func make_sprite(name: String) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = library[name]
	s.animation = "play"
	s.centered = false
	s.offset = -origin
	if perturb and name == "fire_loop_b":
		s.offset.x += 1
	return s

func _ready() -> void:
	atlas = JSON.parse_string(FileAccess.get_file_as_string(PACK + "atlas.json"))
	build_library()
	if "--timing" in args:
		run_timing()
	else:
		run_render.call_deferred()

# ---------------------------------------------------------------- render
func run_render() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	var vp := SubViewport.new()
	vp.size = Vector2i(layout["w"], layout["h"])
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(layout["w"], layout["h"])
	vp.add_child(bg)
	for c in layout["cells"]:
		var s := make_sprite(c["key"])
		s.frame = c["frame"]
		s.position = Vector2(c["ox"], c["oy"])   # effect origin
		vp.add_child(s)
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var out := "render-perturbed-1x.png" if perturb else "render-1x.png"
	img.save_png(ProjectSettings.globalize_path("res://" + out))
	print("saved ", out, " ", img.get_size(), " cells=", layout["cells"].size())
	get_tree().quit()

# ---------------------------------------------------------------- timing
var tick := 0
var events := {}         # name -> {"changes": [[tick, frame]...], "finished": tick or -1}
var sprites := {}

func run_timing() -> void:
	for name in atlas["effects"]:
		var s := make_sprite(name)
		add_child(s)
		sprites[name] = s
		var sf: SpriteFrames = library[name]
		var ms := []
		for i in sf.get_frame_count("play"):
			ms.append(sf.get_frame_duration("play", i) / sf.get_animation_speed("play") * 1000.0)
		events[name] = {"changes": [[0, 0]], "finished": -1, "spriteFramesMs": ms,
			"spriteFramesLoop": sf.get_animation_loop("play")}
		s.frame_changed.connect(func(): events[name]["changes"].append([tick, s.frame]))
		s.animation_finished.connect(func(): events[name]["finished"] = tick)
		s.play("play")

func _process(_delta: float) -> void:
	if sprites.is_empty():
		return
	tick += 1    # this tick's 1 ms has already been applied to the sprites
	if tick >= 4000:
		var out := "timing-perturbed.json" if perturb else "timing.json"
		var f := FileAccess.open("res://" + out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"ticks": tick, "log": events}))
		f.close()
		print("saved ", out, " animations=", events.size())
		get_tree().quit()
