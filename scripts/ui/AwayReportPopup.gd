class_name AwayReportPopup
extends CanvasLayer
## "While you were away" summary of idle earnings (GameState.away_report):
## how long the pets worked, items gathered, and shop sales. Dismissed with OK.

signal closed

const LAYER := 60
const ICON_SIZE := 32
const PANEL_WIDTH := 300.0

var _report: Dictionary = {}


static func format_duration(seconds: float) -> String:
	var total_min := int(seconds / 60.0)
	var hours := total_min / 60
	var minutes := total_min % 60
	if hours <= 0:
		return "%dm" % maxi(1, minutes)
	if minutes == 0:
		return "%dh" % hours
	return "%dh %dm" % [hours, minutes]


func setup(report: Dictionary) -> void:
	_report = report.duplicate(true)


func _ready() -> void:
	layer = LAYER
	var palette := ProfileMenuTheme.palette()

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	MiniGameTheme.style_paper_page(panel)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := _label("While you were away", 24, palette.title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var duration := "Your pets worked for %s" % format_duration(float(_report.get("seconds", 0.0)))
	if bool(_report.get("capped", false)):
		duration += " (12h max)"
	var duration_label := _label(duration, 16, palette.text)
	duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(duration_label)

	var items: Dictionary = _report.get("items", {})
	for item_id in items:
		box.add_child(_item_row(str(item_id), int(items[item_id]), palette))

	var gold := int(_report.get("gold", 0))
	if gold > 0:
		var sold := int(_report.get("sold", 0))
		var line := "+%dg from %d sale%s" % [gold, sold, "" if sold == 1 else "s"]
		var gold_label := _label(line, 18, palette.text)
		gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(gold_label)

	var ok := Button.new()
	ok.text = "OK"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(140, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MiniGameTheme.style_wood_button(ok, palette)
	ok.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	ok.add_theme_font_size_override("font_size", 20)
	ok.pressed.connect(_on_ok)
	box.add_child(ok)


func _item_row(item_id: String, count: int, palette: MiniGameTheme.Palette) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var icon := TextureRect.new()
	icon.texture = ItemCatalog.get_icon(item_id)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	row.add_child(icon)
	row.add_child(_label("%s x%d" % [ItemCatalog.get_display_name(item_id), count], 18, palette.text))
	return row


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _on_ok() -> void:
	closed.emit()
	queue_free()
