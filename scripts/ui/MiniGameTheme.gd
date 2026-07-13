class_name MiniGameTheme
extends RefCounted

class Palette:
	var id: String = ""
	var background: Color = Color(0.12, 0.14, 0.18)
	var panel_fill: Color = Color(0.94, 0.96, 0.98)
	var panel_border: Color = Color(0.32, 0.38, 0.48)
	var title: Color = Color(0.12, 0.18, 0.24)
	var subtitle: Color = Color(0.28, 0.34, 0.4)
	var text: Color = Color(0.14, 0.2, 0.26)
	var muted: Color = Color(0.42, 0.48, 0.54)
	var accent: Color = Color(0.52, 0.72, 0.92)
	var gold: Color = Color(0.72, 0.58, 0.18)
	var button_text: Color = Color(0.98, 0.99, 0.96)
	var hud_fill: Color = Color(0.96, 0.97, 0.99)
	var play_frame_fill: Color = Color(0.9, 0.92, 0.95)
	var panel_corner: int = 36
	var card_corner: int = 18
	var button_corner: int = 14


static func map_palette() -> Palette:
	var p := Palette.new()
	p.id = "map"
	p.background = Color(0.18, 0.24, 0.2, 0.72)
	p.panel_fill = Color(0.94, 0.97, 0.92, 0.96)
	p.panel_border = Color(0.34, 0.52, 0.38)
	p.title = Color(0.12, 0.28, 0.16)
	p.subtitle = Color(0.24, 0.4, 0.28)
	p.text = Color(0.14, 0.26, 0.18)
	p.muted = Color(0.36, 0.48, 0.38)
	p.accent = Color(0.48, 0.72, 0.52)
	p.gold = Color(0.68, 0.52, 0.14)
	return p


static func spell_palette() -> Palette:
	var p := Palette.new()
	p.id = "spell"
	p.background = Color(0.1, 0.08, 0.16)
	p.panel_fill = Color(0.94, 0.9, 0.98)
	p.panel_border = Color(0.46, 0.32, 0.62)
	p.title = Color(0.22, 0.12, 0.34)
	p.subtitle = Color(0.42, 0.32, 0.52)
	p.text = Color(0.2, 0.14, 0.28)
	p.muted = Color(0.52, 0.44, 0.62)
	p.accent = Color(0.62, 0.48, 0.88)
	p.gold = Color(0.82, 0.66, 0.22)
	p.hud_fill = Color(0.92, 0.88, 0.98)
	p.play_frame_fill = Color(0.86, 0.8, 0.94)
	return p


static func lava_palette() -> Palette:
	var p := Palette.new()
	p.id = "lava"
	p.background = Color(0.22, 0.14, 0.12)
	p.panel_fill = Color(0.96, 0.9, 0.86)
	p.panel_border = Color(0.62, 0.32, 0.24)
	p.title = Color(0.34, 0.14, 0.1)
	p.subtitle = Color(0.48, 0.28, 0.22)
	p.text = Color(0.3, 0.16, 0.12)
	p.muted = Color(0.52, 0.34, 0.28)
	p.accent = Color(0.92, 0.48, 0.28)
	p.gold = Color(0.86, 0.68, 0.2)
	p.hud_fill = Color(0.98, 0.92, 0.88)
	p.play_frame_fill = Color(0.94, 0.84, 0.78)
	return p


static func broom_palette() -> Palette:
	var p := Palette.new()
	p.id = "broom"
	p.background = Color(0.42, 0.58, 0.78)
	p.panel_fill = Color(0.9, 0.96, 1.0)
	p.panel_border = Color(0.22, 0.42, 0.62)
	p.title = Color(0.1, 0.22, 0.36)
	p.subtitle = Color(0.22, 0.38, 0.52)
	p.text = Color(0.12, 0.24, 0.38)
	p.muted = Color(0.34, 0.48, 0.6)
	p.accent = Color(0.38, 0.62, 0.92)
	p.gold = Color(0.78, 0.62, 0.16)
	p.hud_fill = Color(0.94, 0.98, 1.0)
	p.play_frame_fill = Color(0.88, 0.94, 0.99)
	return p


static func wolf_palette() -> Palette:
	var p := Palette.new()
	p.id = "wolf"
	p.background = Color(0.08, 0.14, 0.1)
	p.panel_fill = Color(0.9, 0.97, 0.9)
	p.panel_border = Color(0.18, 0.42, 0.24)
	p.title = Color(0.1, 0.26, 0.14)
	p.subtitle = Color(0.2, 0.38, 0.24)
	p.text = Color(0.12, 0.28, 0.16)
	p.muted = Color(0.32, 0.48, 0.36)
	p.accent = Color(0.42, 0.72, 0.48)
	p.gold = Color(0.72, 0.58, 0.16)
	p.hud_fill = Color(0.94, 0.99, 0.94)
	p.play_frame_fill = Color(0.86, 0.94, 0.86)
	return p


static func witchy_wings_palette() -> Palette:
	var p := Palette.new()
	p.id = "witchy_wings"
	p.background = Color(0.38, 0.56, 0.78)
	p.panel_fill = Color(0.92, 0.96, 1.0)
	p.panel_border = Color(0.24, 0.44, 0.66)
	p.title = Color(0.1, 0.22, 0.36)
	p.subtitle = Color(0.22, 0.38, 0.52)
	p.text = Color(0.12, 0.24, 0.38)
	p.muted = Color(0.36, 0.48, 0.6)
	p.accent = Color(0.72, 0.58, 0.92)
	p.gold = Color(0.86, 0.68, 0.2)
	p.hud_fill = Color(0.94, 0.97, 1.0)
	p.play_frame_fill = Color(0.88, 0.94, 0.99)
	return p


static func palette_for_id(id: String) -> Palette:
	match id:
		"spell", "spell_seeker":
			return spell_palette()
		"lava":
			return lava_palette()
		"broom", "broom_flight":
			return broom_palette()
		"witchy_wings":
			return witchy_wings_palette()
		"wolf", "forest_wolf_chase":
			return wolf_palette()
		"map", "mini_games":
			return map_palette()
		_:
			return map_palette()


static func panel_style(palette: Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = palette.panel_fill
	style.border_color = palette.panel_border
	style.set_border_width_all(3)
	style.set_corner_radius_all(palette.panel_corner)
	style.shadow_color = Color(0, 0, 0, 0.18)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 4
	style.content_margin_top = 4
	style.content_margin_right = 4
	style.content_margin_bottom = 4
	return style


static func hud_style(palette: Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = palette.hud_fill
	style.border_color = palette.panel_border
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	return style


static func play_frame_style(palette: Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = palette.play_frame_fill
	style.border_color = palette.panel_border
	style.set_border_width_all(3)
	style.set_corner_radius_all(20)
	return style


static func card_style(palette: Palette, accent: Color, completed: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var base := palette.panel_fill.lerp(Color(1, 1, 1, 0), 0.15)
	style.bg_color = base.lerp(accent, 0.18)
	if completed:
		style.bg_color = style.bg_color.lerp(Color(0.78, 0.92, 0.76), 0.35)
	style.border_color = accent.darkened(0.1)
	style.set_border_width_all(2)
	style.set_corner_radius_all(palette.card_corner)
	return style


static func badge_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = accent.darkened(0.04)
	style.set_corner_radius_all(19)
	return style


static func button_style(fill: Color, corner: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(corner)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


static func option_style(palette: Palette) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = palette.panel_fill.lightened(0.04)
	style.border_color = palette.panel_border.lightened(0.12)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


static func result_overlay_style(palette: Palette) -> StyleBoxFlat:
	var style := panel_style(palette)
	style.bg_color = palette.panel_fill
	style.set_corner_radius_all(24)
	style.shadow_size = 8
	return style


static func style_button(button: Button, palette: Palette, fill_override = null) -> void:
	if button == null:
		return
	var base: Color = palette.accent if fill_override == null else fill_override
	button.add_theme_stylebox_override("normal", button_style(base, palette.button_corner))
	button.add_theme_stylebox_override("hover", button_style(base.lightened(0.08), palette.button_corner))
	button.add_theme_stylebox_override("pressed", button_style(base.darkened(0.06), palette.button_corner))
	button.add_theme_stylebox_override("disabled", button_style(base.darkened(0.18), palette.button_corner))
	button.add_theme_color_override("font_color", palette.button_text)
	button.add_theme_color_override("font_disabled_color", palette.button_text.darkened(0.35))


static func style_option_button(option: OptionButton, palette: Palette) -> void:
	if option == null:
		return
	var style := option_style(palette)
	option.add_theme_stylebox_override("normal", style)
	option.add_theme_stylebox_override("hover", style)
	option.add_theme_stylebox_override("pressed", style)
	option.add_theme_stylebox_override("focus", style)
	option.add_theme_color_override("font_color", palette.text)


static func style_check_button(check: BaseButton, palette: Palette) -> void:
	if check == null:
		return
	check.add_theme_color_override("font_color", palette.text)
	check.add_theme_color_override("font_hover_color", palette.title)
