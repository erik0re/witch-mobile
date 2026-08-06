class_name ForestHudClock
extends RefCounted
## Shared top-bar clock for forest hubs.

const LABEL_SCRIPT := preload("res://scripts/ui/ForestHudClockLabel.gd")


static func attach(top_bar: HBoxContainer, insert_index: int = 0) -> Label:
	if top_bar == null:
		return null
	var label := LABEL_SCRIPT.new() as Label
	label.name = "ClockLabel"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.9, 0.94, 0.82, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.05, 0.85))
	label.add_theme_constant_override("outline_size", 3)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.tooltip_text = "Local device time"
	top_bar.add_child(label)
	var idx := clampi(insert_index, 0, top_bar.get_child_count() - 1)
	top_bar.move_child(label, idx)
	return label
