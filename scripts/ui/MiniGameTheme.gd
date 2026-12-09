class_name MiniGameTheme
extends RefCounted

const MENU_PANEL_TEXTURE_PATH := "res://assets/ui/menu_panel.png"
const MENU_FRAME_BG_NAME := "MenuFrameBg"
const MENU_FRAME_BORDER_NAME := "MenuFrameBorder"
const MENU_FRAME_CONTENT_NAME := "FrameContent"
## Matches MenuFrameBackground cream span in menu_panel.png (70×64).
const MENU_TEX_WIDTH := 70.0
const MENU_TEX_HEIGHT := 64.0
const MENU_CREAM_SRC_LEFT := 9.0
const MENU_CREAM_SRC_RIGHT := 6.0
const MENU_CREAM_SRC_TOP := 24.0
const MENU_CREAM_SRC_BOTTOM := 19.0
const MENU_CREAM_PAD := 2.0
## Cream ink for wood-button labels / signpost numbers.
const CREAM_TEXT := Color(0.9608, 0.9608, 0.8706, 1.0)

const _META_MENU_FRAME_KIND := &"_witch_menu_frame_kind"
const _META_MENU_FRAME_COMPLETED := &"_witch_menu_frame_completed"
const _META_MENU_FRAME_BOUND := &"_witch_menu_frame_bound"
const _META_MENU_FRAME_REFRESHING := &"_witch_menu_frame_refreshing"
const _META_MENU_FRAME_WIDTH := &"_witch_menu_frame_width"
const _META_MENU_FRAME_HEIGHT := &"_witch_menu_frame_height"
const _META_MENU_FRAME_ADOPT_QUEUED := &"_witch_menu_frame_adopt_queued"
## Extra right inset so OptionButton arrow sits inside the cream, not the frame.
const PAPER_OPTION_ARROW_PAD := 16.0

enum MenuFrameKind {
	PANEL,
	RESULT,
	CARD,
	BRANCHES,
}

static var _menu_panel_texture: Texture2D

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
	## Darkest opaque pixel from assets/adventure/lava/screen_border.png
	p.background = Color(29.0 / 255.0, 38.0 / 255.0, 43.0 / 255.0)
	p.panel_fill = Color(0.96, 0.9, 0.86)
	p.panel_border = Color(0.62, 0.32, 0.24)
	p.title = Color(0.34, 0.14, 0.1)
	p.subtitle = Color(0.48, 0.28, 0.22)
	p.text = Color(0.3, 0.16, 0.12)
	p.muted = Color(0.52, 0.34, 0.28)
	p.accent = Color(0.92, 0.48, 0.28)
	p.gold = Color(0.86, 0.68, 0.2)
	p.hud_fill = Color(0.98, 0.92, 0.88)
	p.play_frame_fill = p.background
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


static func potion_pipes_palette() -> Palette:
	var p := Palette.new()
	p.id = "potion_pipes"
	p.background = Color(0.16, 0.1, 0.12)
	p.panel_fill = Color(0.96, 0.9, 0.88)
	p.panel_border = Color(0.58, 0.28, 0.36)
	p.title = Color(0.36, 0.12, 0.18)
	p.subtitle = Color(0.5, 0.28, 0.32)
	p.text = Color(0.28, 0.14, 0.16)
	p.muted = Color(0.54, 0.36, 0.38)
	p.accent = Color(0.78, 0.32, 0.42)
	p.gold = Color(0.84, 0.64, 0.2)
	p.hud_fill = Color(0.98, 0.92, 0.9)
	p.play_frame_fill = Color(0.22, 0.14, 0.16)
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
		"potion_pipes", "pipes":
			return potion_pipes_palette()
		"map", "mini_games":
			return map_palette()
		_:
			return map_palette()


static func menu_panel_texture() -> Texture2D:
	if _menu_panel_texture == null:
		_menu_panel_texture = load(MENU_PANEL_TEXTURE_PATH) as Texture2D
	return _menu_panel_texture


static func panel_style(_palette: Palette = null) -> StyleBox:
	return menu_frame_style(MenuFrameKind.PANEL)


static func result_overlay_style(_palette: Palette = null) -> StyleBox:
	return menu_frame_style(MenuFrameKind.RESULT)


static func card_style(_palette: Palette, _accent: Color, completed: bool) -> StyleBox:
	return menu_frame_style(MenuFrameKind.CARD, completed)


## Frame fills the full panel. Content is wrapped in FrameContent with cream insets.
## (PanelContainer ignores child anchors, so the old offset-expand trick never worked —
## the wood stamp stayed stuck in the content hole and looked like a floating card.)
static func apply_menu_frame(
	control: Control,
	kind: MenuFrameKind = MenuFrameKind.PANEL,
	completed: bool = false,
) -> void:
	if control == null:
		return
	control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	control.clip_contents = false
	control.set_meta(_META_MENU_FRAME_KIND, int(kind))
	control.set_meta(_META_MENU_FRAME_COMPLETED, completed)
	_ensure_menu_frame_bg(control)
	_ensure_frame_content(control)
	_refresh_menu_frame(control)
	if not bool(_meta_or(control, _META_MENU_FRAME_BOUND, false)):
		control.set_meta(_META_MENU_FRAME_BOUND, true)
		control.resized.connect(_on_menu_frame_resized.bind(control))
		## Content is often added right after apply_menu_frame — adopt it next idle frame
		## (never reparent synchronously inside child_entered_tree; Containers dislike that).
		control.child_entered_tree.connect(_on_menu_frame_child_entered.bind(control))


static func _on_menu_frame_child_entered(child: Node, control: Control) -> void:
	if control == null or not is_instance_valid(control) or child == null:
		return
	if (
		child.name == MENU_FRAME_BG_NAME
		or child.name == MENU_FRAME_BORDER_NAME
		or child.name == MENU_FRAME_CONTENT_NAME
	):
		return
	if child.get_parent() != control:
		return
	if bool(_meta_or(control, _META_MENU_FRAME_ADOPT_QUEUED, false)):
		return
	control.set_meta(_META_MENU_FRAME_ADOPT_QUEUED, true)
	_adopt_stray_frame_children.call_deferred(control)


static func _adopt_stray_frame_children(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	control.set_meta(_META_MENU_FRAME_ADOPT_QUEUED, false)
	_ensure_frame_content(control)
	_refresh_menu_frame(control)


static func menu_frame_style(
	kind: MenuFrameKind = MenuFrameKind.PANEL,
	_completed: bool = false,
	_panel_width: float = 0.0,
	_panel_height: float = 0.0,
) -> StyleBox:
	## Transparent panel chrome — wood is drawn by MenuFrameBg across the full rect.
	## Cream insets live on FrameContent, not here (so the bg isn't caged by margins).
	var style := StyleBoxEmpty.new()
	var _kind := kind
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


static func _cream_margins_for_size(
	panel_width: float,
	panel_height: float,
	kind: MenuFrameKind,
) -> Vector4:
	## Returns left, top, right, bottom cream insets in screen pixels.
	if kind == MenuFrameKind.BRANCHES:
		return WoodlandUi.branches_cream_margins(panel_width, panel_height)
	var width := panel_width if panel_width >= 1.0 else 320.0
	var scale := width / MENU_TEX_WIDTH
	var extra := 2.0 if kind == MenuFrameKind.RESULT else 0.0
	return Vector4(
		MENU_CREAM_SRC_LEFT * scale + MENU_CREAM_PAD + extra,
		MENU_CREAM_SRC_TOP * scale + MENU_CREAM_PAD + extra,
		MENU_CREAM_SRC_RIGHT * scale + MENU_CREAM_PAD + extra,
		MENU_CREAM_SRC_BOTTOM * scale + MENU_CREAM_PAD + extra
	)


static func _ensure_menu_frame_bg(control: Control) -> MenuFrameBackground:
	var existing := control.get_node_or_null(MENU_FRAME_BG_NAME)
	if existing is MenuFrameBackground:
		var bg_existing := existing as MenuFrameBackground
		bg_existing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_existing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_existing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bg_existing.size_flags_vertical = Control.SIZE_EXPAND_FILL
		return bg_existing
	if existing != null:
		existing.queue_free()
	var bg := MenuFrameBackground.new()
	bg.name = MENU_FRAME_BG_NAME
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	control.add_child(bg)
	control.move_child(bg, 0)
	return bg


static func _ensure_menu_frame_border(control: Control) -> MenuFrameBackground:
	## Drawn above FrameContent so buttons can tuck under the branch art.
	var existing := control.get_node_or_null(MENU_FRAME_BORDER_NAME)
	if existing is MenuFrameBackground:
		var border_existing := existing as MenuFrameBackground
		border_existing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		border_existing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		border_existing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		border_existing.size_flags_vertical = Control.SIZE_EXPAND_FILL
		border_existing.visible = true
		return border_existing
	if existing != null:
		existing.queue_free()
	var border := MenuFrameBackground.new()
	border.name = MENU_FRAME_BORDER_NAME
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	border.size_flags_vertical = Control.SIZE_EXPAND_FILL
	control.add_child(border)
	return border


static func _ensure_frame_content(control: Control) -> MarginContainer:
	var existing := control.get_node_or_null(MENU_FRAME_CONTENT_NAME) as MarginContainer
	var content: MarginContainer
	if existing != null:
		content = existing
	else:
		content = MarginContainer.new()
		content.name = MENU_FRAME_CONTENT_NAME
		control.add_child(content)

	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Scoop up any direct children that were added after apply_menu_frame.
	var to_reparent: Array[Node] = []
	for child in control.get_children():
		if (
			child.name == MENU_FRAME_BG_NAME
			or child.name == MENU_FRAME_BORDER_NAME
			or child.name == MENU_FRAME_CONTENT_NAME
		):
			continue
		to_reparent.append(child)
	for child in to_reparent:
		control.remove_child(child)
		content.add_child(child)

	## Layer order: cream/bg → content → branch border (top).
	var bg := control.get_node_or_null(MENU_FRAME_BG_NAME)
	if bg != null:
		control.move_child(bg, 0)
	control.move_child(content, mini(1, control.get_child_count() - 1))
	var border := control.get_node_or_null(MENU_FRAME_BORDER_NAME)
	if border != null:
		control.move_child(border, control.get_child_count() - 1)
	return content


static func _apply_cream_insets(
	content: MarginContainer,
	panel_width: float,
	panel_height: float,
	kind: MenuFrameKind,
) -> void:
	var m := _cream_margins_for_size(panel_width, panel_height, kind)
	content.add_theme_constant_override("margin_left", int(round(m.x)))
	content.add_theme_constant_override("margin_top", int(round(m.y)))
	content.add_theme_constant_override("margin_right", int(round(m.z)))
	content.add_theme_constant_override("margin_bottom", int(round(m.w)))


static func _meta_or(control: Object, key: StringName, default: Variant) -> Variant:
	if control == null or not is_instance_valid(control):
		return default
	if control.has_meta(key):
		return control.get_meta(key)
	return default


static func _refresh_menu_frame(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	if bool(_meta_or(control, _META_MENU_FRAME_REFRESHING, false)):
		return
	control.set_meta(_META_MENU_FRAME_REFRESHING, true)
	var kind: MenuFrameKind = int(_meta_or(control, _META_MENU_FRAME_KIND, int(MenuFrameKind.PANEL))) as MenuFrameKind
	var completed: bool = bool(_meta_or(control, _META_MENU_FRAME_COMPLETED, false))
	var width := control.size.x
	if width < 1.0:
		width = control.get_combined_minimum_size().x
	if width < 1.0:
		width = 320.0
	control.set_meta(_META_MENU_FRAME_WIDTH, width)
	var height := control.size.y
	if height < 1.0:
		height = control.get_combined_minimum_size().y
	control.set_meta(_META_MENU_FRAME_HEIGHT, height)

	control.add_theme_stylebox_override("panel", menu_frame_style(kind, completed, width, height))

	var bg := _ensure_menu_frame_bg(control)
	var border := control.get_node_or_null(MENU_FRAME_BORDER_NAME) as MenuFrameBackground
	if kind == MenuFrameKind.BRANCHES:
		var slice_scale := WoodlandUi.branches_draw_scale(width, height)
		bg.frame_texture = WoodlandUi.branches_bg_texture()
		bg.draw_mode = MenuFrameBackground.DrawMode.NINE_SLICE
		bg.nine_slice_margins = WoodlandUi.branches_bg_slice()
		bg.nine_slice_scale = slice_scale
		border = _ensure_menu_frame_border(control)
		border.frame_texture = WoodlandUi.branches_border_texture()
		border.draw_mode = MenuFrameBackground.DrawMode.NINE_SLICE
		border.nine_slice_margins = WoodlandUi.branches_border_slice()
		border.nine_slice_scale = slice_scale
		border.completed_tint = completed
		border.queue_redraw()
	else:
		bg.frame_texture = menu_panel_texture()
		bg.draw_mode = MenuFrameBackground.DrawMode.MENU_PANEL
		if border != null:
			border.visible = false
	bg.completed_tint = completed
	bg.queue_redraw()

	var content := _ensure_frame_content(control)
	_apply_cream_insets(content, width, height, kind)

	control.set_meta(_META_MENU_FRAME_REFRESHING, false)


static func _on_menu_frame_resized(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	var bg := control.get_node_or_null(MENU_FRAME_BG_NAME) as MenuFrameBackground
	if bg != null:
		bg.queue_redraw()
	var border := control.get_node_or_null(MENU_FRAME_BORDER_NAME) as MenuFrameBackground
	if border != null and border.visible:
		border.queue_redraw()
	var width := control.size.x
	var height := control.size.y
	var prev_w := float(_meta_or(control, _META_MENU_FRAME_WIDTH, 0.0))
	var prev_h := float(_meta_or(control, _META_MENU_FRAME_HEIGHT, 0.0))
	if (width >= 1.0 and absf(width - prev_w) >= 1.0) or (height >= 1.0 and absf(height - prev_h) >= 1.0):
		_refresh_menu_frame(control)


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


static func style_wood_button(button: Button, palette: Palette) -> void:
	if button == null:
		return
	var tex := WoodlandUi.wood_textbox_small()
	if tex == null:
		style_button(button, palette)
		return
	## 9-slice the wood rim (same as the paper page): corners stay crisp when
	## the button grows — only the brown middle stretches.
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 44.0)
	var scale_i := WoodlandUi.WOOD_DRAW_SCALE
	var pad := WoodlandUi.WOOD_CONTENT_PAD
	button.add_theme_stylebox_override("normal", WoodlandUi.wood_textbox_style(tex, scale_i, pad))
	button.add_theme_stylebox_override(
		"hover",
		WoodlandUi.wood_textbox_style(tex, scale_i, pad, Color(1.08, 1.08, 1.05, 1.0))
	)
	button.add_theme_stylebox_override(
		"pressed",
		WoodlandUi.wood_textbox_style(tex, scale_i, pad, Color(0.88, 0.86, 0.82, 1.0))
	)
	button.add_theme_stylebox_override(
		"disabled",
		WoodlandUi.wood_textbox_style(tex, scale_i, pad, Color(0.7, 0.7, 0.7, 0.65))
	)
	button.add_theme_color_override("font_color", CREAM_TEXT)
	button.add_theme_color_override("font_hover_color", CREAM_TEXT)
	button.add_theme_color_override("font_pressed_color", CREAM_TEXT.darkened(0.06))
	button.add_theme_color_override("font_disabled_color", Color(CREAM_TEXT, 0.55))


static func style_paper_button(button: Button, palette: Palette) -> void:
	if button == null:
		return
	var tex := WoodlandUi.paper_textbox_small()
	if tex == null:
		style_button(button, palette)
		return
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_stylebox_override("normal", WoodlandUi.paper_textbox_style(tex))
	button.add_theme_stylebox_override(
		"hover", WoodlandUi.paper_textbox_style(tex, 0.0, Color(1.06, 1.06, 1.03, 1.0))
	)
	button.add_theme_stylebox_override(
		"pressed", WoodlandUi.paper_textbox_style(tex, 0.0, Color(0.92, 0.9, 0.84, 1.0))
	)
	button.add_theme_stylebox_override(
		"disabled", WoodlandUi.paper_textbox_style(tex, 0.0, Color(0.78, 0.78, 0.74, 0.7))
	)
	var ink := palette.text
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink.darkened(0.08))
	button.add_theme_color_override("font_disabled_color", Color(ink, 0.45))


static func style_paper_hud_bar(panel: PanelContainer) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.clip_contents = false
	var tex := WoodlandUi.paper_textbox_medium()
	if tex == null:
		tex = WoodlandUi.paper_textbox_small()
	if tex == null:
		return
	panel.add_theme_stylebox_override("panel", WoodlandUi.paper_textbox_style(tex, 0.0, Color.WHITE, 0.0))


static func style_paper_page(panel: PanelContainer, extra_pad: float = 8.0) -> void:
	if panel == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.clip_contents = false
	var tex := WoodlandUi.paper_textbox_large()
	if tex == null:
		return
	panel.add_theme_stylebox_override(
		"panel",
		WoodlandUi.paper_textbox_style(tex, 0.0, Color.WHITE, extra_pad)
	)


static func style_paper_card(panel: PanelContainer, palette: Palette) -> void:
	if panel == null:
		return
	var tex := WoodlandUi.paper_textbox_small()
	if tex == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.94, 0.94, 0.86, 0.9)
		flat.border_color = palette.panel_border
		flat.set_border_width_all(2)
		flat.set_corner_radius_all(10)
		flat.content_margin_left = 8
		flat.content_margin_top = 6
		flat.content_margin_right = 8
		flat.content_margin_bottom = 6
		panel.add_theme_stylebox_override("panel", flat)
		return
	panel.add_theme_stylebox_override("panel", WoodlandUi.paper_textbox_style(tex))


static func style_option_button(option: OptionButton, palette: Palette) -> void:
	if option == null:
		return
	var tex := WoodlandUi.paper_textbox_small()
	if tex == null:
		var flat := option_style(palette)
		option.add_theme_stylebox_override("normal", flat)
		option.add_theme_stylebox_override("hover", flat)
		option.add_theme_stylebox_override("pressed", flat)
		option.add_theme_stylebox_override("focus", flat)
		option.add_theme_color_override("font_color", palette.text)
		return
	var style := WoodlandUi.paper_textbox_style(tex, PAPER_OPTION_ARROW_PAD)
	option.custom_minimum_size.y = maxf(option.custom_minimum_size.y, 36.0)
	option.add_theme_stylebox_override("normal", style)
	option.add_theme_stylebox_override("hover", style)
	option.add_theme_stylebox_override("pressed", style)
	option.add_theme_stylebox_override("focus", style)
	option.add_theme_color_override("font_color", palette.text)
	option.add_theme_color_override("font_hover_color", palette.title)
	option.add_theme_color_override("font_pressed_color", palette.title)


static func style_check_button(check: BaseButton, palette: Palette) -> void:
	if check == null:
		return
	check.add_theme_color_override("font_color", palette.text)
	check.add_theme_color_override("font_hover_color", palette.title)
	check.add_theme_color_override("font_pressed_color", palette.text)
	check.add_theme_color_override("font_hover_pressed_color", palette.title)
	check.add_theme_color_override("font_focus_color", palette.text)
	var empty := WoodlandUi.check_box_texture_scaled(2)
	var filled := WoodlandUi.checked_paper_box_texture_scaled(2)
	if empty == null:
		return
	## Replace sliding CheckButton art with paper box ± checkmark (2× size).
	for state in ["unchecked", "unchecked_disabled", "unchecked_mirrored"]:
		check.add_theme_icon_override(state, empty)
	for state in ["checked", "checked_disabled", "checked_mirrored"]:
		check.add_theme_icon_override(state, filled if filled != null else empty)
	check.add_theme_constant_override("h_separation", 12)
	check.add_theme_constant_override("icon_max_width", 32)
	if check is CheckButton:
		(check as CheckButton).expand_icon = false
	check.custom_minimum_size.y = maxf(check.custom_minimum_size.y, 40.0)
