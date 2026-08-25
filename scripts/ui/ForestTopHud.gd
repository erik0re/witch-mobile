class_name ForestTopHud
extends RefCounted
## Single source of truth for forest play HUD chrome (indoor + outdoor).
## `mount` builds the node tree; `setup` styles the top bar (clock, gold, G, camera).

const CHIP_DRAW_SCALE := 2
const CHIP_CONTENT_PAD := 1.0
const BUTTON_MIN := Vector2(40, 36)
## Same size as the forest map (M) button.
const ICON_BUTTON_SIZE := Vector2(56, 52)
const LABEL_FONT_SIZE := 23
const CURRENCY_TEX := preload("res://assets/ui/currency_gem.png")
const CURRENCY_REGION := Rect2(10, 58, 13, 16)
const PIXEL_OUTLINE_FILL := preload("res://shaders/pixel_outline_fill_material.tres")
const PROFILE_MENU_SCENE := preload("res://scenes/ui/PlayerProfileMenu.tscn")
const BROOM_RIDER_SCRIPT := preload("res://scenes/broom_flight/BroomRiderVisual.gd")
const FOREST_BG := Color(0.02149, 0.019294, 0.014118, 1)
const INTERIOR_BG := Color(0.12, 0.1, 0.09, 1)


## Rider PNG is 67×64 with empty space on the top/left; the seated witch's
## opaque center (skin + hair + eyes) is this canvas point.
const BROOM_ICON_PERSON_CENTER := Vector2(29.5, 31.0)
## Crop tight enough to fill the wood button without the empty canvas padding.
const BROOM_ICON_CROP := Vector2i(48, 44)
const BROOM_ICON_INSET := 6.0


## Builds background, top bar, bottom prompt bar, and profile menu on `host`.
## Returns { background, top_bar, gold_label, profile_button, camera_button,
## profile_menu, bottom_bar }.
static func mount(host: Control, bg_color: Color = FOREST_BG) -> Dictionary:
	var empty := {
		"background": null,
		"top_bar": null,
		"gold_label": null,
		"profile_button": null,
		"camera_button": null,
		"profile_menu": null,
		"bottom_bar": null,
	}
	if host == null:
		return empty

	var bg_canvas := CanvasLayer.new()
	bg_canvas.name = "BackgroundCanvas"
	bg_canvas.layer = -1
	host.add_child(bg_canvas)
	var background := ColorRect.new()
	background.name = "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.color = bg_color
	bg_canvas.add_child(background)

	var ui_canvas := CanvasLayer.new()
	ui_canvas.name = "UICanvas"
	ui_canvas.layer = 10
	host.add_child(ui_canvas)

	var profile_menu := PROFILE_MENU_SCENE.instantiate() as PlayerProfileMenu
	profile_menu.name = "PlayerProfileMenu"
	ui_canvas.add_child(profile_menu)

	var bottom_bar := MarginContainer.new()
	bottom_bar.name = "BottomBar"
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_top = -76.0
	bottom_bar.offset_bottom = 0.0
	bottom_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_bar.add_theme_constant_override("margin_left", 24)
	bottom_bar.add_theme_constant_override("margin_top", 8)
	bottom_bar.add_theme_constant_override("margin_right", 24)
	bottom_bar.add_theme_constant_override("margin_bottom", 16)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_canvas.add_child(bottom_bar)
	var bottom_col := VBoxContainer.new()
	bottom_col.name = "VBoxContainer"
	bottom_col.add_theme_constant_override("separation", 8)
	bottom_col.alignment = BoxContainer.ALIGNMENT_END
	bottom_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(bottom_col)

	var top_canvas := CanvasLayer.new()
	top_canvas.name = "TopControlsCanvas"
	top_canvas.layer = 30
	host.add_child(top_canvas)
	var top_bar := MarginContainer.new()
	top_bar.name = "TopBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 96.0
	top_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_canvas.add_child(top_bar)
	var flow := HFlowContainer.new()
	flow.name = "TopBarRow"
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	top_bar.add_child(flow)

	var gold := Label.new()
	gold.name = "GoldLabel"
	gold.text = "0"
	gold.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flow.add_child(gold)
	var profile_btn := Button.new()
	profile_btn.name = "ProfileButton"
	profile_btn.custom_minimum_size = BUTTON_MIN
	profile_btn.tooltip_text = "Grimoire"
	profile_btn.text = "G"
	flow.add_child(profile_btn)
	var camera_btn := Button.new()
	camera_btn.name = "CameraButton"
	camera_btn.custom_minimum_size = BUTTON_MIN
	camera_btn.tooltip_text = "Camera zoom"
	camera_btn.text = "2x"
	flow.add_child(camera_btn)

	return {
		"background": background,
		"top_bar": top_bar,
		"gold_label": gold,
		"profile_button": profile_btn,
		"camera_button": camera_btn,
		"profile_menu": profile_menu,
		"bottom_bar": bottom_bar,
	}


static func setup(
	top_bar: MarginContainer,
	gold_label: Label,
	buttons: Array,
	opts: Dictionary = {},
) -> Dictionary:
	## Returns { "flow": HFlowContainer, "fps_label": Label } (fps_label may be null).
	var result := {"flow": null, "fps_label": null}
	if top_bar == null:
		return result
	top_bar.add_theme_constant_override("margin_left", 8)
	top_bar.add_theme_constant_override("margin_top", 8)
	top_bar.add_theme_constant_override("margin_right", 8)
	top_bar.add_theme_constant_override("margin_bottom", 0)
	top_bar.clip_contents = true

	var flow := _ensure_flow(top_bar)
	result["flow"] = flow

	## Desired order: Clock | FPS? | Gold | buttons…
	var clock := ForestHudClock.attach_to_flow(flow, 0)
	if clock != null:
		style_cream_label(clock)

	var fps_label: Label = null
	if bool(opts.get("show_fps", false)):
		fps_label = opts.get("fps_label", null) as Label
		if fps_label == null:
			fps_label = _make_fps_label()
		var fps_chip := _ensure_label_chip(flow, fps_label, "FpsChip", 1)
		_lock_fps_chip_size(fps_chip, fps_label)
		result["fps_label"] = fps_label

	if gold_label != null:
		var gold_idx := 2 if fps_label != null else 1
		_ensure_gold_chip(flow, gold_label, gold_idx)

	for button_v in buttons:
		var button := button_v as Button
		if button == null:
			continue
		_style_top_button(button)
		if button.get_parent() != flow:
			var old_parent := button.get_parent()
			if old_parent != null:
				old_parent.remove_child(button)
			flow.add_child(button)

	return result


static func format_gold_amount(label: Label) -> void:
	if label == null:
		return
	label.text = str(GameState.gold)
	style_cream_label(label)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


static func insert_currency_icon_before(label: Label, icon_size: Vector2 = Vector2(22, 26)) -> void:
	if label == null:
		return
	var parent := label.get_parent()
	if parent == null:
		return
	if parent.get_node_or_null("CurrencyIcon") != null:
		return
	var icon := _make_currency_icon(icon_size)
	var idx := label.get_index()
	parent.add_child(icon)
	parent.move_child(icon, idx)


static func currency_icon_texture() -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = CURRENCY_TEX
	atlas.region = CURRENCY_REGION
	atlas.filter_clip = true
	return atlas


static func _make_currency_icon(icon_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "CurrencyIcon"
	icon.texture = currency_icon_texture()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = icon_size
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.material = PIXEL_OUTLINE_FILL
	return icon


static func style_cream_label(label: Label) -> void:
	if label == null:
		return
	label.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03, 0.8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL


static func _ensure_flow(top_bar: MarginContainer) -> HFlowContainer:
	var existing := top_bar.get_node_or_null("TopBarRow")
	if existing is HFlowContainer:
		var reused := existing as HFlowContainer
		reused.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reused.add_theme_constant_override("h_separation", 6)
		reused.add_theme_constant_override("v_separation", 6)
		return reused
	var children: Array[Node] = []
	if existing != null:
		for child in existing.get_children():
			children.append(child)
		for child in children:
			existing.remove_child(child)
		existing.free()
	var flow := HFlowContainer.new()
	flow.name = "TopBarRow"
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	top_bar.add_child(flow)
	for child in children:
		flow.add_child(child)
	return flow


static func _ensure_gold_chip(flow: HFlowContainer, label: Label, insert_index: int) -> PanelContainer:
	var chip := _ensure_label_chip(flow, label, "GoldChip", insert_index)
	if chip == null or label == null:
		return chip
	var row := chip.get_node_or_null("GoldRow") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "GoldRow"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 4)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := _make_currency_icon(Vector2(22, 26))
		var label_parent := label.get_parent()
		if label_parent != null:
			label_parent.remove_child(label)
		row.add_child(icon)
		row.add_child(label)
		chip.add_child(row)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return chip


static func _find_ancestor_chip(label: Label) -> PanelContainer:
	var node: Node = label
	while node != null:
		if node is PanelContainer:
			return node as PanelContainer
		node = node.get_parent()
	return null


static func _ensure_label_chip(
	flow: HFlowContainer,
	label: Label,
	chip_name: String,
	insert_index: int,
) -> PanelContainer:
	if label == null or flow == null:
		return null
	var chip := _find_ancestor_chip(label)
	if chip == null:
		chip = PanelContainer.new()
		chip.name = chip_name
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var parent := label.get_parent()
		if parent != null:
			parent.remove_child(label)
		chip.add_child(label)
		flow.add_child(chip)
	_apply_wood_chip_style(chip)
	style_cream_label(label)
	var idx := clampi(insert_index, 0, flow.get_child_count() - 1)
	if chip.get_parent() == flow:
		flow.move_child(chip, idx)
	return chip


static func _apply_wood_chip_style(chip: PanelContainer) -> void:
	var tex := WoodlandUi.wood_textbox_medium()
	if tex == null:
		return
	chip.add_theme_stylebox_override(
		"panel",
		WoodlandUi.wood_textbox_style(tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD)
	)


static func _style_top_button(button: Button) -> void:
	if button == null:
		return
	var tex := WoodlandUi.wood_textbox_medium()
	if tex == null:
		MiniGameTheme.style_wood_button(button, MiniGameTheme.map_palette())
		return
	var style := WoodlandUi.wood_textbox_style(tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD)
	var hover := WoodlandUi.wood_textbox_style(
		tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD, Color(1.08, 1.08, 1.05, 1.0)
	)
	var pressed := WoodlandUi.wood_textbox_style(
		tex, CHIP_DRAW_SCALE, CHIP_CONTENT_PAD, Color(0.88, 0.86, 0.82, 1.0)
	)
	button.custom_minimum_size = BUTTON_MIN
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", pressed)
	button.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_color_override("font_hover_color", MiniGameTheme.CREAM_TEXT)
	button.add_theme_color_override("font_pressed_color", MiniGameTheme.CREAM_TEXT.darkened(0.06))
	button.add_theme_color_override("font_disabled_color", Color(MiniGameTheme.CREAM_TEXT, 0.55))
	button.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)


static func _make_fps_label() -> Label:
	var fps := Label.new()
	fps.name = "FpsLabel"
	fps.text = "FPS --"
	fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_cream_label(fps)
	## Don't expand with siblings — width is locked by `_lock_fps_chip_size`.
	fps.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return fps


## Keep the FPS chip wide enough for "FPS 999" so 2-digit vs 3-digit values don't resize it.
static func _lock_fps_chip_size(chip: PanelContainer, label: Label) -> void:
	if label == null:
		return
	var sample := "FPS 999"
	var font := label.get_theme_font("font")
	var text_w := 90.0
	if font != null:
		text_w = font.get_string_size(
			sample, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE
		).x
	var min_size := Vector2(ceili(text_w), BUTTON_MIN.y)
	label.custom_minimum_size = min_size
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if chip != null:
		chip.custom_minimum_size = min_size


static func fill_broom_adventure_button(button: Button) -> void:
	if button == null:
		return
	button.text = ""
	button.icon = null
	button.custom_minimum_size = ICON_BUTTON_SIZE
	button.clip_contents = true
	refresh_broom_adventure_button(button)


static func refresh_broom_adventure_button(button: Button) -> void:
	if button == null:
		return
	var pad := button.get_node_or_null("BroomPad") as MarginContainer
	if pad == null:
		pad = MarginContainer.new()
		pad.name = "BroomPad"
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", int(BROOM_ICON_INSET))
		pad.add_theme_constant_override("margin_top", int(BROOM_ICON_INSET))
		pad.add_theme_constant_override("margin_right", int(BROOM_ICON_INSET))
		pad.add_theme_constant_override("margin_bottom", int(BROOM_ICON_INSET))
		button.add_child(pad)
		var host := SubViewportContainer.new()
		host.name = "BroomIcon"
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.stretch = true
		host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pad.add_child(host)
		var vp := SubViewport.new()
		vp.name = "Viewport"
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.size = BROOM_ICON_CROP
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		host.add_child(vp)
		var rider: BroomRiderVisual = BROOM_RIDER_SCRIPT.new() as BroomRiderVisual
		rider.name = "Rider"
		rider.ground_shadow_enabled = false
		vp.add_child(rider)
		rider.set_sprite_height(BroomRiderVisual.RIDER_CANVAS_SIZE.y)
		rider.set_facing_left(false)
		rider.set_ground_shadow_enabled(false)
		## Foot-anchored sprites: canvas pixel (x, y) lands at
		## rider.position + (x - canvas_w/2, y - canvas_h). Put the witch at crop center.
		var canvas := BroomRiderVisual.RIDER_CANVAS_SIZE
		rider.position = Vector2(
			float(BROOM_ICON_CROP.x) * 0.5 - BROOM_ICON_PERSON_CENTER.x + canvas.x * 0.5,
			float(BROOM_ICON_CROP.y) * 0.5 - BROOM_ICON_PERSON_CENTER.y + canvas.y
		)
	var rider_node := pad.get_node_or_null("BroomIcon/Viewport/Rider") as BroomRiderVisual
	if rider_node == null:
		return
	rider_node.setup(GameState.get_character_appearance())
	rider_node.freeze_still()
