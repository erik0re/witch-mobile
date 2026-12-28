class_name AwayReportPopup
extends CanvasLayer
## "While you were away" summary of idle earnings (GameState.away_report):
## how long the pets worked, items gathered, and shop sales. The item list
## scrolls when it is taller than the screen. Title and OK stay on screen.
## Dismissed with OK.

signal closed

const LAYER := 60
const ICON_SIZE := 32
const PANEL_WIDTH := 300.0
const SCREEN_MARGIN := 24.0
## Room left so the scrollbar doesn't push a row wider than the page.
const SCROLL_GUTTER := 16.0

var _report: Dictionary = {}
var _panel: PanelContainer
var _scroll: DragScrollContainer
var _list: VBoxContainer


static func format_duration(seconds: float) -> String:
	var total_min := int(seconds / 60.0)
	var hours := int(total_min / 60.0)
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
	dim.color = HomeMenuOverlay.POPUP_DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	MiniGameTheme.style_paper_page(_panel)
	center.add_child(_panel)

	var inner := _content_width()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var title := _label("While you were away", 24, palette.title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var duration := "Your pets worked for %s" % format_duration(float(_report.get("seconds", 0.0)))
	if bool(_report.get("capped", false)):
		duration += " (12h max)"
	var duration_label := _label(duration, 16, palette.text)
	duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	duration_label.custom_minimum_size.x = inner
	box.add_child(duration_label)

	_scroll = DragScrollContainer.new()
	_scroll.name = "ListScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(_scroll)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_list)

	var text_w := maxf(80.0, inner - ICON_SIZE - 10.0 - SCROLL_GUTTER)
	var items: Dictionary = _report.get("items", {})
	for item_id in items:
		_list.add_child(_item_row(str(item_id), int(items[item_id]), palette, text_w))

	var gold := int(_report.get("gold", 0))
	if gold > 0:
		var sold := int(_report.get("sold", 0))
		var line := "+%dg from %d sale%s" % [gold, sold, "" if sold == 1 else "s"]
		var gold_label := _label(line, 18, palette.text)
		gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gold_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gold_label.custom_minimum_size.x = inner
		box.add_child(gold_label)

	var renown := int(_report.get("renown", 0))
	if renown > 0:
		var renown_label := _label("+%d renown" % renown, 18, palette.text)
		renown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		renown_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		renown_label.custom_minimum_size.x = inner
		box.add_child(renown_label)

	for note in _report.get("tables", []):
		var note_label := _label(str(note), 16, palette.text)
		note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_label.custom_minimum_size.x = inner
		_list.add_child(note_label)

	var ok := Button.new()
	ok.name = "OkButton"
	ok.text = "OK"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(140, 48)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	MiniGameTheme.style_wood_button(ok, palette)
	ok.add_theme_color_override("font_color", MiniGameTheme.CREAM_TEXT)
	ok.add_theme_font_size_override("font_size", 20)
	ok.pressed.connect(_on_ok)
	box.add_child(ok)

	_fit_to_screen()
	get_viewport().size_changed.connect(_fit_to_screen)


func _content_width() -> float:
	var style := _panel.get_theme_stylebox("panel")
	if style == null:
		return PANEL_WIDTH
	return PANEL_WIDTH - style.get_content_margin(SIDE_LEFT) - style.get_content_margin(SIDE_RIGHT)


## Keeps the page inside the screen. A short list stays short; a long one
## scrolls between the title and the OK button.
func _fit_to_screen() -> void:
	if _panel == null or _scroll == null or _list == null:
		return
	var view_h := get_viewport().get_visible_rect().size.y
	var max_panel := maxf(160.0, view_h - SCREEN_MARGIN * 2.0)
	_scroll.custom_minimum_size.y = 0
	var chrome := _panel.get_combined_minimum_size().y
	var list_h := _list.get_combined_minimum_size().y
	var room := max_panel - chrome
	_scroll.custom_minimum_size.y = clampf(list_h, 0.0, maxf(0.0, room))


func _item_row(item_id: String, count: int, palette: MiniGameTheme.Palette, text_w: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = ItemCatalog.get_icon(item_id)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var item_name := _label("%s x%d" % [ItemCatalog.get_display_name(item_id), count], 18, palette.text)
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_name.custom_minimum_size.x = text_w
	item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(item_name)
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
