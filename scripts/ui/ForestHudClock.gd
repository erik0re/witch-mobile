class_name ForestHudClock
extends RefCounted
## Shared top-bar clock for forest hubs.

const LABEL_SCRIPT := preload("res://scripts/ui/ForestHudClockLabel.gd")


static func attach(top_bar: HBoxContainer, insert_index: int = 0) -> Label:
	## Legacy HBox path — prefer attach_to_flow for wood chips.
	if top_bar == null:
		return null
	var label := _make_label()
	top_bar.add_child(label)
	var idx := clampi(insert_index, 0, top_bar.get_child_count() - 1)
	top_bar.move_child(label, idx)
	return label


static func attach_to_flow(flow: HFlowContainer, insert_index: int = 0) -> Label:
	if flow == null:
		return null
	var existing := flow.get_node_or_null("ClockChip/ClockLabel") as Label
	if existing != null:
		return existing
	var label := _make_label()
	var chip := PanelContainer.new()
	chip.name = "ClockChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := WoodlandUi.wood_textbox_medium()
	if tex != null:
		chip.add_theme_stylebox_override(
			"panel",
			WoodlandUi.wood_textbox_style(tex, 2, 1.0)
		)
	chip.add_child(label)
	flow.add_child(chip)
	var idx := clampi(insert_index, 0, flow.get_child_count() - 1)
	flow.move_child(chip, idx)
	return label


static func _make_label() -> Label:
	var label := LABEL_SCRIPT.new() as Label
	label.name = "ClockLabel"
	label.tooltip_text = "Local device time"
	label.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03, 0.8))
	label.add_theme_constant_override("outline_size", 2)
	label.add_theme_font_size_override("font_size", 23)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return label
