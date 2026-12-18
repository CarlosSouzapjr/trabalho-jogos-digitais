extends RefCounted
## Tema compartilhado: as margens seguem o atlas do Hearthmark.

const FONT = preload("res://assets/ui/hearthmark/font/hearthmark5x7.ttf")
const WOOD = preload("res://assets/ui/hearthmark/ui/panels/panel_wood_a.png")
const PARCHMENT = preload("res://assets/ui/hearthmark/ui/panels/panel_parchment.png")
const MAP_FRAME = preload("res://assets/ui/hearthmark/ui/minimap/minimap_frame.png")
const BUTTONS = {
	"normal": preload("res://assets/ui/hearthmark/ui/buttons/button_a_wood_normal.png"),
	"hover": preload("res://assets/ui/hearthmark/ui/buttons/button_a_wood_hover.png"),
	"pressed": preload("res://assets/ui/hearthmark/ui/buttons/button_a_wood_pressed.png"),
	"disabled": preload("res://assets/ui/hearthmark/ui/buttons/button_a_wood_disabled.png"),
}


static func panel(texture: Texture2D, padding: float = 16.0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 8)
		box.set_content_margin(side, padding)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return box


static func enlarged_texture(path: String) -> ImageTexture:
	var source: Texture2D = load(path)
	var image := source.get_image()
	image.resize(roundi(image.get_width() * 2), roundi(image.get_height() * 2), Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


static func create() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 20
	theme.set_color("font_color", "Label", Color("3f2419"))
	for type in ["Button", "OptionButton"]:
		for state in BUTTONS:
			var box := StyleBoxTexture.new()
			box.texture = BUTTONS[state]
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				box.set_texture_margin(side, 5 if side == SIDE_BOTTOM else 4)
				box.set_content_margin(side, 10 if side in [SIDE_TOP, SIDE_BOTTOM] else 16)
			theme.set_stylebox(state, type, box)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			theme.set_color(state, type, Color("fff1cb"))
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color.TRANSPARENT
		focus.border_color = Color("ffe270")
		focus.set_border_width_all(2)
		theme.set_stylebox("focus", type, focus)
	theme.set_stylebox("panel", "PanelContainer", panel(WOOD))
	theme.set_stylebox("panel", "PopupMenu", panel(PARCHMENT))
	theme.set_color("font_color", "PopupMenu", Color("3f2419"))
	theme.set_stylebox("panel", "TabContainer", panel(PARCHMENT, 12))
	for state in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled"]:
		theme.set_stylebox(state, "TabContainer", panel(WOOD, 10))
		theme.set_stylebox(state, "TabBar", panel(WOOD, 10))
	for type in ["TabBar", "TabContainer"]:
		theme.set_color("font_selected_color", type, Color("ffe270"))
		theme.set_color("font_unselected_color", type, Color("fff1cb"))
	# O toggle também usa hover_pressed quando está marcado.
	# Defina todos os estados para evitar o estilo padrão herdado da engine.
	for type in ["CheckBox", "CheckButton"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var box := StyleBoxEmpty.new()
			box.content_margin_left = 8
			box.content_margin_right = 8
			box.content_margin_top = 6
			box.content_margin_bottom = 6
			theme.set_stylebox(state, type, box)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			theme.set_color(state, type, Color("3f2419"))
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			theme.set_color(state, type, Color.WHITE)
		theme.set_stylebox("focus", type, theme.get_stylebox("focus", "Button"))
		for state in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
			var file := "checkbox_checked" if state.begins_with("checked") else "checkbox_unchecked"
			if state.ends_with("disabled"):
				file = "checkbox_disabled"
			var texture := enlarged_texture("res://assets/ui/hearthmark/ui/checkbox/" + file + ".png")
			# CheckButton usa checked/unchecked, inclusive nas variantes espelhadas.
			theme.set_icon(state, type, texture)
			if type == "CheckButton":
				theme.set_icon(state + "_mirrored", type, texture)
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := StyleBoxTexture.new()
		track.texture = enlarged_texture("res://assets/ui/hearthmark/ui/slider/slider_track.png" if state == "slider" else "res://assets/ui/hearthmark/ui/slider/slider_track_fill.png")
		track.texture_margin_left = 6
		track.texture_margin_right = 6
		track.content_margin_top = 6
		track.content_margin_bottom = 6
		theme.set_stylebox(state, "HSlider", track)
	for state in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(state, "HSlider", enlarged_texture("res://assets/ui/hearthmark/ui/slider/slider_knob_hover.png" if state == "grabber_highlight" else "res://assets/ui/hearthmark/ui/slider/slider_knob_normal.png"))
	theme.set_stylebox("panel", "AcceptDialog", panel(PARCHMENT, 20))
	return theme


static func parchment(parent: Node) -> PanelContainer:
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", panel(PARCHMENT, 20))
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(inner)
	return inner
