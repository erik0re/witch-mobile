class_name ForestTopHud
extends RefCounted
## Shared top-bar layout for forest hubs: wood-medium chips, cream text, wraps to screen width.

const CHIP_DRAW_SCALE := 2
const CHIP_CONTENT_PAD := 1.0
const BUTTON_MIN := Vector2(40, 36)
const LABEL_FONT_SIZE := 23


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
		_ensure_label_chip(flow, fps_label, "FpsChip", 1)
		result["fps_label"] = fps_label

	if gold_label != null:
		var gold_idx := 2 if fps_label != null else 1
		_ensure_label_chip(flow, gold_label, "GoldChip", gold_idx)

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


static func _ensure_label_chip(
	flow: HFlowContainer,
	label: Label,
	chip_name: String,
	insert_index: int,
) -> PanelContainer:
	if label == null or flow == null:
		return null
	var chip: PanelContainer
	if label.get_parent() is PanelContainer:
		chip = label.get_parent() as PanelContainer
	else:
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
	return fps
